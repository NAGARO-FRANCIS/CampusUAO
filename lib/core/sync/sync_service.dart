import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../db/app_database.dart';
import '../failures.dart';
import '../network/dio_failures.dart';
import '../network/providers.dart';

/// Envoie au serveur, dans l'ordre, les opérations enregistrées hors ligne.
///
/// Règles :
/// - une seule synchronisation à la fois (`_current`) ;
/// - la clé d'idempotence vient de la file : identique à chaque tentative ;
/// - erreur réseau ou serveur : on s'arrête et on garde l'ordre ;
/// - refus définitif (409, 422) : la réservation passe en conflit,
///   puis l'opération est retirée.
class SyncService {
  SyncService(this._db, this._dio);
  final AppDatabase _db;
  final Dio _dio;

  /// Synchronisation en cours. La renvoyer (plutôt qu'un simple booléen) permet
  /// à l'appelant d'attendre sa fin, par exemple dans les tests.
  Future<void>? _current;
  Future<void> sync() =>
      _current ??= _run().whenComplete(() => _current = null);

  Future<void> _run() async {
    final ops = await (_db.select(_db.pendingOperations)
          ..orderBy([(o) => OrderingTerm.asc(o.id)]))
        .get();
    for (final op in ops) {
      final finished = await _send(op);
      if (!finished) break;
    }
  }

  Future<int> pendingCount() async {
    final count = _db.pendingOperations.id.count();
    final row = await (_db.selectOnly(_db.pendingOperations)
          ..addColumns([count]))
        .getSingle();
    return row.read(count) ?? 0;
  }

  /// true = opération terminée (réussie ou refusée définitivement) ;
  /// false = à réessayer plus tard.
  Future<bool> _send(PendingOperation op) async {
    final options = Options(headers: {'Idempotency-Key': op.idempotencyKey});
    try {
      switch (op.type) {
        case 'createBooking':
          await _createBooking(op, options);
        case 'cancelBooking':
          await _cancelBooking(op);
        case 'createIncident':
          await _createIncident(op, options);
        default:
          await _remove(op); // type inconnu : on ne bloque pas la file
      }
      return true;
    } on FileSystemException {
      await _markRejected(
        op,
        'La photo du signalement est introuvable sur le téléphone.',
      );
      return true;
    } on DioException catch (e) {
      final failure = toFailure(e);
      switch (failure) {
        case ConflictFailure() || ValidationFailure():
          await _markRejected(op, failure.message);
          return true;
        case NetworkFailure() || ServerFailure():
          await _incrementAttempts(op);
          return false;
        case UnauthorizedFailure():
          return false; // session terminée : la file attend la reconnexion
      }
    }
  }

  Future<void> _createBooking(PendingOperation op, Options options) async {
    final r = await _dio.post<Map<String, dynamic>>(
      '/bookings',
      data: jsonDecode(op.payload),
      options: options,
    );
    final server = r.data!;
    await _db.transaction(() async {
      final localId = op.localRef!;
      final stillWanted = await (_db.select(_db.bookings)
            ..where((b) => b.id.equals(localId)))
          .getSingleOrNull();
      await (_db.delete(_db.bookings)..where((b) => b.id.equals(localId))).go();
      if (stillWanted != null) {
        await _db
            .into(_db.bookings)
            .insertOnConflictUpdate(_bookingFromServer(server, 'confirmed'));
      } else {
        // L'utilisateur a annulé pendant l'envoi : on annule aussi côté serveur.
        await _db
            .into(_db.bookings)
            .insertOnConflictUpdate(_bookingFromServer(server, 'cancelling'));
        await _db.into(_db.pendingOperations).insert(
              PendingOperationsCompanion.insert(
                type: 'cancelBooking',
                payload: jsonEncode({'id': server['id']}),
                idempotencyKey: '${op.idempotencyKey}-cancel',
                localRef: Value(server['id'] as String),
                createdAt: DateTime.now(),
              ),
            );
      }
      await _remove(op);
    });
  }

