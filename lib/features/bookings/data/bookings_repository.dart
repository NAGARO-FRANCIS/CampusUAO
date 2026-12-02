import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../../../core/failures.dart';
import '../../../core/network/dio_failures.dart';
import '../../../core/network/providers.dart';
import '../../../core/sync/sync_service.dart';
import '../domain/booking.dart';

class BookingsRepository {
  BookingsRepository(this._db, this._dio, this._sync);
  final AppDatabase _db;
  final Dio _dio;
  final SyncService _sync;

  static const _uuid = Uuid();

  // ---------------------------------------------------------------- salles
  Stream<List<Room>> watchRooms() => (_db.select(_db.rooms)
        ..orderBy([(r) => OrderingTerm.asc(r.name)]))
      .watch()
      .map(
        (rows) => rows
            .map(
              (r) => Room(
                id: r.id,
                name: r.name,
                buildingId: r.buildingId,
                capacity: r.capacity,
                equipment: (jsonDecode(r.equipment) as List).cast<String>(),
              ),
            )
            .toList(),
      );

  Future<void> refreshRooms() => guardDio(() async {
        final r = await _dio.get<List<dynamic>>('/rooms');
        final rooms =
            r.data!.map((j) => Room.fromJson(j as Map<String, dynamic>));
        await _db.batch(
          (b) => b.insertAllOnConflictUpdate(
            _db.rooms,
            rooms.map(
              (room) => RoomsCompanion.insert(
                id: room.id,
                name: room.name,
                buildingId: room.buildingId,
                capacity: room.capacity,
                equipment: jsonEncode(room.equipment),
              ),
            ),
          ),
        );
      });

  // ---------------------------------------------------------------- créneaux
  /// En ligne : l'état du serveur (mis en cache). Hors ligne : le dernier état connu,
  /// ou « disponibilité inconnue » si cette date n'a jamais été consultée.
  Future<DaySlots> slots(String roomId, String date) async {
    final pending = await (_db.select(_db.bookings)
          ..where((b) =>
              b.roomId.equals(roomId) &
              b.date.equals(date) &
              b.status.equals('pending')))
        .get();
    final pendingStarts = pending.map((b) => b.slotStart).toSet();

    try {
      final r = await _dio.get<Map<String, dynamic>>(
        '/rooms/$roomId/slots',
        queryParameters: {'date': date},
      );
      await _db.into(_db.cachedSlots).insertOnConflictUpdate(
            CachedSlotsCompanion.insert(
              roomId: roomId,
              date: date,
              payload: jsonEncode(r.data),
              fetchedAt: DateTime.now(),
            ),
          );
      return _parseSlots(r.data!, pendingStarts);
    } on DioException catch (e) {
      final failure = toFailure(e);
      if (failure is! NetworkFailure) throw failure;

      final cached = await (_db.select(_db.cachedSlots)
            ..where((c) => c.roomId.equals(roomId) & c.date.equals(date)))
          .getSingleOrNull();

      if (cached != null) {
        return _parseSlots(
          jsonDecode(cached.payload) as Map<String, dynamic>,
          pendingStarts,
          cachedAt: cached.fetchedAt,
        );
      }

      return DaySlots(
        roomId: roomId,
        date: date,
        closed: false,
        cachedAt: DateTime.fromMillisecondsSinceEpoch(0),
        slots: [
          for (final s in dailySlots)
            Slot(
              start: s.start,
              end: s.end,
              state: pendingStarts.contains(s.start)
                  ? SlotState.pending
                  : SlotState.unknown,
            ),
        ],
      );
    }
  }

  DaySlots _parseSlots(
    Map<String, dynamic> json,
    Set<String> pendingStarts, {
    DateTime? cachedAt,
  }) {
    final slots = (json['slots'] as List).cast<Map<String, dynamic>>().map((s) {
      final start = s['start'] as String;
      final state = pendingStarts.contains(start)
          ? SlotState.pending
          : s['mine'] == true
              ? SlotState.mine
              : s['available'] == true
                  ? SlotState.free
                  : SlotState.taken;
      return Slot(start: start, end: s['end'] as String, state: state);
    }).toList();

    return DaySlots(
      roomId: json['roomId'] as String,
      date: json['date'] as String,
      closed: json['closed'] == true,
      slots: slots,
      cachedAt: cachedAt,
    );
  }

  // ---------------------------------------------------------------- réservations
  Stream<List<Booking>> watchMyBookings() => (_db.select(_db.bookings)
        ..orderBy([
          (b) => OrderingTerm.asc(b.date),
          (b) => OrderingTerm.asc(b.slotStart),
        ]))
      .watch()
      .map((rows) => rows.map(_fromRow).toList());

