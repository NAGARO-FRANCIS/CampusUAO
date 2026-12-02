import 'package:campus_uao/features/announcements/domain/announcement.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('publishedAt est converti en DateTime UTC', () {
    final a = Announcement.fromJson({
      'id': 'ann-001',
      'title': 'Calendrier des examens',
      'body': 'Du 12 au 23 janvier.',
      'category': 'examens',
      'authorName': 'Scolarité',
      'publishedAt': '2026-11-18T08:00:00Z',
    });
    expect(a.publishedAt, DateTime.utc(2026, 11, 18, 8));
  });
}
