import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import '../../../core/format.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/announcement.dart';
import 'announcements_controller.dart';

class AnnouncementDetailPage extends ConsumerWidget {
  const AnnouncementDetailPage({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(announcementDetailProvider(id));
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Annonce')),
      body: AsyncValueView<Announcement>(
        value: value,
        onRetry: () => ref.invalidate(announcementDetailProvider(id)),
        data: (a) => ListView(
          padding: const EdgeInsets.all(24),
          children: [
            StatusChip(
              label: announcementCategories[a.category] ?? a.category,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 12),
            Text(a.title, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              '${a.authorName} · ${frenchDateTime(a.publishedAt)}',
              style: theme.textTheme.bodySmall,
            ),
            const Divider(height: 32),
            Text(a.body, style: theme.textTheme.bodyLarge),
          ],
        ),
      ),
    );
  }
}
