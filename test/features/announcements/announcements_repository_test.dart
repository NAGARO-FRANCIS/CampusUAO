import 'package:campus_uao/core/db/app_database.dart';
import 'package:campus_uao/core/failures.dart';
import 'package:campus_uao/features/announcements/data/announcements_repository.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../helpers/fake_adapter.dart';

Map<String, dynamic> _json(String id, String category, String title) => {
      'id': id,
      'title': title,
      'body': 'Texte de $title',
      'category': category,
      'authorName': 'Scolarité',
      'publishedAt': '2026-11-${id.padLeft(2, '0')}T08:00:00.000Z',
    };

void main() {
  late AppDatabase db;
  late ScriptedAdapter adapter;
  late AnnouncementsRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    adapter = ScriptedAdapter(
      (o) => jsonResponse({
        'items': [
          _json('3', 'examens', 'Calendrier des examens'),
          _json('2', 'bibliotheque', 'Horaires de la bibliothèque'),
        ],
        'nextCursor': 'c1',
      }),
    );
    repo = AnnouncementsRepository(fakeDio(adapter), db);
  });

  tearDown(() => db.close());

  test('en ligne : transmet les filtres et renvoie le curseur tel quel', () async {
    final page =
        await repo.fetchPage(category: 'examens', query: 'calendrier');
    final q = adapter.requests.single.queryParameters;
    expect(q['category'], 'examens');
    expect(q['q'], 'calendrier');
    expect(q.containsKey('cursor'), isFalse);
    expect(page.items, hasLength(2));
    expect(page.nextCursor, 'c1');
    expect(page.fromCache, isFalse);
  });

  test('hors ligne : la première page vient du cache, filtrée sans tenir compte des accents', () async {
    await repo.fetchPage(); // remplit le cache
    adapter.handler = offline;
    final all = await repo.fetchPage();
    final search = await repo.fetchPage(query: 'bibliotheque');
    final exams = await repo.fetchPage(category: 'examens');
    expect(all.fromCache, isTrue);
    expect(all.items.map((a) => a.id), ['3', '2']); // du plus récent au plus ancien
    expect(all.nextCursor, isNull);
    expect(search.items.single.id, '2');
    expect(exams.items.single.id, '3');
  });

  test('hors ligne : la page suivante échoue (pas de pagination dans le cache)', () async {
    adapter.handler = offline;
    expect(
      () => repo.fetchPage(cursor: 'c1'),
      throwsA(isA<NetworkFailure>()),
    );
  });

  test('détail hors ligne : lu dans le cache', () async {
    await repo.fetchPage();
    adapter.handler = offline;
    final a = await repo.byId('3');
    expect(a.title, 'Calendrier des examens');
  });

  test('erreur serveur : remonte une ServerFailure, pas le cache', () async {
    adapter.handler = (o) => errorResponse(500, 'INTERNAL_ERROR');
    expect(() => repo.fetchPage(), throwsA(isA<ServerFailure>()));
  });
}
