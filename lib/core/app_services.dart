import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/domain/user.dart';
import '../features/auth/presentation/session.dart';
import '../features/bookings/data/bookings_repository.dart';
import '../features/bookings/domain/booking.dart';
import '../features/reminders/reminder_service.dart';
import 'network/connectivity.dart';
import 'sync/sync_service.dart';

/// Services qui tournent tant que l'application est ouverte.
/// Regardé (ref.watch) par CampusApp pour rester actif.
final appServicesProvider = Provider<void>((ref) {
  final sync = ref.watch(syncServiceProvider);
  void runSync() => unawaited(sync.sync());

  // Déclencheur 1 : chaque action (réserver, annuler) appelle sync() elle-même (dépôt).
  // Déclencheur 2 : retour du réseau.
  ref.listen<AsyncValue<bool>>(isOnlineProvider, (previous, next) {
    if (previous?.value == false && next.value == true) runSync();
  });

  // Déclencheur 3 : retour de l'application au premier plan.
  final lifecycle = AppLifecycleListener(onResume: runSync);
  ref.onDispose(lifecycle.dispose);

  // Déclencheur 4 : connexion réussie (ou session restaurée au démarrage).
  ref.listen<AsyncValue<User?>>(sessionProvider, (previous, next) {
    if (previous?.value == null && next.value != null) runSync();
  }, fireImmediately: true);

  // Rappels : resynchronisés à chaque changement des réservations.
  final reminders = ref.watch(reminderServiceProvider);
  ref.listen<AsyncValue<List<Booking>>>(myBookingsProvider, (previous, next) {
    final bookings = next.value;
    if (bookings != null) {
      unawaited(reminders.resync(bookings).catchError((Object _) {}));
    }
  }, fireImmediately: true);
});
