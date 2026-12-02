import '../domain/announcement.dart';

/// Données de démonstration, au format exact de l'API, en attendant la séance 2.
final List<Announcement> demoAnnouncements = <Map<String, dynamic>>[
  {
    'id': 'ann-001',
    'title': 'Calendrier des examens du premier semestre',
    'body':
        'Les examens se dérouleront du 12 au 23 janvier. Consultez les salles affichées.',
    'category': 'examens',
    'authorName': 'Service de la scolarité',
    'publishedAt': '2026-11-18T08:00:00Z',
  },
  {
    'id': 'ann-002',
    'title': 'Nouveaux horaires de la bibliothèque',
    'body':
        'La bibliothèque centrale ouvre désormais de 7 h 30 à 20 h du lundi au samedi.',
    'category': 'bibliotheque',
    'authorName': 'Bibliothèque universitaire',
    'publishedAt': '2026-11-17T10:30:00Z',
  },
  {
    'id': 'ann-003',
    'title': 'Tournoi inter-UFR de football',
    'body':
        'Inscriptions des équipes jusqu’au 30 novembre auprès du service des sports.',
    'category': 'sport',
    'authorName': 'Service des sports',
    'publishedAt': '2026-11-15T16:00:00Z',
  },
].map(Announcement.fromJson).toList();
