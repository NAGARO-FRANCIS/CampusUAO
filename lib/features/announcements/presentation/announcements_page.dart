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
      appBar: AppBar(title: const Text('Annonces')),
      body: Column(
        children: [
          if (offline)
            const _InfoBar(
              text: 'Hors ligne : annonces enregistrées sur le téléphone.',
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              controller: _search,
              onChanged: _onSearchChanged,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Rechercher une annonce',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
