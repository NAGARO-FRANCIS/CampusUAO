import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme.dart';
import '../../announcements/presentation/announcements_controller.dart';
import '../../auth/presentation/session.dart';
import '../../bookings/data/bookings_repository.dart';
import '../../bookings/domain/booking.dart';
import '../../incidents/data/incidents_repository.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).value;
    final announcements = ref.watch(announcementsControllerProvider);
    final bookingsRefresh = ref.watch(refreshMyBookingsProvider);
    final incidentsRefresh = ref.watch(refreshIncidentsProvider);
    final bookings = ref.watch(myBookingsProvider).value ?? const <Booking>[];
    final incidents = ref.watch(myIncidentsProvider).value ?? const [];
    final now = DateTime.now();
    final upcoming =
        bookings
            .where(
              (booking) =>
                  booking.startsAt.isAfter(now) &&
                  booking.status != BookingStatus.conflict &&
                  booking.status != BookingStatus.cancelling,
            )
            .toList()
          ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    final nextBooking = upcoming.isEmpty ? null : upcoming.first;
    final openIncidents = incidents
        .where((incident) => incident.status != 'resolu')
        .length;
    final firstName = user?.fullName.split(' ').first ?? 'Étudiant';
    final greeting = switch (now.hour) {
      < 12 => 'Bonjour',
      < 18 => 'Bon après-midi',
      _ => 'Bonsoir',
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'CampusUAO',
          style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -.4),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: CircleAvatar(
              radius: 19,
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              child: Text(
                firstName.isEmpty ? 'U' : firstName[0].toUpperCase(),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          _WelcomeCard(
            greeting: greeting,
            firstName: firstName,
            date: DateFormat('EEEE d MMMM', 'fr_FR').format(now),
          ),
          if (bookingsRefresh.hasError || incidentsRefresh.hasError) ...[
            const SizedBox(height: 12),
            _SyncNotice(
              onRetry: () {
                ref.invalidate(refreshMyBookingsProvider);
                ref.invalidate(refreshIncidentsProvider);
              },
            ),
          ],
          const SizedBox(height: 24),
          Text(
            'Accès rapide',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _QuickAction(
                  icon: Icons.meeting_room_outlined,
                  label: 'Réserver une salle',
                  color: Theme.of(context).colorScheme.primary,
                  onTap: () => context.go('/salles'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _QuickAction(
                  icon: Icons.add_a_photo_outlined,
                  label: 'Signaler un problème',
                  color: Theme.of(context).colorScheme.tertiary,
                  onTap: () => context.go('/signalements/nouveau'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _SummaryCard(
                  icon: Icons.event_available_outlined,
                  label: 'Réservations à venir',
                  value: '${upcoming.length}',
                  color: Theme.of(context).colorScheme.primary,
                  onTap: () => context.go('/salles/mes-reservations'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _SummaryCard(
                  icon: Icons.build_outlined,
                  label: 'Signalements ouverts',
                  value: '$openIncidents',
                  color: Theme.of(context).colorScheme.tertiary,
                  onTap: () => context.go('/signalements'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _SectionHeading(
            title: 'Prochaine réservation',
            actionLabel: 'Tout voir',
            onAction: () => context.go('/salles/mes-reservations'),
          ),
          const SizedBox(height: 10),
          if (nextBooking == null)
            _EmptyHighlight(
              icon: Icons.event_note_outlined,
              title: 'Aucune réservation à venir',
              subtitle:
                  'Trouvez une salle pour votre prochain travail de groupe.',
              actionLabel: 'Voir les salles',
              onAction: () => context.go('/salles'),
            )
          else
            _NextBookingCard(booking: nextBooking),
          const SizedBox(height: 24),
          _SectionHeading(
            title: 'À la une',
            actionLabel: 'Toutes les annonces',
            onAction: () => context.go('/annonces'),
          ),
          const SizedBox(height: 10),
          announcements.when(
            loading: () => const _LoadingHighlight(),
            error: (error, stackTrace) => _EmptyHighlight(
              icon: Icons.wifi_off_rounded,
              title: 'Annonces indisponibles',
              subtitle: 'Réessayez depuis l’onglet Annonces.',
              actionLabel: 'Ouvrir les annonces',
              onAction: () => context.go('/annonces'),
            ),
            data: (state) => state.items.isEmpty
                ? _EmptyHighlight(
                    icon: Icons.campaign_outlined,
                    title: 'Restez informé',
                    subtitle:
                        'Les annonces officielles de l’université apparaîtront ici.',
                    actionLabel: 'Voir les annonces',
                    onAction: () => context.go('/annonces'),
                  )
                : Column(
                    children: [
                      for (final announcement in state.items.take(2))
                        Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 6,
                            ),
                            leading: CircleAvatar(
                              backgroundColor: Theme.of(
                                context,
                              ).colorScheme.secondaryContainer,
                              child: Icon(
                                Icons.campaign_outlined,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSecondaryContainer,
                              ),
                            ),
                            title: Text(
                              announcement.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 5),
                              child: Text(
                                announcement.category.replaceAll('-', ' '),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () =>
                                context.go('/annonces/${announcement.id}'),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({
    required this.greeting,
    required this.firstName,
    required this.date,
  });

  final String greeting;
  final String firstName;
  final String date;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [AppTheme.seed, Color(0xFF145C47)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -14,
            top: -25,
            child: Icon(
              Icons.school_rounded,
              size: 125,
              color: Colors.white.withValues(alpha: .08),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                date[0].toUpperCase() + date.substring(1),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: .8),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                '$greeting, $firstName 👋',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 25,
                  height: 1.2,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.5,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                'Votre campus, vos services, au même endroit.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: .88),
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.accent,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: const Text(
                  'UNIVERSITÉ ALASSANE OUATTARA',
                  style: TextStyle(
                    color: Color(0xFF352400),
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .7,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 25),
              const SizedBox(height: 14),
              Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 3),
              const Icon(Icons.arrow_forward_rounded, size: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        TextButton(onPressed: onAction, child: Text(actionLabel)),
      ],
    );
  }
}

class _NextBookingCard extends StatelessWidget {
  const _NextBookingCard({required this.booking});
  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final when = DateFormat('EEEE d MMMM', 'fr_FR').format(booking.startsAt);
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => context.go('/salles/mes-reservations'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 58,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.meeting_room_outlined,
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.roomName,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${when[0].toUpperCase()}${when.substring(1)} · ${booking.slotStart}–${booking.slotEnd}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 7),
                    Text(
                      booking.status.label,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

class _SyncNotice extends StatelessWidget {
  const _SyncNotice({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off_outlined, color: scheme.onErrorContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Synchronisation impossible. Les données enregistrées restent disponibles.',
              style: TextStyle(color: scheme.onErrorContainer, fontSize: 12),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: Text(
              'Réessayer',
              style: TextStyle(color: scheme.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyHighlight extends StatelessWidget {
  const _EmptyHighlight({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Icon(icon, size: 30, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                  TextButton(
                    onPressed: onAction,
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    child: Text(actionLabel),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoadingHighlight extends StatelessWidget {
  const _LoadingHighlight();

  @override
  Widget build(BuildContext context) => const Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: EdgeInsets.all(24),
      child: Center(child: CircularProgressIndicator()),
    ),
  );
}
