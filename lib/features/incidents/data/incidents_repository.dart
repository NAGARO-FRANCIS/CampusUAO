import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../../../core/network/dio_failures.dart';
import '../../../core/network/providers.dart';
import '../../../core/sync/sync_service.dart';
import '../domain/incident.dart';

class IncidentsRepository {
  IncidentsRepository(this._db, this._dio, this._sync);
  final AppDatabase _db;
  final Dio _dio;
  final SyncService _sync;

  static const _uuid = Uuid();

  Stream<List<Incident>> watchMine() => (_db.select(_db.incidents)
        ..orderBy([(i) => OrderingTerm.desc(i.createdAt)]))
      .watch()
      .map((rows) => rows.map(_fromRow).toList());

  /// Enregistre localement puis réutilise la file de synchronisation.
  Future<void> create({
    required String category,
    required String description,
    double? latitude,
    double? longitude,
    File? photo,
  }) async {
    final localId = 'local-${_uuid.v4()}';
    await _db.transaction(() async {
      await _db.into(_db.incidents).insert(
            IncidentsCompanion.insert(
              id: localId,
              category: category,
              description: description,
              latitude: Value(latitude),
              longitude: Value(longitude),
              localPhotoPath: Value(photo?.path),
              status: 'ouvert',
              syncStatus: 'pending',
              createdAt: DateTime.now(),
            ),
          );
      await _db.into(_db.pendingOperations).insert(
            PendingOperationsCompanion.insert(
              type: 'createIncident',
              payload: jsonEncode({
                'category': category,
                'description': description,
                'latitude': latitude,
                'longitude': longitude,
                'photoPath': photo?.path,
              }),
              idempotencyKey: _uuid.v4(),
              localRef: Value(localId),
              createdAt: DateTime.now(),
            ),
          );
    });
    unawaited(_sync.sync());
  }

  /// Le serveur fait foi pour les signalements envoyés ; les locaux (en attente, refusés) restent.
  Future<void> refreshMine() => guardDio(() async {
        final r = await _dio.get<List<dynamic>>('/incidents/me');
        await _db.transaction(() async {
          await (_db.delete(_db.incidents)
                ..where((i) => i.syncStatus.equals('synced')))
              .go();
          for (final j in r.data!.cast<Map<String, dynamic>>()) {
            await _db
                .into(_db.incidents)
                .insertOnConflictUpdate(incidentFromServer(j));
          }
        });
      });

  Future<void> dismiss(Incident incident) =>
      (_db.delete(_db.incidents)..where((i) => i.id.equals(incident.id))).go();

  Incident _fromRow(IncidentRow r) => Incident(
        id: r.id,
        category: r.category,
        description: r.description,
        latitude: r.latitude,
        longitude: r.longitude,
        localPhotoPath: r.localPhotoPath,
        photoUrl: r.photoUrl,
        status: r.status,
        sync: IncidentSync.values.byName(r.syncStatus),
        message: r.message,
        createdAt: r.createdAt,
      );
}

final incidentsRepositoryProvider = Provider<IncidentsRepository>(
  (ref) => IncidentsRepository(
    ref.watch(databaseProvider),
    ref.watch(dioProvider),
    ref.watch(syncServiceProvider),
  ),
);

final myIncidentsProvider = StreamProvider<List<Incident>>(
  (ref) => ref.watch(incidentsRepositoryProvider).watchMine(),
);

final refreshIncidentsProvider = FutureProvider.autoDispose<void>(
  (ref) => ref.watch(incidentsRepositoryProvider).refreshMine(),
);
