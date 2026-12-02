import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/failures.dart';
import '../../../core/validators.dart';
import '../data/incidents_repository.dart';
import '../domain/incident.dart';
import '../platform/device_services.dart';

class IncidentFormPage extends ConsumerStatefulWidget {
  const IncidentFormPage({super.key});

  @override
  ConsumerState<IncidentFormPage> createState() => _IncidentFormPageState();
}

class _IncidentFormPageState extends ConsumerState<IncidentFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _description = TextEditingController();
  String? _category;
  File? _photo;
  String? _photoError;
  LocationResult? _location;
  bool _locating = true; // la lecture démarre dès l'ouverture
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    // La permission est demandée à l'ouverture du formulaire, pas au démarrage de l'application.
    _readLocation(initial: true);
  }

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _readLocation({bool initial = false}) async {
    if (!initial) setState(() => _locating = true);
    final result = await ref.read(locationServiceProvider).read();
    if (mounted) {
      setState(() {
        _location = result;
        _locating = false;
      });
    }
  }

  Future<void> _pickPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Prendre une photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choisir dans la galerie'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    try {
      final file = await ref.read(photoServiceProvider).pick(source);
      if (file != null && mounted) {
        setState(() {
          _photo = file;
          _photoError = null;
        });
      }
    } on ValidationFailure catch (e) {
      if (mounted) {
        setState(() => _photoError = e.fields['photo'] ?? e.message);
      }
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _sending = true);
    final loc = _location;
    await ref.read(incidentsRepositoryProvider).create(
          category: _category!,
          description: _description.text.trim(),
          latitude: loc is LocationOk ? loc.latitude : null,
          longitude: loc is LocationOk ? loc.longitude : null,
          photo: _photo,
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Signalement enregistré. Il sera envoyé dès que possible.',
        ),
      ),
    );
    context.go('/signalements');
  }

  @override
  Widget build(BuildContext context) {
    final canSend = _category != null && !_locating && !_sending;
    return Scaffold(
      appBar: AppBar(title: const Text('Nouveau signalement')),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            DropdownButtonFormField<String>(
              key: const Key('incident-category'),
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Catégorie'),
              items: [
                for (final e in incidentCategories.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) => setState(() => _category = v),
              validator: (v) =>
                  v == null ? 'Choisissez une catégorie.' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('incident-description'),
              controller: _description,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Description',
                hintText: 'Où, quoi, depuis quand ?',
                border: OutlineInputBorder(),
              ),
              validator: (v) => Validators.minLength(v, 10),
            ),
            const SizedBox(height: 16),
            _PhotoField(
              photo: _photo,
              error: _photoError,
              onPick: _pickPhoto,
              onRemove: () => setState(() => _photo = null),
            ),
            const SizedBox(height: 16),
            _LocationField(
              locating: _locating,
              result: _location,
              onRetry: _readLocation,
              service: ref.read(locationServiceProvider),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              key: const Key('incident-submit'),
              onPressed: canSend ? _submit : null,
              icon: const Icon(Icons.send),
              label: const Text('Envoyer'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoField extends StatelessWidget {
  const _PhotoField({
    required this.photo,
    required this.error,
    required this.onPick,
    required this.onRemove,
  });
  final File? photo;
  final String? error;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (photo != null)
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(
                  photo!,
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  cacheWidth: 800,
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: IconButton.filledTonal(
                  onPressed: onRemove,
                  icon: const Icon(Icons.close),
                ),
              ),
            ],
          )
        else
          OutlinedButton.icon(
            onPressed: onPick,
            icon: const Icon(Icons.add_a_photo),
            label: const Text('Ajouter une photo (facultatif)'),
          ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    );
  }
}

class _LocationField extends StatelessWidget {
  const _LocationField({
    required this.locating,
    required this.result,
    required this.onRetry,
    required this.service,
  });
  final bool locating;
  final LocationResult? result;
  final VoidCallback onRetry;
  final LocationService service;

  @override
  Widget build(BuildContext context) {
    if (locating || result == null) {
      return const ListTile(
        leading: SizedBox.square(
          dimension: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        title: Text('Lecture de la position…'),
      );
    }
    return switch (result!) {
      LocationOk(:final latitude, :final longitude, :final accuracy) =>
        ListTile(
          leading: const Icon(Icons.place),
          title: Text(
            'Position : ${latitude.toStringAsFixed(5)} ; ${longitude.toStringAsFixed(5)}',
          ),
          subtitle: Text('Précision : ± ${accuracy.round()} m'),
        ),
      LocationServiceOff() => ListTile(
          leading: const Icon(Icons.location_disabled),
          title: const Text('Localisation désactivée'),
          trailing: TextButton(
            onPressed: service.openLocationSettings,
            child: const Text('Activer'),
          ),
        ),
      LocationDenied() => ListTile(
          leading: const Icon(Icons.location_off),
          title: const Text('Position non jointe'),
          trailing: TextButton(
            onPressed: onRetry,
            child: const Text('Réessayer'),
          ),
        ),
      LocationDeniedForever() => ListTile(
          leading: const Icon(Icons.location_off),
          title: const Text('Localisation refusée'),
          subtitle: const Text(
            "Autorisez-la dans les paramètres pour joindre la position. L'envoi reste possible sans.",
          ),
          trailing: TextButton(
            onPressed: service.openAppSettings,
            child: const Text('Ouvrir les paramètres'),
          ),
        ),
      LocationUnavailable() => ListTile(
          leading: const Icon(Icons.location_searching),
          title: const Text('Position introuvable'),
          subtitle: const Text("L'envoi reste possible sans position."),
          trailing: TextButton(
            onPressed: onRetry,
            child: const Text('Réessayer'),
          ),
        ),
    };
  }
}
