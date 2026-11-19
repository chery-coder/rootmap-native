import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/app_state.dart';
import '../theme.dart';
import 'word_detail_screen.dart';

/// Shared list row for a word (used by Favorites / Notes / Search).
class WordListTile extends StatelessWidget {
  const WordListTile({
    super.key,
    required this.app,
    required this.word,
    this.subtitle,
  });

  final AppState app;
  final WordEntry word;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final root = app.repo.roots.firstWhere((r) => r.id == word.rootId);
    return ListTile(
      title: RichText(
        text: TextSpan(
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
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
      subtitle: Text(
        subtitle ?? word.cn,
        style: const TextStyle(color: RootMapTheme.textMuted),
      ),
      trailing: app.stateFor(word.en).favorite
          ? const Icon(Icons.star, color: RootMapTheme.teal, size: 20)
          : null,
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => WordDetailScreen(app: app, root: root, word: word),
          ),
        );
      },
    );
  }
}

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key, required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('收藏')),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final words = app.favoriteWords;
          if (words.isEmpty) {
            return const Center(
              child: Text(
                '还没有收藏。\n在单词详情页点右上角的星星即可收藏。',
                textAlign: TextAlign.center,
                style: TextStyle(color: RootMapTheme.textMuted),
              ),
            );
          }
          return ListView.separated(
            itemCount: words.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) =>
                WordListTile(app: app, word: words[i]),
          );
        },
      ),
    );
  }
}

class NotesScreen extends StatelessWidget {
  const NotesScreen({super.key, required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('笔记')),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final words = app.notedWords;
          if (words.isEmpty) {
            return const Center(
              child: Text(
                '还没有笔记。\n在单词详情页写下笔记并保存。',
                textAlign: TextAlign.center,
                style: TextStyle(color: RootMapTheme.textMuted),
              ),
            );
          }
          return ListView.separated(
            itemCount: words.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final word = words[i];
              return WordListTile(
                app: app,
                word: word,
                subtitle: app.stateFor(word.en).note,
              );
            },
          );
        },
      ),
    );
  }
}
