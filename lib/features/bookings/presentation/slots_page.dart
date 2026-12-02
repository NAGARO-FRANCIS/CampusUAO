import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/failures.dart';
import '../../../core/format.dart';
import '../../../core/widgets/state_views.dart';
import '../../reminders/reminder_service.dart';
import '../data/bookings_repository.dart';
import '../domain/booking.dart';

class SlotsPage extends ConsumerStatefulWidget {
  const SlotsPage({super.key, required this.roomId, this.initialDate});
  final String roomId;
  final String? initialDate;

  @override
  ConsumerState<SlotsPage> createState() => _SlotsPageState();
}

class _SlotsPageState extends ConsumerState<SlotsPage> {
  late DateTime _date;
  static const horizonDays = 30;

  @override
  void initState() {
    super.initState();
    _date = widget.initialDate != null
        ? DateTime.parse(widget.initialDate!)
        : _nextOpenDay(DateTime.now());
  }

  static DateTime _nextOpenDay(DateTime from) {
    var d = DateTime(from.year, from.month, from.day);
    while (d.weekday == DateTime.sunday) {
      d = d.add(const Duration(days: 1));
    }
    return d;
  }

  SlotsKey get _key => (roomId: widget.roomId, date: isoDate(_date));

  Future<void> _pickDate() async {
    final today = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(today.year, today.month, today.day),
      lastDate: today.add(const Duration(days: horizonDays)),
      selectableDayPredicate: (d) => d.weekday != DateTime.sunday,
      helpText: 'Choisir une date',
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _book(Room room, Slot slot) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmer la réservation'),
        content: Text(
          '${room.name}\n${frenchDay(_date)}, de ${slot.start} à ${slot.end}'
          '${slot.state == SlotState.unknown ? "\n\nHors ligne : la disponibilité sera vérifiée au retour du réseau." : ""}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Réserver'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(bookingsRepositoryProvider).book(
            room: room,
            date: isoDate(_date),
            slot: slot,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Réservation enregistrée.')),
      );
      ref.invalidate(slotsProvider(_key));
      // Autorisation des notifications demandée après la première réservation
      await ref.read(reminderSchedulerProvider).requestPermission();
    } on AppFailure catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final rooms = ref.watch(roomsProvider).value ?? const <Room>[];
    final matchingRooms = rooms.where((r) => r.id == widget.roomId);
    final room = matchingRooms.isEmpty ? null : matchingRooms.first;
    final slots = ref.watch(slotsProvider(_key));

    return Scaffold(
      appBar: AppBar(title: Text(room?.name ?? 'Salle')),
      body: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.calendar_today),
            title: Text(frenchDay(_date)),
            trailing: TextButton(
              onPressed: _pickDate,
              child: const Text('Changer'),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: AsyncValueView<DaySlots>(
              value: slots,
              onRetry: () => ref.invalidate(slotsProvider(_key)),
              data: (day) {
                if (day.closed) {
                  return const EmptyView(
                    message: 'Les salles sont fermées ce jour-là.',
                    icon: Icons.block,
                  );
                }
                return ListView(
                  children: [
                    if (day.neverFetched)
                      const _Hint(
                        'Hors ligne : disponibilité inconnue pour cette date. Le serveur confirmera.',
                      )
                    else if (day.fromCache)
                      _Hint(
                        'Hors ligne : état au ${frenchDateTime(day.cachedAt!)}.',
                      ),
                    for (final slot in day.slots)
                      _SlotTile(
                        slot: slot,
                        onTap: room != null && slot.state.bookable
                            ? () => _book(room, slot)
                            : null,
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SlotTile extends StatelessWidget {
  const _SlotTile({required this.slot, this.onTap});
  final Slot slot;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (color, icon) = switch (slot.state) {
      SlotState.free => (Colors.green.shade700, Icons.check_circle_outline),
      SlotState.taken => (scheme.outline, Icons.block),
      SlotState.mine => (scheme.primary, Icons.person),
      SlotState.pending => (Colors.orange.shade800, Icons.schedule),
      SlotState.unknown => (scheme.tertiary, Icons.help_outline),
    };
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text('${slot.start} – ${slot.end}'),
      trailing: StatusChip(label: slot.state.label, color: color),
      onTap: onTap,
      enabled: onTap != null || slot.state != SlotState.taken,
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        color: Theme.of(context).colorScheme.secondaryContainer,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Text(text),
      );
}
