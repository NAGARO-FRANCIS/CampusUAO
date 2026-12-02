const incidentCategories = <String, String>{
  'electricite': 'Électricité',
  'climatisation': 'Climatisation',
  'videoprojecteur': 'Vidéoprojecteur',
  'reseau': 'Réseau / Wi-Fi',
  'mobilier': 'Mobilier',
  'sanitaires': 'Sanitaires',
  'securite': 'Sécurité',
  'autre': 'Autre',
};

const incidentStatuses = <String, String>{
  'ouvert': 'Ouvert',
  'en_cours': 'En cours',
  'resolu': 'Résolu',
};

enum IncidentSync { pending, synced, rejected }

class Incident {
  const Incident({
    required this.id,
    required this.category,
    required this.description,
    required this.status,
    required this.sync,
    required this.createdAt,
    this.latitude,
    this.longitude,
    this.localPhotoPath,
    this.photoUrl,
    this.message,
  });

  final String id;
  final String category;
  final String description;
  final double? latitude;
  final double? longitude;
  final String? localPhotoPath;
  final String? photoUrl;
  final String status;
  final IncidentSync sync;
  final String? message;
  final DateTime createdAt;

  String get categoryLabel => incidentCategories[category] ?? category;

  /// Libellé affiché : l'état d'envoi tant que le serveur ne l'a pas, puis son statut.
  String get statusLabel => switch (sync) {
        IncidentSync.pending => "En attente d'envoi",
        IncidentSync.rejected => 'Refusé',
        IncidentSync.synced => incidentStatuses[status] ?? status,
      };
}

/// Résultat de la lecture de la position : chaque cas a son affichage.
sealed class LocationResult {
  const LocationResult();
}

final class LocationOk extends LocationResult {
  const LocationOk(this.latitude, this.longitude, this.accuracy);
  final double latitude;
  final double longitude;
  final double accuracy; // en mètres
}

final class LocationServiceOff extends LocationResult {
  const LocationServiceOff();
}

final class LocationDenied extends LocationResult {
  const LocationDenied();
}

final class LocationDeniedForever extends LocationResult {
  const LocationDeniedForever();
}

final class LocationUnavailable extends LocationResult {
  const LocationUnavailable();
}