  /// Le serveur fait foi pour les réservations confirmées ; les états locaux restent.
  Future<void> refreshMyBookings() => guardDio(() async {
        final r = await _dio.get<List<dynamic>>('/bookings/me');
        final server = r.data!.cast<Map<String, dynamic>>();
        await _db.transaction(() async {
          final local = await _db.select(_db.bookings).get();
          final cancelling = local
              .where((b) => b.status == 'cancelling')
              .map((b) => b.id)
              .toSet();
          await (_db.delete(_db.bookings)
                ..where((b) => b.status.equals('confirmed')))
              .go();
          for (final j in server) {
            if (cancelling.contains(j['id'])) continue;
            await _db.into(_db.bookings).insertOnConflictUpdate(
                  BookingsCompanion.insert(
                    id: j['id'] as String,
                    roomId: j['roomId'] as String,
                    roomName: (j['roomName'] as String?) ?? '',
                    date: j['date'] as String,
                    slotStart: j['slotStart'] as String,
                    slotEnd: j['slotEnd'] as String,
                    status: 'confirmed',
                  ),
                );
          }
        });
      });

  Future<void> book({
    required Room room,
    required String date,
    required Slot slot,
  }) async {
    final localId = 'local-${_uuid.v4()}';
    await _db.transaction(() async {
      await _db.into(_db.bookings).insert(
            BookingsCompanion.insert(
              id: localId,
              roomId: room.id,
              roomName: room.name,
              date: date,
              slotStart: slot.start,
              slotEnd: slot.end,
              status: 'pending',
            ),
          );
      await _db.into(_db.pendingOperations).insert(
            PendingOperationsCompanion.insert(
              type: 'createBooking',
              payload: jsonEncode({
                'roomId': room.id,
                'date': date,
                'slotStart': slot.start,
              }),
              idempotencyKey: _uuid.v4(),
              localRef: Value(localId),
              createdAt: DateTime.now(),
            ),
          );
    });
    unawaited(_sync.sync());
  }

  Future<void> cancel(Booking booking) async {
    if (booking.isLocal) {
      // Jamais envoyée : on la retire avec son opération, sans réseau.
      await _db.transaction(() async {
        await (_db.delete(_db.pendingOperations)
              ..where((o) => o.localRef.equals(booking.id)))
            .go();
        await (_db.delete(_db.bookings)
              ..where((b) => b.id.equals(booking.id)))
            .go();
      });
      return;
    }
    await _db.transaction(() async {
      await (_db.update(_db.bookings)..where((b) => b.id.equals(booking.id)))
          .write(const BookingsCompanion(status: Value('cancelling')));
      await _db.into(_db.pendingOperations).insert(
            PendingOperationsCompanion.insert(
              type: 'cancelBooking',
              payload: jsonEncode({'id': booking.id}),
              idempotencyKey: _uuid.v4(),
              localRef: Value(booking.id),
              createdAt: DateTime.now(),
            ),
          );
    });
    unawaited(_sync.sync());
  }

  /// Retire une réservation en conflit après que l'utilisateur en a pris connaissance.
  Future<void> dismiss(Booking booking) =>
      (_db.delete(_db.bookings)..where((b) => b.id.equals(booking.id))).go();

  Booking _fromRow(BookingRow r) => Booking(
        id: r.id,
        roomId: r.roomId,
        roomName: r.roomName,
        date: r.date,
        slotStart: r.slotStart,
        slotEnd: r.slotEnd,
        status: BookingStatus.values.byName(r.status),
        message: r.message,
      );
}

final bookingsRepositoryProvider = Provider<BookingsRepository>(
  (ref) => BookingsRepository(
    ref.watch(databaseProvider),
    ref.watch(dioProvider),
    ref.watch(syncServiceProvider),
  ),
);

final roomsProvider = StreamProvider<List<Room>>(
  (ref) => ref.watch(bookingsRepositoryProvider).watchRooms(),
);

final myBookingsProvider = StreamProvider<List<Booking>>(
  (ref) => ref.watch(bookingsRepositoryProvider).watchMyBookings(),
);

/// Rafraîchissements lancés à l'ouverture des écrans (remplaçables dans les tests).
final refreshRoomsProvider = FutureProvider.autoDispose<void>(
  (ref) => ref.watch(bookingsRepositoryProvider).refreshRooms(),
);

final refreshMyBookingsProvider = FutureProvider.autoDispose<void>(
  (ref) => ref.watch(bookingsRepositoryProvider).refreshMyBookings(),
);

typedef SlotsKey = ({String roomId, String date});

final slotsProvider = FutureProvider.autoDispose.family<DaySlots, SlotsKey>(
  (ref, key) =>
      ref.watch(bookingsRepositoryProvider).slots(key.roomId, key.date),
);
