import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../models/models.dart';

/// Local persistence for per-word state (unlocked / favorite / note).
///
/// Storage: SQLite table `word_state` (sqflite on Android/iOS,
/// sqflite_common_ffi on Windows/Linux). Sync settings (server URL,
/// device id, dirty flag) live in SharedPreferences.
class WordStateStore {
  WordStateStore._(this._db, this._prefs);

  final Database _db;
  final SharedPreferences _prefs;

  static const _table = 'word_state';
  static const _keySyncUrl = 'sync_base_url';
  static const _keyDeviceId = 'sync_device_id';
  static const _keyDirty = 'sync_dirty';
  static const _keyLastSyncedAt = 'sync_last_synced_at';

  static Future<WordStateStore> open() async {
    if (Platform.isWindows || Platform.isLinux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    final path = await _dbPath();
    final db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $_table (
            en TEXT PRIMARY KEY,
            unlocked INTEGER NOT NULL DEFAULT 0,
            favorite INTEGER NOT NULL DEFAULT 0,
            note TEXT NOT NULL DEFAULT '',
            updated_at INTEGER NOT NULL DEFAULT 0
          )
        ''');
      },
    );
    final prefs = await SharedPreferences.getInstance();
    return WordStateStore._(db, prefs);
  }

  static Future<String> _dbPath() async {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      final dir = await getApplicationDocumentsDirectory();
      return p.join(dir.path, 'rootmap.db');
    }
    return p.join(await getDatabasesPath(), 'rootmap.db');
  }

  Future<Map<String, WordState>> loadAll() async {
    final rows = await _db.query(_table);
    return {
      for (final row in rows)
        row['en'] as String: WordState(
          en: row['en'] as String,
          unlocked: (row['unlocked'] as int? ?? 0) == 1,
          favorite: (row['favorite'] as int? ?? 0) == 1,
          note: row['note'] as String? ?? '',
          updatedAt: (row['updated_at'] as int? ?? 0),
        ),
    };
  }

  Future<void> upsert(WordState state) async {
    await _db.insert(
      _table,
      {
        'en': state.en,
        'unlocked': state.unlocked ? 1 : 0,
        'favorite': state.favorite ? 1 : 0,
        'note': state.note,
        'updated_at': state.updatedAt,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await _prefs.setBool(_keyDirty, true);
  }

  /// Upsert many states without touching the dirty flag per row
  /// (used when applying a merged sync result).
  Future<void> upsertMany(
    Iterable<WordState> states, {
    bool markDirty = false,
  }) async {
    final batch = _db.batch();
    for (final s in states) {
      batch.insert(
        _table,
        {
          'en': s.en,
          'unlocked': s.unlocked ? 1 : 0,
          'favorite': s.favorite ? 1 : 0,
          'note': s.note,
          'updated_at': s.updatedAt,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
    if (markDirty) await _prefs.setBool(_keyDirty, true);
  }

  /// Clear unlocked flags only; favorites and notes are kept.
  Future<void> clearUnlocked() async {
    await _db.update(
      _table,
      {'unlocked': 0, 'updated_at': DateTime.now().millisecondsSinceEpoch},
    );
    await _prefs.setBool(_keyDirty, true);
  }

  Future<void> close() => _db.close();

  // ---- sync settings ----

  String get syncBaseUrl => _prefs.getString(_keySyncUrl) ?? '';

  Future<void> setSyncBaseUrl(String url) =>
      _prefs.setString(_keySyncUrl, url.trim());

  String get deviceId {
    var id = _prefs.getString(_keyDeviceId);
    if (id == null || id.isEmpty) {
      id =
          'dev-${DateTime.now().millisecondsSinceEpoch}-${DateTime.now().microsecond}';
      // Fire-and-forget is fine: the value is read back from prefs next time.
      unawaited(_prefs.setString(_keyDeviceId, id));
    }
    return id;
  }

  bool get isDirty => _prefs.getBool(_keyDirty) ?? false;

  Future<void> markClean() => _prefs.setBool(_keyDirty, false);

  int get lastSyncedAtMs => _prefs.getInt(_keyLastSyncedAt) ?? 0;

  Future<void> setLastSyncedAtMs(int ms) =>
      _prefs.setInt(_keyLastSyncedAt, ms);
}
