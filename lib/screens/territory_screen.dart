import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/app_state.dart';
import '../theme.dart';
import 'word_detail_screen.dart';

/// One root's territory: its words on a ring. Tap a word for its scene.
class TerritoryScreen extends StatelessWidget {
  const TerritoryScreen({
    super.key,
    required this.app,
    required this.rootId,
    this.focusWord,
  });

  final AppState app;
  final String rootId;

  /// If set (e.g. from random fly), open this word's detail immediately.
  final String? focusWord;

  @override
  Widget build(BuildContext context) {
    final root = app.repo.roots.firstWhere(
      (r) => r.id == rootId,
      orElse: () => app.repo.roots.first,
    );
    if (focusWord != null) {
      // Open the focused word right after the first frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final word = root.words.where((w) => w.en == focusWord);
        if (word.isNotEmpty && context.mounted) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => WordDetailScreen(app: app, root: root, word: word.first),
            ),
          );
        }
      });
    }
    return Scaffold(
      appBar: AppBar(
        title: Text('${root.root} · ${root.meaning}'),
        actions: [
          if (root.dev)
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: Chip(
                label: Text('DEV', style: TextStyle(fontSize: 11)),
                backgroundColor: RootMapTheme.teal,
                labelStyle: TextStyle(color: Colors.black),
              ),
            ),
        ],
      ),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final unlockedHere = root.words
              .where((w) => app.stateFor(w.en).unlocked)
              .length;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      root.origin,
                      style: const TextStyle(color: RootMapTheme.textMuted),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '已解锁 $unlockedHere/${root.words.length} 词',
                      style: const TextStyle(color: RootMapTheme.orange),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: InteractiveViewer(
                  minScale: 0.6,
                  maxScale: 4,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final size = math.min(
                        constraints.maxWidth,
                        constraints.maxHeight,
                      );
                      final center = size / 2;
                      final radius = size / 2 - 48;
                      return Center(
                        child: SizedBox(
                          width: size,
                          height: size,
                          child: Stack(
                            children: [
                              CustomPaint(
                                size: Size(size, size),
                                painter: _RingPainter(
                                  center: Offset(center, center),
                                  radius: radius,
                                ),
                              ),
                              Positioned(
                                left: center - 52,
                                top: center - 52,
                                child: Container(
                                  width: 104,
                                  height: 104,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: RootMapTheme.surface,
                                    border: Border.all(
                                      color: RootMapTheme.orange,
                                      width: 2,
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      root.root,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: RootMapTheme.orange,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 18,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              for (var i = 0; i < root.words.length; i++)
                                _WordNode(
                                  word: root.words[i],
                                  app: app,
                                  root: root,
                                  center: Offset(center, center),
                                  radius: radius,
                                  angle:
                                      (i / root.words.length) * math.pi * 2 -
                                      math.pi / 2,
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _WordNode extends StatelessWidget {
  const _WordNode({
    required this.word,
    required this.app,
    required this.root,
    required this.center,
    required this.radius,
    required this.angle,
  });

  final WordEntry word;
  final AppState app;
  final RootEntry root;
  final Offset center;
  final double radius;
  final double angle;

  @override
  Widget build(BuildContext context) {
    const nodeSize = 34.0;
    final x = center.dx + radius * math.cos(angle);
    final y = center.dy + radius * math.sin(angle);
    final state = app.stateFor(word.en);
    return Positioned(
      left: x - nodeSize / 2,
      top: y - nodeSize / 2,
      child: GestureDetector(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => WordDetailScreen(app: app, root: root, word: word),
            ),
          );
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: nodeSize,
              height: nodeSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: state.unlocked
                    ? RootMapTheme.orange
                    : RootMapTheme.background,
                border: Border.all(color: RootMapTheme.orange, width: 2),
              ),
              child: Center(
                child: Text(
                  word.en[0].toUpperCase(),
                  style: TextStyle(
                    color: state.unlocked ? Colors.black : RootMapTheme.orange,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 2),
            SizedBox(
              width: 64,
              child: Text(
                word.en,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: state.favorite ? RootMapTheme.teal : Colors.white,
                  fontSize: 10,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.center, required this.radius});

  final Offset center;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = RootMapTheme.orange.withAlpha(90)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) => false;
}
