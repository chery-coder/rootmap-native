import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/roots_repository.dart';
import '../data/word_state_store.dart';
import '../models/models.dart';
import '../services/sync_service.dart';

/// App-wide state: the word data plus per-word user state.
///
/// Every mutation stamps `updatedAt` (now) and marks the store dirty,
/// so the next sync pushes it. The UI listens to this notifier.
class AppState extends ChangeNotifier {
  AppState._(this.repo, this.store, this.sync);

  final RootsRepository repo;
  final WordStateStore store;
  final SyncService sync;

  Map<String, WordState> _states = {};
  bool _syncing = false;
  Timer? _autoSyncTimer;

  static Future<AppState> init() async {
    final repo = await RootsRepository.load();
    final store = await WordStateStore.open();
    final sync = SyncService(store);
    final app = AppState._(repo, store, sync);
    app._states = await store.loadAll();
    if (sync.enabled) {
      unawaited(app.syncNow());
    }
    return app;
  }

  Map<String, WordState> get states => _states;

  int get totalWords => repo.totalWords;

  int get unlockedCount =>
      _states.values.where((s) => s.unlocked).length;

  double get progress =>
      totalWords == 0 ? 0 : unlockedCount / totalWords;

  bool get syncing => _syncing;

  WordState stateFor(String en) => _states[en] ?? WordState(en: en);

  List<WordEntry> get favoriteWords => repo.allWords
      .where((w) => stateFor(w.en).favorite)
      .toList();

  List<WordEntry> get notedWords => repo.allWords
      .where((w) => stateFor(w.en).note.isNotEmpty)
      .toList()
    ..sort(
      (a, b) => stateFor(b.en).updatedAt.compareTo(stateFor(a.en).updatedAt),
    );

  Future<void> _save(WordState state) async {
    _states[state.en] = state;
    await store.upsert(state);
    notifyListeners();
    _scheduleAutoSync();
  }

  void _scheduleAutoSync() {
    if (!sync.enabled) return;
    _autoSyncTimer?.cancel();
    _autoSyncTimer = Timer(const Duration(milliseconds: 1500), () {
      unawaited(syncNow());
    });
  }

  int _now() => DateTime.now().millisecondsSinceEpoch;

  Future<void> markUnlocked(String en) async {
    final current = stateFor(en);
    if (current.unlocked) return;
    await _save(current.copyWith(unlocked: true, updatedAt: _now()));
  }

  Future<void> toggleFavorite(String en) async {
    final current = stateFor(en);
    await _save(
      current.copyWith(favorite: !current.favorite, updatedAt: _now()),
    );
  }

  Future<void> saveNote(String en, String note) async {
    final current = stateFor(en);
    await _save(current.copyWith(note: note, updatedAt: _now()));
  }

  Future<void> clearProgress() async {
    await store.clearUnlocked();
    _states = await store.loadAll();
    notifyListeners();
    _scheduleAutoSync();
  }

  Future<void> setSyncUrl(String url) async {
    await store.setSyncBaseUrl(url);
    if (url.trim().isEmpty) {
      sync.status = SyncStatus.idle;
      sync.lastError = null;
    }
    notifyListeners();
  }

  /// Sync with the server (if configured). After a successful sync the
  /// local state map is reloaded so merged remote changes appear.
  Future<bool> syncNow() async {
    if (!sync.enabled || _syncing) return false;
    _syncing = true;
    notifyListeners();
    try {
      final ok = await sync.syncNow(_states);
      if (ok) {
        _states = await store.loadAll();
      }
      return ok;
    } finally {
      _syncing = false;
      notifyListeners();
    }
  }

  WordEntry randomWord() {
    final all = repo.allWords;
    all.shuffle();
    return all.first;
  }
}
