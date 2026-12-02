import 'dart:async';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/failures.dart';
import '../domain/incident.dart';

/// Accès au GPS, derrière une classe pour pouvoir le remplacer dans les tests.
class LocationService {
  Future<LocationResult> read() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return const LocationServiceOff();
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      return const LocationDenied();
    }
    if (permission == LocationPermission.deniedForever) {
      return const LocationDeniedForever();
    }
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      return LocationOk(p.latitude, p.longitude, p.accuracy);
    } on TimeoutException {
      final last = await Geolocator.getLastKnownPosition();
      return last != null
          ? LocationOk(last.latitude, last.longitude, last.accuracy)
          : const LocationUnavailable();
    }
  }

  Future<void> openAppSettings() => Geolocator.openAppSettings();
  Future<void> openLocationSettings() => Geolocator.openLocationSettings();
}

/// Prise de photo compressée, copiée dans le dossier de l'application.
class PhotoService {
  static const maxBytes = 500 * 1024;

  /// null si l'utilisateur annule ; ValidationFailure si la photo reste trop lourde.
  Future<File?> pick(ImageSource source) async {
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1280, // réduit la résolution
      imageQuality: 70, // recompresse en JPEG
    );
    if (picked == null) return null;

    // Le fichier temporaire peut être effacé par Android avant l'envoi différé.
    final dir = await getApplicationDocumentsDirectory();
    final file = await File(picked.path).copy(
      '${dir.path}/incident_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
    if (await file.length() > maxBytes) {
      await file.delete();
      throw const ValidationFailure(
        'Photo trop lourde.',
        {'photo': 'Reprenez la photo de plus loin ou avec moins de détails.'},
      );
    }
    return file;
  }
}

final locationServiceProvider = Provider<LocationService>(
  (ref) => LocationService(),
);
final photoServiceProvider = Provider<PhotoService>(
  (ref) => PhotoService(),
);
