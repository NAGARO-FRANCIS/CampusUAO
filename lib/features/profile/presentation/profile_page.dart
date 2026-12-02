import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: ListView(
        children: [
          ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person)),
            title: Text(user?.fullName ?? ''),
            subtitle: Text(user?.email ?? ''),
          ),
          ListTile(
            leading: const Icon(Icons.groups_outlined),
            title: const Text('Groupe'),
            subtitle: Text(user?.group ?? '—'),
          ),
          if (kDebugMode)
            ListTile(
              leading: const Icon(Icons.notifications_active),
              title: const Text('Tester un rappel (debug)'),
              onTap: () => _testReminder(context, ref),
            ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.all(16),
            child: OutlinedButton.icon(
              onPressed: () => _logout(context, ref),
              icon: const Icon(Icons.logout),
              label: const Text('Se déconnecter'),
            ),
          ),
        ],
      ),
    );
  }
}
