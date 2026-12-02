import 'package:campus_uao/core/db/app_database.dart';
import 'package:campus_uao/features/bookings/data/bookings_repository.dart';
import 'package:campus_uao/features/bookings/domain/booking.dart';
import 'package:campus_uao/features/bookings/presentation/my_bookings_page.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

const _pending = Booking(
  id: 'local-1',
  roomId: 'salle-a101',
  roomName: 'Salle A101',
  date: '2026-12-02',
  slotStart: '09:30',
  slotEnd: '11:30',
  status: BookingStatus.pending,
);

const _conflict = Booking(
  id: 'local-2',
  roomId: 'labo-info1',
  roomName: 'Laboratoire informatique 1',
  date: '2026-12-03',
  slotStart: '07:30',
  slotEnd: '09:30',
  status: BookingStatus.conflict,
  message: 'La salle est déjà réservée le 2026-12-03 à 07:30.',
);

Future<void> pumpPage(
  WidgetTester tester,
  List<Booking> bookings,
  AppDatabase db,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        myBookingsProvider.overrideWith((ref) => Stream.value(bookings)),
        refreshMyBookingsProvider.overrideWith((ref) async {}),
      ],
      child: const MaterialApp(home: MyBookingsPage()),
    ),
  );
  await tester.pump();
}

void main() {
  late AppDatabase db;

  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
  });

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets('affiche les badges de statut', (tester) async {
    await pumpPage(tester, [_pending, _conflict], db);
    expect(find.text('En attente'), findsOneWidget);
    expect(find.text('En conflit'), findsOneWidget);
  });

  testWidgets(
    'une réservation en conflit affiche le message du serveur et une solution',
    (tester) async {
      await pumpPage(tester, [_conflict], db);
      expect(find.text(_conflict.message!), findsOneWidget);
      expect(find.text('Choisir un autre créneau'), findsOneWidget);
      expect(find.text('Annuler'), findsNothing);
    },
  );

  testWidgets('une réservation en attente peut être annulée', (tester) async {
    await pumpPage(tester, [_pending], db);
    expect(find.text('Annuler'), findsOneWidget);
  });

  testWidgets('aucune réservation : message dédié', (tester) async {
    await pumpPage(tester, [], db);
    expect(find.text('Aucune réservation à venir.'), findsOneWidget);
  });
}
