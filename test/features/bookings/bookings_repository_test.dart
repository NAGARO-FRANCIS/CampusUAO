import 'package:campus_uao/core/db/app_database.dart';
import 'package:campus_uao/core/sync/sync_service.dart';
import 'package:campus_uao/features/bookings/data/bookings_repository.dart';
import 'package:campus_uao/features/bookings/domain/booking.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../helpers/fake_adapter.dart';

void main() {
  late AppDatabase db;
  late ScriptedAdapter adapter;
  late BookingsRepository repo;
  late SyncService sync;

  const room = Room(
    id: 'salle-a101',
    name: 'Salle A101',
    buildingId: 'batufr-info',
    capacity: 40,
  );
  const slot = Slot(start: '09:30', end: '11:30', state: SlotState.free);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    adapter = ScriptedAdapter(offline); // hors ligne par défaut
    final dio = fakeDio(adapter);
    sync = SyncService(db, dio);
    repo = BookingsRepository(db, dio, sync);
  });

  tearDown(() => db.close());

  test(
    'réserver hors ligne : réservation locale en attente + opération en file',
    () async {
      await repo.book(room: room, date: '2026-12-02', slot: slot);
      await sync.sync();
      final bookings = await repo.watchMyBookings().first;
      expect(bookings.single.status, BookingStatus.pending);
      expect(bookings.single.isLocal, isTrue);
      final ops = await db.select(db.pendingOperations).get();
      expect(ops.single.type, 'createBooking');
      expect(ops.single.localRef, bookings.single.id);
    },
  );

  test('annuler une réservation jamais envoyée : aucune requête', () async {
    await repo.book(room: room, date: '2026-12-02', slot: slot);
    await sync.sync(); // attend la tentative d'envoi lancée par book(), qui échoue hors ligne
    final before = adapter.requests.length;
    final booking = (await repo.watchMyBookings().first).single;
    await repo.cancel(booking);
    expect(await repo.watchMyBookings().first, isEmpty);
    expect(await db.select(db.pendingOperations).get(), isEmpty);
    expect(adapter.requests.length, before);
  });

  test(
    'créneaux hors ligne sans cache : disponibilité inconnue, sauf ma réservation en attente',
    () async {
      await repo.book(room: room, date: '2026-12-02', slot: slot);
      await sync.sync();
      final day = await repo.slots('salle-a101', '2026-12-02');
      expect(day.neverFetched, isTrue);
      expect(day.slots, hasLength(5));
      expect(
        day.slots.firstWhere((s) => s.start == '09:30').state,
        SlotState.pending,
      );
      expect(
        day.slots.firstWhere((s) => s.start == '07:30').state,
        SlotState.unknown,
      );
    },
  );

  test('créneaux hors ligne avec cache : dernier état connu', () async {
    adapter.handler = (o) => jsonResponse({
          'roomId': 'salle-a101',
          'date': '2026-12-02',
          'closed': false,
          'slots': [
            {'start': '07:30', 'end': '09:30', 'available': false, 'mine': false},
            {'start': '09:30', 'end': '11:30', 'available': true, 'mine': false},
          ],
        });
    await repo.slots('salle-a101', '2026-12-02'); // en ligne : mis en cache
    adapter.handler = offline;
    final day = await repo.slots('salle-a101', '2026-12-02');
    expect(day.fromCache, isTrue);
    expect(day.neverFetched, isFalse);
    expect(day.slots.first.state, SlotState.taken);
    expect(day.slots.last.state, SlotState.free);
  });

  test('rafraîchir mes réservations garde les réservations locales', () async {
    await repo.book(room: room, date: '2026-12-02', slot: slot);
    await sync.sync(); // la tentative d'envoi hors ligne doit être finie avant de changer le faux réseau
    adapter.handler = (o) => jsonResponse([
          {
            'id': 'bk-1',
            'roomId': 'labo-info1',
            'roomName': 'Laboratoire informatique 1',
            'date': '2026-12-03',
            'slotStart': '07:30',
            'slotEnd': '09:30',
          },
        ]);
    await repo.refreshMyBookings();
    final bookings = await repo.watchMyBookings().first;
    expect(
      bookings.map((b) => b.status),
      containsAll([BookingStatus.pending, BookingStatus.confirmed]),
    );
  });
}
