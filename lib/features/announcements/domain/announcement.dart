import 'package:freezed_annotation/freezed_annotation.dart';

part 'announcement.freezed.dart';
part 'announcement.g.dart';

/// Une annonce (GET /announcements). json_serializable convertit seul
/// la chaîne ISO 8601 "publishedAt" en DateTime.
const announcementCategories = <String, String>{
  'examens': 'Examens',
  'cours': 'Cours',
  'vie-etudiante': 'Vie étudiante',
  'administration': 'Administration',
  'bibliotheque': 'Bibliothèque',
  'sport': 'Sport',
};

@freezed
abstract class Announcement with _$Announcement {
  const factory Announcement({
    required String id,
    required String title,
    required String body,
    required String category,
    required String authorName,
    required DateTime publishedAt,
  }) = _Announcement;

  factory Announcement.fromJson(Map<String, dynamic> json) =>
      _$AnnouncementFromJson(json);
}
