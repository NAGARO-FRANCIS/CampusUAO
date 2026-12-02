import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../core/sync/sync_service.dart';
import '../../auth/presentation/session.dart';
import '../../reminders/reminder_service.dart';

/// Debug seulement : vérifie la configuration des notifications sans attendre une réservation.
Future<void> _testReminder(BuildContext context, WidgetRef ref) async {
  final scheduler = ref.read(reminderSchedulerProvider);
  await scheduler.requestPermission();
  await scheduler.schedule(
    id: 999,
    title: 'Rappel de test',
    body: 'Les rappels de réservation fonctionnent.',
    at: DateTime.now().add(const Duration(minutes: 1)),
  );
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Rappel programmé dans environ 1 minute.'),
      ),
    );
  }
}

/// La déconnexion efface la file d'attente : on prévient si des opérations
/// n'ont pas été envoyées.
Future<void> _logout(BuildContext context, WidgetRef ref) async {
  final pending = await ref.read(syncServiceProvider).pendingCount();
  if (!context.mounted) return;
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Se déconnecter ?'),
      content: Text(pending == 0
          ? 'Vous devrez vous reconnecter pour utiliser l\'application.'
          : '$pending opération(s) pas encore envoyée(s) seront perdues. '
              'Reconnectez-vous au réseau avant de vous déconnecter pour les envoyer.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Se déconnecter'),
        ),
      ],
    ),
  );
  if (ok == true) await ref.read(sessionProvider.notifier).logout();
}

class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).value;
    final theme = Theme.of(context);
    final name = user?.fullName ?? 'Utilisateur CampusUAO';
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Mon profil',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: const LinearGradient(
                colors: [Color(0xFF0B6E4F), Color(0xFF154C3C)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 29,
                      backgroundColor: Colors.white.withValues(alpha: .16),
                      child: Text(
                        initials.isEmpty ? 'U' : initials,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .14),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        user?.isAdmin == true ? 'ADMINISTRATION' : 'ÉTUDIANT',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: .6,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  user?.email ?? 'Adresse e-mail non renseignée',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: .85),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Icon(
                      Icons.groups_2_outlined,
                      color: Colors.white,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        user?.group ?? 'Groupe non renseigné',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (user?.id case final id?)
                      IconButton(
                        tooltip: 'Copier l’identifiant du compte',
                        visualDensity: VisualDensity.compact,
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: id));
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Identifiant copié.'),
                              ),
                            );
                          }
                        },
                        icon: const Icon(
                          Icons.copy_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Mes services',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          _ProfileAction(
            icon: Icons.event_available_outlined,
            title: 'Mes réservations',
            subtitle: 'Consulter ou annuler un créneau réservé',
            onTap: () => context.go('/salles/mes-reservations'),
          ),
          _ProfileAction(
            icon: Icons.report_gmailerrorred_outlined,
            title: 'Mes signalements',
            subtitle: 'Suivre les problèmes signalés sur le campus',
            onTap: () => context.go('/signalements'),
          ),
          _ProfileAction(
            icon: Icons.campaign_outlined,
            title: 'Annonces officielles',
            subtitle: 'Les informations publiées par l’université',
            onTap: () => context.go('/annonces'),
          ),
          if (kDebugMode)
            Card(
              child: ListTile(
                leading: const Icon(Icons.notifications_active_outlined),
                title: const Text('Tester un rappel'),
                subtitle: const Text('Outil de vérification développeur'),
                onTap: () => _testReminder(context, ref),
              ),
            ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: () => _logout(context, ref),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Se déconnecter'),
            style: OutlinedButton.styleFrom(
              foregroundColor: theme.colorScheme.error,
              side: BorderSide(color: theme.colorScheme.error),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileAction extends StatelessWidget {
  const _ProfileAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: scheme.secondaryContainer,
          child: Icon(icon, color: scheme.onSecondaryContainer),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );
  }
}
