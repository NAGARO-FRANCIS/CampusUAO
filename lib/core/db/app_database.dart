import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'app_database.g.dart';

// Les noms de classes de lignes (DataClassName) évitent les collisions
// avec les classes du domaine (Room, Booking, etc.).

@DataClassName('AnnouncementRow')
class CachedAnnouncements extends Table {
  TextColumn get id => text()();

  TextColumn get title => text()();

  TextColumn get body => text()();

  TextColumn get category => text()();

  TextColumn get authorName => text()();

  DateTimeColumn get publishedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('RoomRow')
class Rooms extends Table {
  TextColumn get id => text()();

  TextColumn get name => text()();

  TextColumn get buildingId => text()();

  IntColumn get capacity => integer()();

  // Liste des équipements encodée en JSON.
  TextColumn get equipment => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('SlotCacheRow')
class CachedSlots extends Table {
  TextColumn get roomId => text()();

  TextColumn get date => text()();

  // Dernière réponse JSON de /rooms/{id}/slots.
  TextColumn get payload => text()();

  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {roomId, date};
}

@DataClassName('BookingRow')
class Bookings extends Table {
  // ID serveur ou ID local temporaire : local-<uuid>.
  TextColumn get id => text()();

  TextColumn get roomId => text()();

  TextColumn get roomName => text()();

  TextColumn get date => text()();

  TextColumn get slotStart => text()();

  TextColumn get slotEnd => text()();

  // confirmed | pending | cancelling | conflict.
  TextColumn get status => text()();

  // Explication éventuelle d'un conflit.
  TextColumn get message => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('IncidentRow')
class Incidents extends Table {
TextColumn get id => text()();
TextColumn get category => text()();
TextColumn get description => text()();
RealColumn get latitude => real().nullable()();
RealColumn get longitude => real().nullable()();
TextColumn get localPhotoPath => text().nullable()();
TextColumn get photoUrl => text().nullable()();
TextColumn get status => text()(); // ouvert | en_cours | resolu
TextColumn get syncStatus => text()(); // pending | synced | rejected
TextColumn get message => text().nullable()();
DateTimeColumn get createdAt => dateTime()();
@override
Set<Column> get primaryKey => {id};
}
@DriftDatabase(tables: [CachedAnnouncements, Rooms, CachedSlots, Bookings,
PendingOperations, Incidents])
class AppDatabase extends _$AppDatabase {
 // Sans argument : la base du téléphone. Dans les tests :
 // possibilité d'injecter un autre executor.
 AppDatabase([QueryExecutor? executor])
     : super(
         executor ??
             driftDatabase(
               name: 'campus_uao',
               web: DriftWebOptions(
                 sqlite3Wasm: Uri.parse('sqlite3.wasm'),
                 driftWorker: Uri.parse('drift_worker.js'),
               ),
             ),
       );

 @override
 int get schemaVersion => 2;

 @override
 MigrationStrategy get migration => MigrationStrategy(
       onCreate: (m) => m.createAll(),
       onUpgrade: (m, from, to) async {
         if (from < 2) await m.createTable(incidents);
       },
     );

 // À la déconnexion, les données utilisateur sont effacées, mais le cache
 // public reste disponible.
 Future<void> clearUserData() => transaction(() async {
       await delete(bookings).go();
       await delete(incidents).go();
       await delete(pendingOperations).go();
     });
}


@DataClassName('PendingOperation')
class PendingOperations extends Table {
  // Ordre d'envoi.
  IntColumn get id => integer().autoIncrement()();

  // createBooking | cancelBooking.
  // createIncident sera ajouté à la séance 4.
  TextColumn get type => text()();

  // Corps de la requête encodé en JSON.
  TextColumn get payload => text()();

  TextColumn get idempotencyKey => text()();

  // ID local de l'objet concerné.
  TextColumn get localRef => text().nullable()();

  IntColumn get attempts => integer().withDefault(const Constant(0))();

  DateTimeColumn get createdAt => dateTime()();
}

// Provider global de la base de données.
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();

  ref.onDispose(() {
    db.close();
  });

  return db;
});