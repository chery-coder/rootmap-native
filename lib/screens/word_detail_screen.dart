import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/app_state.dart';
import '../services/speech_service.dart';
import '../theme.dart';
import '../widgets/line_scene.dart';
import '../widgets/pronounce_buttons.dart';

/// One word's scene, in the video's style:
/// big split word (teal prefix, orange root, white suffix),
/// Chinese meaning, mnemonic hook, line-art scene, favorite + notes.
class WordDetailScreen extends StatefulWidget {
  const WordDetailScreen({
    super.key,
    required this.app,
    required this.root,
    required this.word,
  });

  final AppState app;
  final RootEntry root;
  final WordEntry word;

  @override
  State<WordDetailScreen> createState() => _WordDetailScreenState();
}

class _WordDetailScreenState extends State<WordDetailScreen> {
  late final TextEditingController _noteController;
  bool _noteDirty = false;

  @override
  void initState() {
    super.initState();
    _noteController = TextEditingController(
      text: widget.app.stateFor(widget.word.en).note,
    );
    // Opening a word marks it unlocked (same as the web map).
    widget.app.markUnlocked(widget.word.en);
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  WordEntry get word => widget.word;
  AppState get app => widget.app;

  @override
  Widget build(BuildContext context) {
    final index = widget.root.words.indexWhere((w) => w.en == word.en);
    final hasPrev = index > 0;
    final hasNext = index >= 0 && index < widget.root.words.length - 1;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.root.root),
        actions: [
          ListenableBuilder(
            listenable: app,
            builder: (context, _) {
              final fav = app.stateFor(word.en).favorite;
              return IconButton(
                icon: fav
                    ? const Icon(Icons.star, color: RootMapTheme.teal)
                    : const Icon(Icons.star_border, color: Colors.white),
                tooltip: fav ? '取消收藏' : '收藏',
                onPressed: () => app.toggleFavorite(word.en),
              );
            },
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Prefix hint, top-left style (like the video overlay).
                if (word.prefix.isNotEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${word.prefix}  ${word.prefixMeaning}',
                      style: const TextStyle(
                        color: RootMapTheme.teal,
                        fontSize: 16,
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                // Big split word (tap to pronounce).
                GestureDetector(
                  onTap: () => SpeechService.instance.speak(word.en),
                  child: RichText(
                    textAlign: TextAlign.center,
                    text: TextSpan(
                      style: const TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.bold,
                      ),
                      children: [
                        for (final part in word.parts)
                          TextSpan(
                            text: part.text,
                            style: TextStyle(
                              color: switch (part.part) {
                                WordPart.prefix => RootMapTheme.teal,
                                WordPart.root => RootMapTheme.orange,
                                WordPart.suffix => Colors.white,
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                PronounceBar(word: word.en),
                const SizedBox(height: 10),
                Text(
                  word.cn,
                  style: const TextStyle(fontSize: 20, color: Colors.white),
                ),
                const SizedBox(height: 4),
                if (word.suffix.isNotEmpty)
                  Text(
                    '${word.suffix}：${word.suffixMeaning}',
                    style: const TextStyle(color: RootMapTheme.textMuted),
                  ),
                const SizedBox(height: 20),
                LineScene(kind: word.kind, size: 200),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: RootMapTheme.surface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        word.scene,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '口诀：${word.hook}',
                        style: const TextStyle(
                          color: RootMapTheme.orange,
                          fontSize: 15,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                // Notes.
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '我的笔记',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _noteController,
                  maxLines: 4,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    hintText: '写下你的联想、例句或易错点…',
                  ),
                  onChanged: (_) {
                    if (!_noteDirty) setState(() => _noteDirty = true);
                  },
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: _noteDirty
                        ? () async {
                            final messenger = ScaffoldMessenger.of(context);
                            await app.saveNote(word.en, _noteController.text);
                            if (mounted) {
                              setState(() => _noteDirty = false);
                              messenger.showSnackBar(
                                const SnackBar(content: Text('笔记已保存（将同步）')),
                              );
                            }
                          }
                        : null,
                    child: const Text('保存笔记'),
                  ),
                ),
                const SizedBox(height: 12),
                // Prev / next in the same root.
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    OutlinedButton(
                      onPressed: hasPrev
                          ? () => _goTo(context, index - 1)
                          : null,
                      child: const Text('上一个'),
                    ),
                    Text(
                      '${index + 1}/${widget.root.words.length}',
                      style: const TextStyle(color: RootMapTheme.textMuted),
                    ),
                    OutlinedButton(
                      onPressed: hasNext
                          ? () => _goTo(context, index + 1)
                          : null,
                      child: const Text('下一个'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // Same-root words.
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final w in widget.root.words)
                      ChoiceChip(
                        label: Text(w.en),
                        selected: w.en == word.en,
                        selectedColor: RootMapTheme.orange,
                        labelStyle: TextStyle(
                          color: w.en == word.en
                              ? Colors.black
                              : Colors.white,
                        ),
                        onSelected: (_) {
                          if (w.en != word.en) _goToWord(context, w);
                        },
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _goTo(BuildContext context, int index) {
    _goToWord(context, widget.root.words[index]);
  }

  void _goToWord(BuildContext context, WordEntry next) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) =>
            WordDetailScreen(app: app, root: widget.root, word: next),
      ),
    );
  }
}
