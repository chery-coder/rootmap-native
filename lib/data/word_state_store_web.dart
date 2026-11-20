import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';

/// Web persistence for per-word state (unlocked / favorite / note).
///
/// Storage: JSON map persisted in SharedPreferences (localStorage).
class WordStateStore {
  WordStateStore._(this._prefs, this._cache);

  final SharedPreferences _prefs;
  final Map<String, WordState> _cache;

  static const _keyStates = 'word_state_map_json';
  static const _keySyncUrl = 'sync_base_url';
  static const _keyDeviceId = 'sync_device_id';
  static const _keyDirty = 'sync_dirty';
  static const _keyLastSyncedAt = 'sync_last_synced_at';

  static Future<WordStateStore> open() async {
    final prefs = await SharedPreferences.getInstance();
    final cache = <String, WordState>{};
    final raw = prefs.getString(_keyStates);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        for (final entry in decoded.entries) {
          if (entry.value is Map<String, dynamic>) {
            cache[entry.key] = WordState.fromJson(
              entry.value as Map<String, dynamic>,
            );
          }
        }
      } catch (_) {
        // Ignore corrupted local storage and start fresh.
      }
    }
    return WordStateStore._(prefs, cache);
  }

  Future<void> _flush() async {
    final encoded = jsonEncode({
      for (final entry in _cache.entries) entry.key: entry.value.toJson(),
    });
    await _prefs.setString(_keyStates, encoded);
  }

  Future<Map<String, WordState>> loadAll() async {
    return Map<String, WordState>.of(_cache);
  }

  Future<void> upsert(WordState state) async {
    _cache[state.en] = state;
    await _flush();
    await _prefs.setBool(_keyDirty, true);
  }

  Future<void> upsertMany(
    Iterable<WordState> states, {
    bool markDirty = false,
  }) async {
    for (final s in states) {
      _cache[s.en] = s;
    }
    await _flush();
    if (markDirty) await _prefs.setBool(_keyDirty, true);
  }

  Future<void> clearUnlocked() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final key in _cache.keys.toList()) {
      final current = _cache[key]!;
      _cache[key] = current.copyWith(unlocked: false, updatedAt: now);
    }
    await _flush();
    await _prefs.setBool(_keyDirty, true);
  }

  Future<void> close() async {}

  // ---- sync settings ----

  String get syncBaseUrl => _prefs.getString(_keySyncUrl) ?? '';

  Future<void> setSyncBaseUrl(String url) =>
      _prefs.setString(_keySyncUrl, url.trim());

  String get deviceId {
    var id = _prefs.getString(_keyDeviceId);
    if (id == null || id.isEmpty) {
      id =
          'web-${DateTime.now().millisecondsSinceEpoch}-${DateTime.now().microsecond}';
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
