/// SQLite-backed [SettingsStore] using the sync-ready `settings` table (`SCHEMA.sql`).
///
/// Automatically imports legacy Phase 2 JSON settings on first launch when the
/// SQLite `settings` table is empty.
///
/// Ownership: `lib/core/storage/`. Never imports Flutter UI libraries.
library;

import 'dart:convert';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ytmusic_client/core/config/settings_store.dart';
import 'package:ytmusic_client/core/storage/app_database.dart';

final class SqliteSettingsStore implements SettingsStore {
  SqliteSettingsStore({
    required AppDatabase database,
    this._legacyFallbackStore,
    DateTime Function()? now,
  }) : _db = database,
       _now = now ?? DateTime.now;

  final AppDatabase _db;
  final SettingsStore? _legacyFallbackStore;
  final DateTime Function() _now;
  bool _migrationChecked = false;
  Future<Map<String, dynamic>>? _inFlightRead;
  Future<void>? _writeChain;

  @override
  Future<Map<String, dynamic>> readAll() {
    final active = _inFlightRead;
    if (active != null) {
      return active.then(Map<String, dynamic>.from);
    }
    late final Future<Map<String, dynamic>> pending;
    pending = _readAllUncoalesced().whenComplete(() {
      if (identical(_inFlightRead, pending)) {
        _inFlightRead = null;
      }
    });
    _inFlightRead = pending;
    return pending.then(Map<String, dynamic>.from);
  }

  Future<Map<String, dynamic>> _readAllUncoalesced() async {
    final rows = await _db.db.query(
      'settings',
      columns: ['key', 'value_json'],
      where: 'deleted = 0',
    );

    if (rows.isEmpty && !_migrationChecked) {
      _migrationChecked = true;
      final legacy = _legacyFallbackStore;
      if (legacy != null) {
        final legacyValues = await legacy.readAll();
        if (legacyValues.isNotEmpty) {
          await writeAll(legacyValues);
          return Map<String, dynamic>.from(legacyValues);
        }
      }
      return const {};
    }
    _migrationChecked = true;

    final result = <String, dynamic>{};
    for (final row in rows) {
      final key = row['key'];
      final rawJson = row['value_json'];
      if (key is! String || rawJson is! String) {
        continue;
      }
      try {
        result[key] = jsonDecode(rawJson);
      } catch (_) {
        // Skip corrupt setting row rather than failing startup.
      }
    }
    return result;
  }

  @override
  Future<void> writeAll(Map<String, dynamic> values) {
    if (values.isEmpty || !_db.isOpen) {
      return Future<void>.value();
    }
    _inFlightRead = null;
    final snapshot = Map<String, dynamic>.from(values);

    Future<void> runWrite() async {
      if (!_db.isOpen) return;
      final nowMs = _now().toUtc().millisecondsSinceEpoch;
      final deviceId = _db.deviceId;
      await _db.transaction((txn) async {
        final batch = txn.batch();
        for (final entry in snapshot.entries) {
          batch.insert('settings', {
            'key': entry.key,
            'value_json': jsonEncode(entry.value),
            'updated_at_ms': nowMs,
            'deleted': 0,
            'device_id': deviceId,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
        await batch.commit(noResult: true);
      });
      _migrationChecked = true;
    }

    final previous = _writeChain;
    late final Future<void> next;
    next =
        (previous == null
                ? runWrite()
                : previous.catchError((_) {}).then((_) => runWrite()))
            .whenComplete(() {
              if (identical(_writeChain, next)) {
                _writeChain = null;
              }
            });
    _writeChain = next;
    return next;
  }
}
