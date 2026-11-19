// Data models for RootMap.
//
// The word list is bundled verbatim from the exported web map
// (`assets/data/roots.json`): 103 roots, 1500 unique words.
// No exam-level labels exist in the data.

class WordEntry {
  const WordEntry({
    required this.en,
    required this.prefix,
    required this.prefixMeaning,
    required this.rootPart,
    required this.suffix,
    required this.suffixMeaning,
    required this.cn,
    required this.hook,
    required this.scene,
    required this.kind,
    required this.rootId,
  });

  factory WordEntry.fromJson(Map<String, dynamic> json, String rootId) {
    return WordEntry(
      en: json['en'] as String? ?? '',
      prefix: json['prefix'] as String? ?? '',
      prefixMeaning: json['prefixMeaning'] as String? ?? '',
      rootPart: json['rootPart'] as String? ?? '',
      suffix: json['suffix'] as String? ?? '',
      suffixMeaning: json['suffixMeaning'] as String? ?? '',
      cn: json['cn'] as String? ?? '',
      hook: json['hook'] as String? ?? '',
      scene: json['scene'] as String? ?? '',
      kind: json['kind'] as String? ?? '',
      rootId: rootId,
    );
  }

  /// English word, e.g. "import".
  final String en;

  /// Prefix part, e.g. "im" (teal in the UI). Empty when there is none.
  final String prefix;

  /// What the prefix means, e.g. "向内".
  final String prefixMeaning;

  /// Root part, e.g. "port" (orange in the UI).
  final String rootPart;

  /// Suffix part, e.g. "able".
  final String suffix;

  /// What the suffix means.
  final String suffixMeaning;

  /// Chinese meaning.
  final String cn;

  /// Memory hook / mnemonic sentence.
  final String hook;

  /// One-sentence line-scene description.
  final String scene;

  /// Scene kind key (one of 81 kinds), used by the line-art painter.
  final String kind;

  /// Owning root id, e.g. "port".
  final String rootId;

  /// Word split in display order: [prefix?, root, suffix?].
  List<({String text, WordPart part})> get parts {
    final out = <({String text, WordPart part})>[];
    if (prefix.isNotEmpty) out.add((text: prefix, part: WordPart.prefix));
    if (rootPart.isNotEmpty) {
      out.add((text: rootPart, part: WordPart.root));
    } else {
      // Fallback: the whole word is the root.
      out.add((text: en, part: WordPart.root));
      return out;
    }
    if (suffix.isNotEmpty) out.add((text: suffix, part: WordPart.suffix));
    return out;
  }
}

enum WordPart { prefix, root, suffix }

class RootEntry {
  const RootEntry({
    required this.id,
    required this.dev,
    required this.root,
    required this.meaning,
    required this.origin,
    required this.words,
  });

  factory RootEntry.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String? ?? '';
    final rawWords = json['words'] as List<dynamic>? ?? const [];
    return RootEntry(
      id: id,
      dev: json['dev'] as bool? ?? false,
      root: json['root'] as String? ?? id,
      meaning: json['meaning'] as String? ?? '',
      origin: json['origin'] as String? ?? '',
      words: rawWords
          .map(
            (w) => WordEntry.fromJson(w as Map<String, dynamic>, id),
          )
          .toList(),
    );
  }

  /// Stable id, e.g. "port".
  final String id;

  /// True for software-development roots (shown with a DEV badge).
  final bool dev;

  /// Display form, e.g. "port" or "ven / vent".
  final String root;

  /// Chinese meaning of the root, e.g. "携带、运输".
  final String meaning;

  /// Etymology note.
  final String origin;

  final List<WordEntry> words;
}

/// Per-word user state. [updatedAt] is epoch milliseconds (UTC) and is the
/// conflict-resolution key for cloud sync (last write wins).
class WordState {
  const WordState({
    required this.en,
    this.unlocked = false,
    this.favorite = false,
    this.note = '',
    this.updatedAt = 0,
  });

  factory WordState.fromJson(Map<String, dynamic> json) {
    return WordState(
      en: json['en'] as String? ?? '',
      unlocked: json['unlocked'] == true || json['unlocked'] == 1,
      favorite: json['favorite'] == true || json['favorite'] == 1,
      note: json['note'] as String? ?? '',
      updatedAt: (json['updatedAt'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'en': en,
    'unlocked': unlocked,
    'favorite': favorite,
    'note': note,
    'updatedAt': updatedAt,
  };

  WordState copyWith({
    bool? unlocked,
    bool? favorite,
    String? note,
    int? updatedAt,
  }) {
    return WordState(
      en: en,
      unlocked: unlocked ?? this.unlocked,
      favorite: favorite ?? this.favorite,
      note: note ?? this.note,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  final String en;
  final bool unlocked;
  final bool favorite;
  final String note;
  final int updatedAt;

  bool get isEmpty => !unlocked && !favorite && note.isEmpty;
}
