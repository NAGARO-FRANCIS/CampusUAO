import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/failures.dart';
import '../../../core/format.dart';
import '../../../core/network/dio_failures.dart';
import '../../../core/network/providers.dart';
import '../../../core/page_result.dart';
import '../domain/announcement.dart';

/// Annonces : réseau d'abord, base locale en secours.
///
/// Choix du corrigé : c'est le dépôt (et non le contrôleur) qui gère le cache.
/// Le contrôleur ignore d'où viennent les données ; il ne voit que `fromCache`.
class AnnouncementsRepository {
  AnnouncementsRepository(this._dio, this._db);
  final Dio _dio;
  final AppDatabase _db;

  static const pageSize = 20;

  Future<PageResult<Announcement>> fetchPage({
    String? cursor,
    String? category,
    String query = '',
  }) async {
    try {
      final r = await _dio.get<Map<String, dynamic>>(
        '/announcements',
        queryParameters: {
          'limit': pageSize,
          if (cursor != null) 'cursor': cursor,
          if (category != null) 'category': category,
          if (query.isNotEmpty) 'q': query,
        },
      );
      final items = (r.data!['items'] as List)
          .map((j) => Announcement.fromJson(j as Map<String, dynamic>))
          .toList();
      await _saveToCache(
        items,
        replace: cursor == null && category == null && query.isEmpty,
      );
      return PageResult(
        items: items,
        nextCursor: r.data!['nextCursor'] as String?,
      );
    } on DioException catch (e) {
      final failure = toFailure(e);
      // Hors ligne, seule la première page est servie depuis le cache.
      if (failure is NetworkFailure && cursor == null) {
        return PageResult(
          items: await _fromCache(category: category, query: query),
          nextCursor: null,
          fromCache: true,
        );
      }
      throw failure;
    }
  }

  Future<Announcement> byId(String id) async {
    try {
      final r = await _dio.get<Map<String, dynamic>>('/announcements/$id');
      return Announcement.fromJson(r.data!);
    } on DioException catch (e) {
      final failure = toFailure(e);
      if (failure is NetworkFailure) {
        final row = await (_db.select(_db.cachedAnnouncements)
              ..where((a) => a.id.equals(id)))
            .getSingleOrNull();
        if (row != null) return _fromRow(row);
      }
      throw failure;
    }
  }

  /// La première page sans filtre remplace le cache ; les autres pages le complètent.
  Future<void> _saveToCache(
    List<Announcement> items, {
    required bool replace,
  }) async {
    await _db.transaction(() async {
      if (replace) await _db.delete(_db.cachedAnnouncements).go();
      await _db.batch(
        (b) => b.insertAllOnConflictUpdate(
          _db.cachedAnnouncements,
          items.map(
            (a) => CachedAnnouncementsCompanion.insert(
              id: a.id,
              title: a.title,
              body: a.body,
              category: a.category,
              authorName: a.authorName,
              publishedAt: a.publishedAt,
            ),
          ),
        ),
      );
    });
  }

  Future<List<Announcement>> _fromCache({
    String? category,
    String query = '',
  }) async {
    final rows = await (_db.select(_db.cachedAnnouncements)
          ..orderBy([
            (a) => OrderingTerm.desc(a.publishedAt),
            (a) => OrderingTerm.desc(a.id),
          ]))
        .get();
    final q = normalize(query);
    return rows
        .where((r) => category == null || r.category == category)
        .where(
          (r) => q.isEmpty || normalize('${r.title} ${r.body}').contains(q),
        )
        .map(_fromRow)
        .toList();
  }

  Announcement _fromRow(AnnouncementRow r) => Announcement(
        id: r.id,
        title: r.title,
        body: r.body,
        category: r.category,
        authorName: r.authorName,
        publishedAt: r.publishedAt,
      );
}

final announcementsRepositoryProvider = Provider<AnnouncementsRepository>(
  (ref) => AnnouncementsRepository(
    ref.watch(dioProvider),
    ref.watch(databaseProvider),
  ),
);
