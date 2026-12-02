import 'package:freezed_annotation/freezed_annotation.dart';
part 'booking.freezed.dart';
part 'booking.g.dart';
/// Les 5 créneaux fixes de la journée (identiques à ceux du serveur).
const dailySlots = <({String start, String end})>[
(start: '07:30', end: '09:30'),
(start: '09:30', end: '11:30'),
(start: '11:30', end: '13:30'),
(start: '13:30', end: '15:30'),
(start: '15:30', end: '17:30'),
];
@freezed
abstract class Room with _$Room {
const factory Room({
required String id,
required String name,
required String buildingId,
required int capacity,
@Default(<String>[]) List<String> equipment,
}) = _Room;
factory Room.fromJson(Map<String, dynamic> json) => _$RoomFromJson(json);
}
enum SlotState {
free('Libre'),
taken('Pris'),
mine('Réservé par moi'),
pending('En attente'),
unknown('Disponibilité inconnue');
const SlotState(this.label);
final String label;
bool get bookable => this == free || this == unknown;
}
class Slot {
const Slot({required this.start, required this.end, required this.state});
final String start;
final String end;
final SlotState state;
}
/// Les créneaux d'une salle pour un jour.
class DaySlots {
const DaySlots({
required this.roomId,
required this.date,
required this.closed,
required this.slots,
this.cachedAt,
});
final String roomId;
final String date;
final bool closed;
final List<Slot> slots;
/// Non null quand l'état vient du cache (hors ligne) : date de la dernière mise à jour.
/// Vaut le 1er janvier 1970 quand cette date n'a jamais été consultée en ligne.
final DateTime? cachedAt;
bool get fromCache => cachedAt != null;
bool get neverFetched => cachedAt?.millisecondsSinceEpoch == 0;
}
enum BookingStatus {
confirmed('Confirmée'),
pending('En attente'),
cancelling('Annulation en cours'),
conflict('En conflit');
const BookingStatus(this.label);
final String label;
}
class Booking {
const Booking({
required this.id,
required this.roomId,
required this.roomName,
required this.date,
required this.slotStart,
required this.slotEnd,
required this.status,
this.message,
});
final String id;
final String roomId;
final String roomName;
final String date;
final String slotStart;
final String slotEnd;
final BookingStatus status;
final String? message;
/// Jamais envoyée au serveur.
bool get isLocal => id.startsWith('local-');
DateTime get startsAt => DateTime.parse('${date}T$slotStart:00');
}