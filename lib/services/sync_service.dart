import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/word_state_store.dart';
import '../models/models.dart';

/// Cloud sync for word state.
///
/// Protocol (implemented by `server/express` and
/// `server/cloudflare-worker` — same two endpoints):
///
///   GET  {baseUrl}/sync/state            -> {"states": [WordState...]}
///   POST {baseUrl}/sync/state            -> {"states": [WordState...]}
///        body: {"deviceId": "...", "states": [...]}
///
/// Merge rule: last write wins per word, keyed by `updatedAt`
/// (epoch milliseconds). Offline behaviour: a failed POST leaves the
/// local dirty flag set; the next `syncNow()` retries. No credentials
/// are ever stored in the app — the base URL is user-configured and
/// the server in this repo ships with no auth (add a token header in
/// [SyncService] and on the server if you deploy it publicly).
enum SyncStatus { idle, syncing, synced, offline, error }

class SyncService {
  SyncService(this._store) {
    final lastMs = _store.lastSyncedAtMs;
    if (enabled && lastMs > 0) {
      lastSyncedAt = DateTime.fromMillisecondsSinceEpoch(lastMs);
      if (!_store.isDirty) {
        status = SyncStatus.synced;
      }
    }
  }

  final WordStateStore _store;

  SyncStatus status = SyncStatus.idle;
  DateTime? lastSyncedAt;
  String? lastError;

  bool get enabled => _store.syncBaseUrl.isNotEmpty;

  String get baseUrl => _store.syncBaseUrl;

  Uri _uri(String path) {
    final base = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    return Uri.parse('$base$path');
  }

  /// Push local state, then pull the server state and merge.
  /// Returns true when the round-trip succeeded.
  Future<bool> syncNow(Map<String, WordState> local) async {
    if (!enabled) return false;
    status = SyncStatus.syncing;
    lastError = null;
    try {
      // 1. Push local state (server merges last-write-wins too).
      final pushRes = await http
          .post(
            _uri('/sync/state'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'deviceId': _store.deviceId,
              'states': local.values.map((s) => s.toJson()).toList(),
            }),
          )
          .timeout(const Duration(seconds: 15));
      if (pushRes.statusCode != 200) {
        throw Exception('push failed: HTTP ${pushRes.statusCode}');
      }

      // 2. Pull the merged server state and apply it locally.
      final pullRes = await http
          .get(_uri('/sync/state'))
          .timeout(const Duration(seconds: 15));
      if (pullRes.statusCode != 200) {
        throw Exception('pull failed: HTTP ${pullRes.statusCode}');
      }
      final remote = _parseStates(pullRes.body);
      final merged = merge(local, remote);
      await _store.upsertMany(merged.values);
      await _store.markClean();
      final now = DateTime.now();
      await _store.setLastSyncedAtMs(now.millisecondsSinceEpoch);
      status = SyncStatus.synced;
      lastSyncedAt = now;
      return true;
    } on Exception catch (e) {
      status = SyncStatus.offline;
      lastError = e.toString();
      return false;
    }
  }

  /// Last-write-wins merge of two state maps.
  static Map<String, WordState> merge(
    Map<String, WordState> local,
    Map<String, WordState> remote,
  ) {
    final out = Map<String, WordState>.of(local);
    for (final entry in remote.entries) {
      final existing = out[entry.key];
      if (existing == null || entry.value.updatedAt >= existing.updatedAt) {
        out[entry.key] = entry.value;
      }
    }
    return out;
  }

  static Map<String, WordState> _parseStates(String body) {
    final decoded = jsonDecode(body) as Map<String, dynamic>;
    final raw = decoded['states'] as List<dynamic>? ?? const [];
    return {
      for (final item in raw)
        if (item is Map<String, dynamic>)
          (item['en'] as String): WordState.fromJson(item),
    };
  }
}
