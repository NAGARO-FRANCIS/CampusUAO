import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../bookings/domain/booking.dart';

/// Ce dont le service de rappels a besoin : remplaçable par un faux dans les
/// tests.
abstract interface class ReminderScheduler {
  Future<void> cancelAll();
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
  });
  Future<void> requestPermission();
}

/// Identifiant de notification stable pour une réservation.
/// String.hashCode n'est PAS garanti identique d'un lancement de
/// l'application à l'autre.
int notificationId(String bookingId) =>
    bookingId.codeUnits.fold(7, (h, c) => (h * 31 + c) & 0x7fffffff);

/// Plutôt que programmer et annuler les rappels un par un, on les
/// resynchronise tous à chaque changement de la table des réservations.
class ReminderService {
  ReminderService(this._scheduler, {DateTime Function()? clock})
      : _now = clock ?? DateTime.now;
  final ReminderScheduler _scheduler;
  final DateTime Function() _now;

  static const advance = Duration(minutes: 15);

  Future<void> resync(List<Booking> bookings) async {
    await _scheduler.cancelAll();
    final now = _now();
    for (final b in bookings) {
      if (b.status != BookingStatus.confirmed &&
          b.status != BookingStatus.pending) {
        continue;
      }
      final at = b.startsAt.subtract(advance);
      if (!at.isAfter(now)) continue;
      await _scheduler.schedule(
        id: notificationId(b.id),
        title: 'Réservation dans 15 minutes',
        body: '${b.roomName}, de ${b.slotStart} à ${b.slotEnd}',
        at: at,
      );
    }
  }
}

// ----------------------------------------------------------------------------
// Implémentation avec flutter_local_notifications
// ----------------------------------------------------------------------------

final notificationsPlugin = FlutterLocalNotificationsPlugin();

const _details = NotificationDetails(
  android: AndroidNotificationDetails(
    'rappels',
    'Rappels de réservation',
    channelDescription: 'Rappel 15 minutes avant une réservation de salle',
    importance: Importance.high,
    priority: Priority.high,
  ),
);

/// À appeler avant runApp.
Future<void> initNotifications() async {
  tzdata.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation('Africa/Abidjan'));
  await notificationsPlugin.initialize(
    const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    ),
  );
}

class LocalNotificationsScheduler implements ReminderScheduler {
  @override
  Future<void> cancelAll() => notificationsPlugin.cancelAll();

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
  }) =>
      notificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        tz.TZDateTime.from(at, tz.local),
        _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );

  @override
  Future<void> requestPermission() async {
    await notificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }
}

final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (ref) => LocalNotificationsScheduler(),
);

final reminderServiceProvider = Provider<ReminderService>(
  (ref) => ReminderService(ref.watch(reminderSchedulerProvider)),
);
