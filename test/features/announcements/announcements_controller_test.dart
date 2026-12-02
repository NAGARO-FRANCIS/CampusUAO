import 'dart:async';
import 'package:campus_uao/core/failures.dart';
import 'package:campus_uao/core/page_result.dart';
import 'package:campus_uao/features/announcements/data/announcements_repository.dart';
import 'package:campus_uao/features/announcements/domain/announcement.dart';
import 'package:campus_uao/features/announcements/presentation/announcements_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockAnnouncementsRepository extends Mock
    implements AnnouncementsRepository {}

Announcement _a(String id) => Announcement(
      id: id,
      title: 'Annonce $id',
      body: 'Contenu de l\'annonce $id',
      category: 'cours',
      authorName: 'Scolarité',
      publishedAt: DateTime(2026, 11, 1),
    );

void main() {
  late MockAnnouncementsRepository repo;
  late ProviderContainer container;

  setUp(() {
    repo = MockAnnouncementsRepository();
    container = ProviderContainer(
      retry: (retryCount, error) => null,
      overrides: [announcementsRepositoryProvider.overrideWithValue(repo)],
    );
  });

  tearDown(() => container.dispose());

  AnnouncementsState state() =>
      container.read(announcementsControllerProvider).value!;
  AnnouncementsController controller() =>
      container.read(announcementsControllerProvider.notifier);

  test('la première page est chargée au démarrage', () async {
    when(() => repo.fetchPage(category: null, query: ''))
        .thenAnswer((_) async => PageResult(items: [_a('1')], nextCursor: 'c1'));
    await container.read(announcementsControllerProvider.future);
    expect(state().items, [_a('1')]);
    expect(state().nextCursor, 'c1');
  });

  test('loadMore ajoute la page suivante', () async {
    when(() => repo.fetchPage(category: null, query: ''))
        .thenAnswer((_) async => PageResult(items: [_a('1')], nextCursor: 'c1'));
    when(() => repo.fetchPage(cursor: 'c1', category: null, query: ''))
        .thenAnswer((_) async => PageResult(items: [_a('2')], nextCursor: null));
    await container.read(announcementsControllerProvider.future);
    await controller().loadMore();
    expect(state().items, [_a('1'), _a('2')]);
    expect(state().nextCursor, isNull);
  });

  test('loadMore ne fait rien sur la dernière page', () async {
    when(() => repo.fetchPage(category: null, query: ''))
        .thenAnswer((_) async => PageResult(items: [_a('1')], nextCursor: null));
    await container.read(announcementsControllerProvider.future);
    await controller().loadMore();
    verify(() => repo.fetchPage(category: null, query: '')).called(1);
    verifyNoMoreInteractions(repo);
  });

  test("loadMore en erreur garde la liste et mémorise l'erreur", () async {
    when(() => repo.fetchPage(category: null, query: ''))
        .thenAnswer((_) async => PageResult(items: [_a('1')], nextCursor: 'c1'));
    when(() => repo.fetchPage(cursor: 'c1', category: null, query: ''))
        .thenThrow(const NetworkFailure());
    await container.read(announcementsControllerProvider.future);
    await controller().loadMore();
    expect(state().items, [_a('1')]);
    expect(state().loadingMore, isFalse);
    expect(state().loadMoreError, isA<NetworkFailure>());
  });

  test('applyFilters recharge avec la catégorie et le texte', () async {
    when(() => repo.fetchPage(category: null, query: ''))
        .thenAnswer((_) async => PageResult(items: [_a('1')], nextCursor: null));
    when(() => repo.fetchPage(category: 'examens', query: 'session'))
        .thenAnswer((_) async => PageResult(items: [_a('9')], nextCursor: null));
    await container.read(announcementsControllerProvider.future);
    await controller().applyFilters(category: 'examens', query: 'session');
    expect(state().items, [_a('9')]);
    expect(state().category, 'examens');
  });

  test(
    'une réponse plus ancienne ne remplace pas la recherche la plus récente',
    () async {
      when(() => repo.fetchPage(category: null, query: ''))
          .thenAnswer((_) async => PageResult(items: [_a('1')], nextCursor: null));
      final lente = Completer<PageResult<Announcement>>();
      when(() => repo.fetchPage(category: null, query: 'bib'))
          .thenAnswer((_) => lente.future);
      when(() => repo.fetchPage(category: null, query: 'bibliotheque'))
          .thenAnswer((_) async => PageResult(items: [_a('7')], nextCursor: null));
      await container.read(announcementsControllerProvider.future);
      final premiere = controller().applyFilters(query: 'bib');
      await controller().applyFilters(query: 'bibliotheque');
      lente.complete(PageResult(items: [_a('2')], nextCursor: null));
      await premiere;
      expect(state().query, 'bibliotheque');
      expect(state().items, [_a('7')]);
    },
  );

  test('hors ligne : la page vient du cache et le contrôleur le signale', () async {
    when(() => repo.fetchPage(category: null, query: ''))
        .thenAnswer((_) async => PageResult(items: [_a('1')], nextCursor: null, fromCache: true));
    await container.read(announcementsControllerProvider.future);
    expect(state().offline, isTrue);
  });
}
