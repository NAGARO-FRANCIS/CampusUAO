import 'dart:convert';
import 'package:campus_uao/core/db/app_database.dart';
import 'package:campus_uao/core/sync/sync_service.dart';
import 'package:campus_uao/features/incidents/data/incidents_repository.dart';
import 'package:campus_uao/features/incidents/domain/incident.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../helpers/fake_adapter.dart';

void main() {
  late AppDatabase db;
  late ScriptedAdapter adapter;
  late IncidentsRepository repo;
  late SyncService sync;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    adapter = ScriptedAdapter(offline);
    final dio = fakeDio(adapter);
    sync = SyncService(db, dio);
    repo = IncidentsRepository(db, dio, sync);
  });

  tearDown(() => db.close());

  test(
    'créer hors ligne : signalement en attente d\'envoi + opération en file',
    () async {
      await repo.create(
        category: 'climatisation',
        description: 'Climatisation en panne en A101.',
        latitude: 7.69,
        longitude: -5.03,
      );
      await sync.sync();
      final mine = await repo.watchMine().first;
      expect(mine.single.sync, IncidentSync.pending);
      expect(mine.single.statusLabel, "En attente d'envoi");
      final op = (await db.select(db.pendingOperations).get()).single;
      expect(op.type, 'createIncident');
      expect((jsonDecode(op.payload) as Map)['latitude'], 7.69);
    },
  );

  test(
    'au retour du réseau : envoyé en multipart puis remplacé par la version du serveur',
    () async {
      await repo.create(
        category: 'reseau',
        description: 'Pas de Wi-Fi au laboratoire 2.',
      );
      await sync.sync(); // attend la tentative lancée par create(), qui échoue hors ligne
      adapter.handler = (o) => jsonResponse({
            'id': 'inc-77',
            'userId': 'usr-1',
            'category': 'reseau',
            'description': 'Pas de Wi-Fi au laboratoire 2.',
            'latitude': null,
            'longitude': null,
            'photoUrl': null,
            'status': 'ouvert',
            'createdAt': '2026-12-01T10:00:00.000Z',
            'updatedAt': '2026-12-01T10:00:00.000Z',
          }, 201);
      await sync.sync();
      final last = adapter.requests.last;
      expect(last.path, '/incidents');
      expect(last.contentType, contains('multipart/form-data'));
      final mine = await repo.watchMine().first;
      expect(mine.single.id, 'inc-77');
      expect(mine.single.sync, IncidentSync.synced);
      expect(await db.select(db.pendingOperations).get(), isEmpty);
    },
  );

  test(
    'refus du serveur (422) : signalement marqué refusé avec le message',
    () async {
      await repo.create(
        category: 'autre',
        description: 'Description assez longue.',
      );
      await sync.sync();
      adapter.handler = (o) => errorResponse(
            422,
            'VALIDATION_ERROR',
            'Certains champs sont invalides.',
          );
      await sync.sync();
      final i = (await repo.watchMine().first).single;
      expect(i.sync, IncidentSync.rejected);
      expect(i.message, 'Certains champs sont invalides.');
    },
  );

  test(
    'rafraîchir garde les signalements locaux et ajoute ceux du serveur',
    () async {
      await repo.create(
        category: 'autre',
        description: 'Signalement encore local.',
      );
      await sync.sync();
      adapter.handler = (o) => jsonResponse([
            {
              'id': 'inc-1',
              'category': 'electricite',
              'description': 'Prises hors service.',
              'status': 'en_cours',
              'createdAt': '2026-11-20T10:00:00.000Z',
            },
          ]);
      await repo.refreshMine();
      final mine = await repo.watchMine().first;
      expect(
        mine.map((i) => i.sync),
        containsAll([IncidentSync.pending, IncidentSync.synced]),
      );
    },
  );
}
