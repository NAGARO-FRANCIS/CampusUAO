import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/announcement.dart';
import 'announcements_controller.dart';

class AnnouncementsPage extends ConsumerStatefulWidget {
  const AnnouncementsPage({super.key});

  @override
  ConsumerState<AnnouncementsPage> createState() => _AnnouncementsPageState();
}

class _AnnouncementsPageState extends ConsumerState<AnnouncementsPage> {
  final _search = TextEditingController();
  Timer? _debounce;
  String? _category;

  AnnouncementsController get _controller =>
      ref.read(announcementsControllerProvider.notifier);

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  /// Recherche temporisée : une seule requête 400 ms après la dernière frappe.
  void _onSearchChanged(String text) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _apply);
  }

  void _apply() => _controller.applyFilters(
        category: _category,
        query: _search.text.trim(),
      );

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(announcementsControllerProvider);
    final offline = value.value?.offline ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Annonces',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Actualiser les annonces',
            onPressed: _controller.refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (offline)
                const _InfoBar(
                  text: 'Hors ligne : annonces enregistrées sur le téléphone.',
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: _AnnouncementsBanner(
                  count: value.value?.items.length,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                child: TextField(
                  controller: _search,
                  onChanged: _onSearchChanged,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: 'Rechercher une annonce',
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Effacer la recherche',
                            onPressed: () {
                              _search.clear();
                              _onSearchChanged('');
                            },
                            icon: const Icon(Icons.close_rounded),
                          ),
                  ),
                ),
              ),
              SizedBox(
                height: 56,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  children: [
                    _chip(null, 'Toutes'),
                    for (final e in announcementCategories.entries)
                      _chip(e.key, e.value),
                  ],
                ),
              ),
              Expanded(
                child: AsyncValueView<AnnouncementsState>(
                  value: value,
                  onRetry: _apply,
                  isEmpty: (s) => s.items.isEmpty,
                  emptyMessage: 'Aucune annonce ne correspond.',
                  data: (s) => RefreshIndicator(
                    onRefresh: _controller.refresh,
                    child: _AnnouncementsList(
                      state: s,
                      onLoadMore: _controller.loadMore,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(String? key, String label) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: FilterChip(
          label: Text(label),
          selected: _category == key,
          onSelected: (_) {
            setState(() => _category = key);
            _apply();
          },
        ),
      );
}

class _AnnouncementsBanner extends StatelessWidget {
  const _AnnouncementsBanner({required this.count});

  final int? count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: [Color(0xFF0B6E4F), Color(0xFF154C3C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'L’actualité du campus',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  count == null
                      ? 'Les informations officielles de votre université.'
                      : '$count annonce${count == 1 ? '' : 's'} chargée${count == 1 ? '' : 's'} actuellement.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: .86),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .14),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(
              Icons.campaign_rounded,
              color: scheme.onPrimary,
              size: 28,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bandeau d'information au-dessus de la liste (annonces lues dans la base locale).
class _InfoBar extends StatelessWidget {
  const _InfoBar({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: scheme.secondaryContainer,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(
        text,
        style: TextStyle(color: scheme.onSecondaryContainer),
      ),
    );
  }
}

class _AnnouncementsList extends StatelessWidget {
  const _AnnouncementsList({
    required this.state,
    required this.onLoadMore,
  });
  final AnnouncementsState state;
  final Future<void> Function() onLoadMore;

  @override
  Widget build(BuildContext context) {
    final hasMore = state.nextCursor != null;
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: state.items.length + (hasMore ? 1 : 0),
      itemBuilder: (context, i) {
        if (i < state.items.length) {
          return _AnnouncementCard(announcement: state.items[i]);
        }
        // Dernier élément : on charge la page suivante.
        if (state.loadMoreError != null) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text(
                  state.loadMoreError!.message,
                  textAlign: TextAlign.center,
                ),
                TextButton(
                  onPressed: onLoadMore,
                  child: const Text('Réessayer'),
                ),
              ],
            ),
          );
        }
        if (!state.loadingMore) {
          WidgetsBinding.instance.addPostFrameCallback((_) => onLoadMore());
        }
        return const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        );
      },
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  const _AnnouncementCard({required this.announcement});
  final Announcement announcement;

  @override
  Widget build(BuildContext context) {
    final a = announcement;
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.go('/annonces/${a.id}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  StatusChip(
                    label: announcementCategories[a.category] ?? a.category,
                    color: theme.colorScheme.primary,
                  ),
                  const Spacer(),
                  Text(
                    frenchDateTime(a.publishedAt),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(a.title, style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(a.body, maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    );
  }
}
