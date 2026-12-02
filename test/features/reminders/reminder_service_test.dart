import 'package:campus_uao/features/bookings/domain/booking.dart';
import 'package:campus_uao/features/reminders/reminder_service.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeScheduler implements ReminderScheduler {
  final scheduled = <({int id, DateTime at})>[];
  int cancelAllCalls = 0;

  @override
  Future<void> cancelAll() async {
    cancelAllCalls++;
    scheduled.clear();
  }

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
  }) async =>
      scheduled.add((id: id, at: at));

  @override
  Future<void> requestPermission() async {}
}

Booking _b(
  String id,
  BookingStatus status, {
  String date = '2026-12-02',
  String start = '09:30',
}) =>
    Booking(
      id: id,
      roomId: 'salle-a101',
      roomName: 'Salle A101',
      date: date,
      slotStart: start,
      slotEnd: '11:30',
      status: status,
    );

void main() {
  final now = DateTime(2026, 12, 1, 12);
  late FakeScheduler scheduler;
  late ReminderService service;

  setUp(() {
    scheduler = FakeScheduler();
    service = ReminderService(scheduler, clock: () => now);
  });

  test(
    'un rappel 15 minutes avant chaque réservation confirmée ou en attente',
    () async {
      await service.resync([
        _b('bk-1', BookingStatus.confirmed),
        _b('local-2', BookingStatus.pending, start: '13:30'),
      ]);
      expect(
        scheduler.scheduled.map((s) => s.at),
        [DateTime(2026, 12, 2, 9, 15), DateTime(2026, 12, 2, 13, 15)],
      );
    },
  );

  test(
    "pas de rappel pour une réservation en conflit, en cours d'annulation ou passée",
    () async {
      await service.resync([
        _b('bk-1', BookingStatus.conflict),
        _b('bk-2', BookingStatus.cancelling),
        _b('bk-3', BookingStatus.confirmed, date: '2026-11-30'),
      ]);
      expect(scheduler.scheduled, isEmpty);
    },
  );

  test('chaque resynchronisation repart de zéro', () async {
    await service.resync([_b('bk-1', BookingStatus.confirmed)]);
    await service.resync([]);
    expect(scheduler.cancelAllCalls, 2);
    expect(scheduler.scheduled, isEmpty);
  });

  test("l'identifiant de notification est stable et positif", () {
    expect(notificationId('bk-123'), notificationId('bk-123'));
    expect(notificationId('bk-123'), isNot(notificationId('bk-124')));
    expect(notificationId('bk-123'), greaterThanOrEqualTo(0));
  });
}
