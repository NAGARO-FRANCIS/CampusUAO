import 'dart:convert';
import 'package:campus_uao/core/db/app_database.dart';
import 'package:campus_uao/core/sync/sync_service.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import '../helpers/fake_adapter.dart';

void main() {
  late AppDatabase db;
  late ScriptedAdapter adapter;
  late SyncService sync;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    adapter = ScriptedAdapter((o) => jsonResponse({}));
    sync = SyncService(db, fakeDio(adapter));
  });

  tearDown(() => db.close());

  /// Une réservation locale en attente et son opération, comme les crée
  /// BookingsRepository.book().
  Future<void> addPendingBooking(
    String localId, {
    String key = 'cle-1',
    String slot = '09:30',
  }) async {
    await db.into(db.bookings).insert(
          BookingsCompanion.insert(
            id: localId,
            roomId: 'salle-a101',
            roomName: 'Salle A101',
            date: '2026-12-02',
            slotStart: slot,
            slotEnd: '11:30',
            status: 'pending',
          ),
        );
    await db.into(db.pendingOperations).insert(
          PendingOperationsCompanion.insert(
            type: 'createBooking',
            payload: jsonEncode({
              'roomId': 'salle-a101',
              'date': '2026-12-02',
              'slotStart': slot,
            }),
            idempotencyKey: key,
            localRef: Value(localId),
            createdAt: DateTime(2026, 11, 30),
          ),
        );
  }

  Map<String, dynamic> serverBooking(String id, String slot) => {
        'id': id,
        'roomId': 'salle-a101',
        'roomName': 'Salle A101',
        'date': '2026-12-02',
        'slotStart': slot,
        'slotEnd': '11:30',
      };

  test(
    'succès : la réservation locale est remplacée par celle du serveur, la file est vide',
    () async {
      await addPendingBooking('local-1');
      adapter.handler =
          (o) => jsonResponse(serverBooking('bk-42', '09:30'), 201);
      await sync.sync();
      final bookings = await db.select(db.bookings).get();
      expect(bookings.single.id, 'bk-42');
      expect(bookings.single.status, 'confirmed');
      expect(await db.select(db.pendingOperations).get(), isEmpty);
    },
  );

  test(
    'conflit 409 : la réservation passe en conflit avec le message du serveur',
    () async {
      await addPendingBooking('local-1');
      adapter.handler =
          (o) => errorResponse(409, 'SLOT_TAKEN', 'La salle est déjà réservée.');
      await sync.sync();
      final b = (await db.select(db.bookings).get()).single;
      expect(b.status, 'conflict');
      expect(b.message, 'La salle est déjà réservée.');
      expect(await db.select(db.pendingOperations).get(), isEmpty);
    },
  );

  test('réseau coupé : tout reste en place et attempts vaut 1', () async {
    await addPendingBooking('local-1');
    adapter.handler = offline;
    await sync.sync();
    expect((await db.select(db.bookings).get()).single.status, 'pending');
    expect((await db.select(db.pendingOperations).get()).single.attempts, 1);
  });

  test(
    "ordre : si la première opération échoue faute de réseau, la seconde n'est pas envoyée",
    () async {
      await addPendingBooking('local-1', key: 'cle-1', slot: '07:30');
      await addPendingBooking('local-2', key: 'cle-2', slot: '09:30');
      adapter.handler = offline;
      await sync.sync();
      expect(adapter.requests, hasLength(1));
      expect(await db.select(db.pendingOperations).get(), hasLength(2));
    },
  );

  test(
    "idempotence : la même clé est envoyée d'une tentative à l'autre",
    () async {
      await addPendingBooking('local-1', key: 'cle-fixe');
      adapter.handler = offline;
      await sync.sync();
      adapter.handler =
          (o) => jsonResponse(serverBooking('bk-1', '09:30'), 201);
      await sync.sync();
      final keys =
          adapter.requests.map((r) => r.headers['Idempotency-Key']).toList();
      expect(keys, ['cle-fixe', 'cle-fixe']);
    },
  );

  test('erreur serveur 500 : on réessaiera plus tard', () async {
    await addPendingBooking('local-1');
    adapter.handler = (o) => errorResponse(500, 'INTERNAL_ERROR');
    await sync.sync();
    expect(await db.select(db.pendingOperations).get(), hasLength(1));
  });

  test(
    "annulation pendant l'envoi : la réservation créée est aussitôt annulée",
    () async {
      await addPendingBooking('local-1');
      adapter.handler = (o) {
        if (o.method == 'POST') {
          // l'utilisateur annule pendant que la requête est en vol
          db.delete(db.bookings).go();
          return jsonResponse(serverBooking('bk-9', '09:30'), 201);
        }
        return ResponseBody.fromString('', 204);
      };
      await sync.sync(); // envoie la création puis s'arrête
      await sync.sync(); // envoie l'annulation ajoutée à la file
      expect(
        adapter.requests.map((r) => '${r.method} ${r.path}'),
        ['POST /bookings', 'DELETE /bookings/bk-9'],
      );
      expect(await db.select(db.bookings).get(), isEmpty);
      expect(await db.select(db.pendingOperations).get(), isEmpty);
    },
  );

  test('deux appels simultanés à sync() : une seule requête', () async {
    await addPendingBooking('local-1');
    adapter.handler =
        (o) => jsonResponse(serverBooking('bk-1', '09:30'), 201);
    await Future.wait([sync.sync(), sync.sync()]);
    expect(adapter.requests, hasLength(1));
  });
}
