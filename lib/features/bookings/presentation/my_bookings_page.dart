import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format.dart';
import '../../../core/widgets/state_views.dart';
import '../data/bookings_repository.dart';
import '../domain/booking.dart';

class MyBookingsPage extends ConsumerWidget {
  const MyBookingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final refreshing = ref.watch(refreshMyBookingsProvider);
    final bookings = ref.watch(myBookingsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mes réservations'),
        bottom: refreshing.isLoading
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(minHeight: 2),
              )
            : null,
      ),
      body: AsyncValueView<List<Booking>>(
        value: bookings,
        isEmpty: (list) => list.isEmpty,
        emptyMessage: 'Aucune réservation à venir.',
        data: (list) => RefreshIndicator(
          onRefresh: () => ref.refresh(refreshMyBookingsProvider.future),
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: list.length,
            separatorBuilder: (context, i) => const Divider(height: 1),
            itemBuilder: (context, i) => _BookingCard(booking: list[i]),
          ),
        ),
      ),
    );
  }
}

class _BookingCard extends ConsumerWidget {
  const _BookingCard({required this.booking});
  final Booking booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = booking;
    final repo = ref.read(bookingsRepositoryProvider);
    final theme = Theme.of(context);

    Color statusColor;
    switch (b.status) {
      case BookingStatus.confirmed:
        statusColor = theme.colorScheme.primary;
      case BookingStatus.pending:
        statusColor = Colors.orange;
      case BookingStatus.cancelling:
        statusColor = Colors.grey;
      case BookingStatus.conflict:
        statusColor = theme.colorScheme.error;
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                StatusChip(label: b.status.label, color: statusColor),
                const Spacer(),
                Text(
                  frenchDayFromIso(b.date),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(b.roomName, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text('Créneau : de ${b.slotStart} à ${b.slotEnd}'),
            if (b.status == BookingStatus.conflict && b.message != null) ...[
              const SizedBox(height: 8),
              Text(
                b.message!,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (b.status == BookingStatus.pending)
                  OutlinedButton(
                    onPressed: () => repo.cancel(b),
                    child: const Text('Annuler'),
                  ),
                if (b.status == BookingStatus.conflict) ...[
                  TextButton(
                    onPressed: () {
                      repo.dismiss(b);
                      context.go('/salles/${b.roomId}');
                    },
                    child: const Text('Choisir un autre créneau'),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
