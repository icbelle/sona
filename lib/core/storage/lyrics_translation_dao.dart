/// SQLite cache DAO for `lyrics_translations` (schema v5).
///
/// Ownership: `lib/core/storage/`. Pure Dart; never imports Flutter UI libraries.
library;

import 'dart:convert';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ytmusic_client/core/lyrics/lyrics_translation_models.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';

final class LyricsTranslationDao {
  LyricsTranslationDao(this._db, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _now;

  Future<LyricsTranslation?> find({
    required String trackId,
    required String targetLocale,
    required String sourceHash,
  }) async {
    final rows = await _db.db.query(
      'lyrics_translations',
      where: 'track_id = ? AND target_locale = ? AND source_hash = ?',
      whereArgs: [trackId, targetLocale, sourceHash],
      limit: 1,
    );
    if (rows.isEmpty) return null;

    final row = rows.first;
    final rawJson = row['translated_lines_json'] as String?;
    if (rawJson == null || rawJson.isEmpty) return null;

    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! List) return null;
      final lines = decoded
          .map<String?>((entry) => entry is String ? entry : null)
          .toList(growable: false);
      return LyricsTranslation(
        trackId: trackId,
        targetLocale: targetLocale,
        sourceHash: sourceHash,
        detectedSourceLang: row['detected_source_lang'] as String?,
        lines: lines,
        translatedAtMs: (row['translated_at_ms'] as num?)?.toInt() ?? 0,
        fromCache: true,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> upsert(LyricsTranslation translation) async {
    final nowMs = translation.translatedAtMs > 0
        ? translation.translatedAtMs
        : _now().toUtc().millisecondsSinceEpoch;
    await _db.db.insert('lyrics_translations', {
      'track_id': translation.trackId,
      'target_locale': translation.targetLocale,
      'source_hash': translation.sourceHash,
      'detected_source_lang': translation.detectedSourceLang,
      'translated_lines_json': jsonEncode(translation.lines),
      'translated_at_ms': nowMs,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteByTrackId(String trackId) async {
    await _db.db.delete(
      'lyrics_translations',
      where: 'track_id = ?',
      whereArgs: [trackId],
    );
  }
}
