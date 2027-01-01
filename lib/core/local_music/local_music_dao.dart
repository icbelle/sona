/// SQLite DAO for `local_music_tracks`.
///
/// Ownership: `lib/core/local_music/`. Pure Dart; zero Flutter imports.
library;

import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ytmusic_client/core/local_music/local_music_models.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';

final class LocalMusicDao {
  LocalMusicDao(this._db);

  final AppDatabase _db;

  Future<List<LocalMusicTrack>> listAll({bool includeHidden = false}) async {
    final rows = await _db.db.query(
      'local_music_tracks',
      where: includeHidden ? null : 'hidden = 0',
      orderBy: 'added_at_ms DESC, title COLLATE NOCASE ASC',
    );
    return rows.map(_rowToTrack).toList(growable: false);
  }

  Future<LocalMusicTrack?> findByVideoId(String videoId) async {
    final rows = await _db.db.query(
      'local_music_tracks',
      where: 'video_id = ?',
      whereArgs: [videoId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _rowToTrack(rows.first);
  }

  Future<void> upsertTracks(List<LocalMusicTrack> tracks) async {
    if (tracks.isEmpty) return;
    await _db.transaction((txn) async {
      for (final track in tracks) {
        await txn.insert('local_music_tracks', {
          'video_id': track.videoId,
          'file_path': track.filePath,
          'folder_path': track.folderPath,
          'title': track.title,
          'artist': track.artist,
          'album': track.album,
          'album_artist': track.albumArtist,
          'year': track.year,
          'disc_number': track.discNumber,
          'track_number': track.trackNumber,
          'is_compilation': track.isCompilation ? 1 : 0,
          'musicbrainz_album_id': track.musicBrainzAlbumId,
          'duration_ms': track.durationMs,
          'file_size_bytes': track.fileSizeBytes,
          'modified_ms': track.modifiedMs,
          'cover_path': track.coverPath,
          'added_at_ms': track.addedAtMs,
          'hidden': track.hidden ? 1 : 0,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  /// Removes a local track from Sona's Library ONLY by marking it hidden in
  /// SQLite — NEVER deletes the physical audio file on disk.
  Future<void> hideTrack(String videoId) async {
    await _db.db.update(
      'local_music_tracks',
      {'hidden': 1},
      where: 'video_id = ?',
      whereArgs: [videoId],
    );
  }

  /// Restores previously hidden local tracks when the user explicitly re-adds
  /// or re-drops those exact files into Sona's Local Music section.
  Future<void> unhideByLowerFilePaths(Iterable<String> lowerPaths) async {
    final targets = lowerPaths
        .where((p) => p.isNotEmpty)
        .toList(growable: false);
    if (targets.isEmpty) return;
    await _db.transaction((txn) async {
      for (final lower in targets) {
        await txn.update(
          'local_music_tracks',
          {'hidden': 0},
          where: 'LOWER(file_path) = ?',
          whereArgs: [lower],
        );
      }
    });
  }

  Future<void> unhideByFolder(String folderPath) async {
    await _db.db.update(
      'local_music_tracks',
      {'hidden': 0},
      where: 'LOWER(folder_path) = ?',
      whereArgs: [folderPath.trim().toLowerCase()],
    );
  }

  /// Deletes database index entries for files that no longer exist or whose
  /// parent folder was removed from Sona's watched folders list. Never touches
  /// physical files on disk.
  Future<void> deleteByLowerFilePaths(Iterable<String> lowerPaths) async {
    final targets = lowerPaths
        .where((p) => p.isNotEmpty)
        .toList(growable: false);
    if (targets.isEmpty) return;
    await _db.transaction((txn) async {
      for (final lower in targets) {
        await txn.delete(
          'local_music_tracks',
          where: 'LOWER(file_path) = ?',
          whereArgs: [lower],
        );
      }
    });
  }

  Future<void> deleteByFolder(String folderPath) async {
    await _db.db.delete(
      'local_music_tracks',
      where: 'LOWER(folder_path) = ?',
      whereArgs: [folderPath.trim().toLowerCase()],
    );
  }

  static LocalMusicTrack _rowToTrack(Map<String, Object?> row) {
    return LocalMusicTrack(
      videoId: row['video_id'] as String,
      filePath: row['file_path'] as String,
      folderPath: row['folder_path'] as String,
      title: row['title'] as String,
      artist: row['artist'] as String?,
      album: row['album'] as String?,
      albumArtist: row['album_artist'] as String?,
      year: (row['year'] as num?)?.toInt(),
      discNumber: (row['disc_number'] as num?)?.toInt(),
      trackNumber: (row['track_number'] as num?)?.toInt(),
      isCompilation: ((row['is_compilation'] as num?)?.toInt() ?? 0) != 0,
      musicBrainzAlbumId: row['musicbrainz_album_id'] as String?,
      durationMs: (row['duration_ms'] as num?)?.toInt() ?? 0,
      fileSizeBytes: (row['file_size_bytes'] as num?)?.toInt() ?? 0,
      modifiedMs: (row['modified_ms'] as num?)?.toInt() ?? 0,
      coverPath: row['cover_path'] as String?,
      addedAtMs: (row['added_at_ms'] as num?)?.toInt() ?? 0,
      hidden: ((row['hidden'] as num?)?.toInt() ?? 0) != 0,
    );
  }
}
