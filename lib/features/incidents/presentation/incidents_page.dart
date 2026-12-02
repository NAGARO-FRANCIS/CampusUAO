import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config.dart';
import '../../../core/format.dart';
import '../../../core/widgets/state_views.dart';
import '../data/incidents_repository.dart';
import '../domain/incident.dart';

class IncidentsPage extends ConsumerWidget {
  const IncidentsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final refreshing = ref.watch(refreshIncidentsProvider);
    final incidents = ref.watch(myIncidentsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mes signalements'),
        bottom: refreshing.isLoading
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(minHeight: 2),
              )
            : null,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/signalements/nouveau'),
        icon: const Icon(Icons.add_a_photo),
        label: const Text('Signaler'),
      ),
      body: AsyncValueView<List<Incident>>(
        value: incidents,
        isEmpty: (list) => list.isEmpty,
        emptyMessage:
            'Aucun signalement.\nUne panne ? Appuyez sur « Signaler ».',
        emptyIcon: Icons.report_problem_outlined,
        data: (list) => RefreshIndicator(
          onRefresh: () => ref.refresh(refreshIncidentsProvider.future),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 88),
            children: [for (final i in list) _IncidentTile(incident: i)],
          ),
        ),
      ),
    );
  }
}

class _IncidentTile extends ConsumerWidget {
  const _IncidentTile({required this.incident});
  final Incident incident;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i = incident;
    final scheme = Theme.of(context).colorScheme;
    final color = switch (i.sync) {
      IncidentSync.pending => Colors.orange.shade800,
      IncidentSync.rejected => scheme.error,
      IncidentSync.synced => switch (i.status) {
          'resolu' => Colors.green.shade700,
          'en_cours' => scheme.primary,
          _ => scheme.tertiary,
        },
    };

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 96, height: 96, child: _Thumbnail(incident: i)),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          i.categoryLabel,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      StatusChip(label: i.statusLabel, color: color),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    i.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    frenchDateTime(i.createdAt),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (i.sync == IncidentSync.rejected) ...[
                    if (i.message != null)
                      Text(i.message!, style: TextStyle(color: scheme.error)),
                    TextButton(
                      onPressed: () =>
                          ref.read(incidentsRepositoryProvider).dismiss(i),
                      child: const Text('Retirer'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.incident});
  final Incident incident;

  @override
  Widget build(BuildContext context) {
    final i = incident;
    if (i.localPhotoPath != null) {
      final file = File(i.localPhotoPath!);
      if (file.existsSync()) {
        return Image.file(file, fit: BoxFit.cover);
      }
    }
    if (i.photoUrl != null) {
      return Image.network('$apiUrl${i.photoUrl}', fit: BoxFit.cover);
    }
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      child: const Icon(
        Icons.image_not_supported_outlined,
        color: Colors.grey,
      ),
    );
  }
}
