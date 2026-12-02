import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/state_views.dart';
import '../data/bookings_repository.dart';
import '../domain/booking.dart';

class RoomsPage extends ConsumerStatefulWidget {
  const RoomsPage({super.key});

  @override
  ConsumerState<RoomsPage> createState() => _RoomsPageState();
}

class _RoomsPageState extends ConsumerState<RoomsPage> {
  final _search = TextEditingController();
  int? _minimumCapacity;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Rafraîchit la liste depuis le serveur à l'ouverture ; hors ligne, la base suffit.
    final refreshing = ref.watch(refreshRoomsProvider);
    final rooms = ref.watch(roomsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Salles du campus',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Actualiser les salles',
            onPressed: () => ref.invalidate(refreshRoomsProvider),
            icon: const Icon(Icons.refresh_rounded),
          ),
          TextButton.icon(
            onPressed: () => context.go('/salles/mes-reservations'),
            icon: const Icon(Icons.event_note),
            label: const Text('Réservations'),
          ),
        ],
        bottom: refreshing.isLoading
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(minHeight: 2),
              )
            : null,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: _RoomsBanner(
                  count: rooms.value?.length,
                  isRefreshing: refreshing.isLoading,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_rounded),
                    hintText: 'Rechercher par salle ou équipement',
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Effacer la recherche',
                            onPressed: () {
                              _search.clear();
                              setState(() {});
                            },
                            icon: const Icon(Icons.close_rounded),
                          ),
                  ),
                ),
              ),
              SizedBox(
                height: 58,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  children: [
                    _capacityChip(null, 'Toutes les capacités'),
                    _capacityChip(20, '20+ places'),
                    _capacityChip(50, '50+ places'),
                  ],
                ),
              ),
              Expanded(
                child: AsyncValueView<List<Room>>(
                  value: rooms,
                  onRetry: () => ref.invalidate(refreshRoomsProvider),
                  isEmpty: (list) => list.isEmpty,
                  emptyMessage: refreshing.hasError
                      ? '${messageOf(refreshing.error!)}\nLes salles seront disponibles dès que le serveur répond.'
                      : 'Aucune salle n’est encore disponible.',
                  data: (list) {
                    final query = _search.text.trim().toLowerCase();
                    final filtered = list.where((room) {
                      final matchesQuery =
                          query.isEmpty ||
                          room.name.toLowerCase().contains(query) ||
                          room.equipment.any(
                            (equipment) =>
                                equipment.toLowerCase().contains(query),
                          );
                      final matchesCapacity =
                          _minimumCapacity == null ||
                          room.capacity >= _minimumCapacity!;
                      return matchesQuery && matchesCapacity;
                    }).toList();

                    return RefreshIndicator(
                      onRefresh: () => ref.refresh(refreshRoomsProvider.future),
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
                            child: Text(
                              '${filtered.length} salle${filtered.length == 1 ? '' : 's'} disponible${filtered.length == 1 ? '' : 's'}',
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                          ),
                          if (filtered.isEmpty)
                            const Padding(
                              padding: EdgeInsets.only(top: 52),
                              child: EmptyView(
                                message:
                                    'Aucune salle ne correspond à ces critères.',
                                icon: Icons.search_off_rounded,
                              ),
                            )
                          else
                            for (final room in filtered)
                              _RoomCard(
                                room: room,
                                onTap: () => context.go('/salles/${room.id}'),
                              ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _capacityChip(int? capacity, String label) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: FilterChip(
          label: Text(label),
          selected: _minimumCapacity == capacity,
          onSelected: (_) => setState(() => _minimumCapacity = capacity),
        ),
      );
}

class _RoomsBanner extends StatelessWidget {
  const _RoomsBanner({required this.count, required this.isRefreshing});

  final int? count;
  final bool isRefreshing;

  @override
  Widget build(BuildContext context) {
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
                  'Un espace pour travailler',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  isRefreshing
                      ? 'Mise à jour des disponibilités…'
                      : count == null
                      ? 'Trouvez la salle adaptée à votre groupe.'
                      : '$count salle${count == 1 ? '' : 's'} référencée${count == 1 ? '' : 's'} sur le campus.',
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
            child: const Icon(
              Icons.meeting_room_rounded,
              color: Colors.white,
              size: 27,
            ),
          ),
        ],
      ),
    );
  }
}

class _RoomCard extends StatelessWidget {
  const _RoomCard({required this.room, required this.onTap});

  final Room room;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(
                  Icons.meeting_room_outlined,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      room.name,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${room.capacity} places · ${room.buildingId}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (room.equipment.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final item in room.equipment.take(3))
                            Chip(
                              label: Text(item),
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              side: BorderSide.none,
                              backgroundColor: scheme.surfaceContainerHigh,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: scheme.outline),
            ],
          ),
        ),
      ),
    );
  }
}
