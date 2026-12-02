import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/failures.dart';
import '../data/announcements_repository.dart';
import '../domain/announcement.dart';

const _unset = Object();

/// État de la liste : les annonces déjà chargées,
/// le curseur suivant et les filtres en vigueur.
class AnnouncementsState {
  const AnnouncementsState({
    this.items = const <Announcement>[],
    this.nextCursor,
    this.loadingMore = false,
    this.category,
    this.query = '',
    this.loadMoreError,
    this.offline = false,
  });

  final List<Announcement> items;
  final String? nextCursor;
  final bool loadingMore;
  final String? category;
  final String query;
  final AppFailure? loadMoreError;

  /// true quand la première page vient de la base locale (serveur injoignable).
  final bool offline;

  AnnouncementsState copyWith({
    List<Announcement>? items,
    Object? nextCursor = _unset,
    bool? loadingMore,
    Object? category = _unset,
    String? query,
    Object? loadMoreError = _unset,
    bool? offline,
  }) {
    return AnnouncementsState(
      items: items ?? this.items,
      nextCursor: identical(nextCursor, _unset)
          ? this.nextCursor
          : nextCursor as String?,
      loadingMore: loadingMore ?? this.loadingMore,
      category: identical(category, _unset)
          ? this.category
          : category as String?,
      query: query ?? this.query,
      loadMoreError: identical(loadMoreError, _unset)
          ? this.loadMoreError
          : loadMoreError as AppFailure?,
      offline: offline ?? this.offline,
    );
  }
}

class AnnouncementsController extends AsyncNotifier<AnnouncementsState> {
  AnnouncementsRepository get _repo =>
      ref.read(announcementsRepositoryProvider);

  /// Numéro de la dernière recherche lancée ; une réponse ancienne est ignorée.
  int _generation = 0;

  @override
  Future<AnnouncementsState> build() => _firstPage(const AnnouncementsState());

  Future<AnnouncementsState> _firstPage(AnnouncementsState filters) async {
    final page = await _repo.fetchPage(
      category: filters.category,
      query: filters.query,
    );
    return filters.copyWith(
      items: page.items,
      nextCursor: page.nextCursor,
      offline: page.fromCache,
    );
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || current.nextCursor == null || current.loadingMore) {
      return;
    }
    final generation = _generation;
    state = AsyncData(
      current.copyWith(loadingMore: true, loadMoreError: null),
    );
    try {
      final page = await _repo.fetchPage(
        cursor: current.nextCursor,
        category: current.category,
        query: current.query,
      );
      if (generation != _generation) return; // les filtres ont changé entretemps
      state = AsyncData(
        current.copyWith(
          items: [...current.items, ...page.items],
          nextCursor: page.nextCursor,
          loadingMore: false,
        ),
      );
    } on AppFailure catch (e) {
      if (generation != _generation) return;
      // on garde la liste déjà chargée ; l'écran propose de réessayer
      state = AsyncData(
        current.copyWith(loadingMore: false, loadMoreError: e),
      );
    }
  }

  Future<void> applyFilters({String? category, String query = ''}) async {
    final generation = ++_generation;
    state = const AsyncLoading();
    final result = await AsyncValue.guard(
      () => _firstPage(AnnouncementsState(category: category, query: query)),
    );
    if (generation == _generation) {
      state = result; // sinon : une recherche plus récente est en cours
    }
  }

  Future<void> refresh() {
    final current = state.value;
    return applyFilters(
      category: current?.category,
      query: current?.query ?? '',
    );
  }
}

final announcementsControllerProvider =
    AsyncNotifierProvider<AnnouncementsController, AnnouncementsState>(
      AnnouncementsController.new,
    );

final announcementDetailProvider = FutureProvider.autoDispose
    .family<Announcement, String>(
      (ref, id) => ref.watch(announcementsRepositoryProvider).byId(id),
    );