  Future<void> _cancelBooking(PendingOperation op) async {
    final id =
        (jsonDecode(op.payload) as Map<String, dynamic>)['id'] as String;
    await _dio.delete<void>('/bookings/$id'); // 204 même si elle était déjà supprimée
    await _db.transaction(() async {
      await (_db.delete(_db.bookings)..where((b) => b.id.equals(id))).go();
      await _remove(op);
    });
  }

  Future<void> _createIncident(PendingOperation op, Options options) async {
    final p = jsonDecode(op.payload) as Map<String, dynamic>;
    final photoPath = p['photoPath'] as String?;
    final form = FormData.fromMap({
      'category': p['category'],
      'description': p['description'],
      if (p['latitude'] != null) 'latitude': '${p['latitude']}',
      if (p['longitude'] != null) 'longitude': '${p['longitude']}',
      if (photoPath != null)
        'photo': await MultipartFile.fromFile(
          photoPath,
          filename: 'photo.jpg',
          contentType: DioMediaType('image', 'jpeg'),
        ),
    });
    final r = await _dio.post<Map<String, dynamic>>(
      '/incidents',
      data: form,
      options: options,
    );
    await _db.transaction(() async {
      await (_db.delete(_db.incidents)
            ..where((i) => i.id.equals(op.localRef!)))
          .go();
      await _db
          .into(_db.incidents)
          .insertOnConflictUpdate(incidentFromServer(r.data!));
      await _remove(op);
    });
    if (photoPath != null) {
      try {
        await File(photoPath).delete();
      } on FileSystemException {
        // déjà supprimée : sans importance
      }
    }
  }

  Future<void> _markRejected(PendingOperation op, String message) async {
    await _db.transaction(() async {
      final ref = op.localRef;
      if (ref != null) {
        switch (op.type) {
          case 'createBooking':
            await (_db.update(_db.bookings)..where((b) => b.id.equals(ref)))
                .write(
              BookingsCompanion(
                status: const Value('conflict'),
                message: Value(message),
              ),
            );
          case 'cancelBooking':
            // annulation refusée (réservation passée) : la réservation reste confirmée
            await (_db.update(_db.bookings)..where((b) => b.id.equals(ref)))
                .write(
              BookingsCompanion(
                status: const Value('confirmed'),
                message: Value(message),
              ),
            );
          case 'createIncident':
            await (_db.update(_db.incidents)..where((i) => i.id.equals(ref)))
                .write(
              IncidentsCompanion(
                syncStatus: const Value('rejected'),
                message: Value(message),
              ),
            );
        }
      }
      await _remove(op);
    });
  }

  Future<void> _incrementAttempts(PendingOperation op) =>
      (_db.update(_db.pendingOperations)..where((o) => o.id.equals(op.id)))
          .write(PendingOperationsCompanion(attempts: Value(op.attempts + 1)));

  Future<void> _remove(PendingOperation op) =>
      (_db.delete(_db.pendingOperations)
            ..where((o) => o.id.equals(op.id)))
          .go();
}

BookingsCompanion _bookingFromServer(Map<String, dynamic> j, String status) =>
    BookingsCompanion.insert(
      id: j['id'] as String,
      roomId: j['roomId'] as String,
      roomName: (j['roomName'] as String?) ?? '',
      date: j['date'] as String,
      slotStart: j['slotStart'] as String,
      slotEnd: j['slotEnd'] as String,
      status: status,
    );

IncidentsCompanion incidentFromServer(Map<String, dynamic> j) =>
    IncidentsCompanion.insert(
      id: j['id'] as String,
      category: j['category'] as String,
      description: j['description'] as String,
      latitude: Value((j['latitude'] as num?)?.toDouble()),
      longitude: Value((j['longitude'] as num?)?.toDouble()),
      photoUrl: Value(j['photoUrl'] as String?),
      status: j['status'] as String,
      syncStatus: 'synced',
      createdAt: DateTime.parse(j['createdAt'] as String),
    );

final syncServiceProvider = Provider<SyncService>(
  (ref) => SyncService(ref.watch(databaseProvider), ref.watch(dioProvider)),
);
