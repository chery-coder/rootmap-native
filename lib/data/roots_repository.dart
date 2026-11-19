import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/models.dart';

/// Loads the bundled word data (assets/data/roots.json).
///
/// The file is generated verbatim from the exported web map:
/// 103 roots, 1500 unique words, root order preserved (dev roots first).
class RootsRepository {
  RootsRepository._(this.roots);

  final List<RootEntry> roots;

  static RootsRepository? _cached;

  static Future<RootsRepository> load() async {
    final cached = _cached;
    if (cached != null) return cached;
    final raw = await rootBundle.loadString('assets/data/roots.json');
    final repo = RootsRepository.fromJsonString(raw);
    _cached = repo;
    return repo;
  }

  factory RootsRepository.fromJsonString(String raw) {
    final decoded = jsonDecode(raw) as List<dynamic>;
    final roots = decoded
        .map((e) => RootEntry.fromJson(e as Map<String, dynamic>))
        .toList();
    return RootsRepository._(roots);
  }

  int get totalWords => roots.fold(0, (n, r) => n + r.words.length);

  List<WordEntry> get allWords => roots.expand((r) => r.words).toList();

  WordEntry? findWord(String en) {
    for (final word in allWords) {
      if (word.en == en) return word;
    }
    return null;
  }

  /// Search by English substring or Chinese meaning substring.
  List<WordEntry> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return allWords
        .where(
          (w) =>
              w.en.toLowerCase().contains(q) ||
              w.cn.contains(query.trim()) ||
              w.rootId.toLowerCase().contains(q),
        )
        .toList();
  }
}
