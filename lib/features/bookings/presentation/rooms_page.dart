import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/state_views.dart';
import '../data/bookings_repository.dart';
import '../domain/booking.dart';

class RoomsPage extends ConsumerWidget {
  const RoomsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Rafraîchit la liste depuis le serveur à l'ouverture ; hors ligne, la base suffit.
    final refreshing = ref.watch(refreshRoomsProvider);
    final rooms = ref.watch(roomsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Salles'),
        actions: [
          TextButton.icon(
            onPressed: () => context.go('/salles/mes-reservations'),
            icon: const Icon(Icons.event_note),
            label: const Text('Mes réservations'),
          ),
        ],
        bottom: refreshing.isLoading
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(minHeight: 2),
              )
            : null,
      ),
      body: AsyncValueView<List<Room>>(
        value: rooms,
        isEmpty: (list) => list.isEmpty,
        emptyMessage: refreshing.hasError
            ? '${messageOf(refreshing.error!)}\nLa liste des salles apparaîtra après une première connexion.'
            : 'Aucune salle pour le moment.',
        data: (list) => RefreshIndicator(
          onRefresh: () => ref.refresh(refreshRoomsProvider.future),
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: list.length,
            separatorBuilder: (context, i) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final room = list[i];
              return ListTile(
                leading: const CircleAvatar(child: Icon(Icons.meeting_room)),
                title: Text(room.name),
                subtitle: Text(
                  '${room.capacity} places · ${room.equipment.join(', ')}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.go('/salles/${room.id}'),
              );
            },
          ),
        ),
      ),
    );
  }
}
