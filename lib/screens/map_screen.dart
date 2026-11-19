import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/app_state.dart';
import '../services/sync_service.dart';
import '../theme.dart';
import 'territory_screen.dart';

/// Circular black map: 103 orange root nodes on a ring, tap a root to
/// fly into its territory. Matches the web map's look.
class MapScreen extends StatelessWidget {
  const MapScreen({super.key, required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('词根地图'),
        actions: [
          IconButton(
            icon: const Icon(Icons.shuffle),
            tooltip: '随机飞往一个单词',
            onPressed: () {
              final word = app.randomWord();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => TerritoryScreen(app: app, rootId: word.rootId, focusWord: word.en),
                ),
              );
            },
          ),
          IconButton(
            icon: Icon(
              Icons.cloud_sync,
              color: app.sync.enabled ? RootMapTheme.teal : RootMapTheme.textMuted,
            ),
            tooltip: '同步设置',
            onPressed: () => _showSyncDialog(context),
          ),
        ],
      ),
      body: Column(
        children: [
          _ProgressHud(app: app),
          Expanded(
            child: ListenableBuilder(
              listenable: app,
              builder: (context, _) => _MapCanvas(app: app),
            ),
          ),
          _Legend(app: app),
        ],
      ),
    );
  }

  Future<void> _showSyncDialog(BuildContext context) async {
    final controller = TextEditingController(text: app.sync.baseUrl);
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: RootMapTheme.surface,
        title: const Text('云同步', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '填入同步服务器地址（如 http://你的服务器:3000），'
              '留空则只保存在本机。进度、收藏、笔记按最后修改时间合并。',
              style: TextStyle(color: RootMapTheme.textMuted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                hintText: 'http://服务器地址:3000',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (saved == true) {
      await app.setSyncUrl(controller.text);
      if (app.sync.enabled) {
        await app.syncNow();
      }
    }
  }
}

class _ProgressHud extends StatelessWidget {
  const _ProgressHud({required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final statusText = switch (app.sync.status) {
          SyncStatus.syncing => '同步中…',
          SyncStatus.synced => app.sync.lastSyncedAt == null
              ? '已同步'
              : '已同步 ${_timeAgo(app.sync.lastSyncedAt!)}',
          SyncStatus.offline => '离线（下次自动重试）',
          SyncStatus.error => '同步失败：${app.sync.lastError ?? ''}',
          SyncStatus.idle => app.sync.enabled ? '未同步' : '仅本机',
        };
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    '已解锁 ${app.unlockedCount}/${app.totalWords}',
                    style: const TextStyle(
                      color: RootMapTheme.orange,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: app.sync.enabled && !app.syncing
                        ? () => app.syncNow()
                        : null,
                    child: Row(
                      children: [
                        if (app.syncing)
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        const SizedBox(width: 4),
                        Text(
                          statusText,
                          style: const TextStyle(
                            color: RootMapTheme.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: app.progress,
                backgroundColor: RootMapTheme.surfaceMuted,
                color: RootMapTheme.orange,
                minHeight: 6,
                borderRadius: BorderRadius.circular(3),
              ),
            ],
          ),
        );
      },
    );
  }

  static String _timeAgo(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inSeconds < 60) return '刚刚';
    if (d.inMinutes < 60) return '${d.inMinutes} 分钟前';
    return '${d.inHours} 小时前';
  }
}

class _MapCanvas extends StatelessWidget {
  const _MapCanvas({required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    final roots = app.repo.roots;
    return InteractiveViewer(
      minScale: 0.6,
      maxScale: 4,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = math.min(constraints.maxWidth, constraints.maxHeight);
          final center = size / 2;
          final radius = size / 2 - 34;
          return Center(
            child: SizedBox(
              width: size,
              height: size,
              child: Stack(
                children: [
                  // Orbit rings + connecting roads.
                  CustomPaint(
                    size: Size(size, size),
                    painter: _OrbitPainter(
                      center: Offset(center, center),
                      radius: radius,
                    ),
                  ),
                  // Center hub.
                  Positioned(
                    left: center - 62,
                    top: center - 62,
                    child: Container(
                      width: 124,
                      height: 124,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: RootMapTheme.surface,
                        border: Border.all(
                          color: RootMapTheme.orange,
                          width: 2,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            '103 词根',
                            style: TextStyle(
                              color: RootMapTheme.orange,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            '${app.totalWords} 词',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                            ),
                          ),
                          const Text(
                            '点节点进入领地',
                            style: TextStyle(
                              color: RootMapTheme.textMuted,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Root nodes.
                  for (var i = 0; i < roots.length; i++)
                    _RootNode(
                      root: roots[i],
                      center: Offset(center, center),
                      radius: radius,
                      angle: (i / roots.length) * math.pi * 2 - math.pi / 2,
                      app: app,
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _RootNode extends StatelessWidget {
  const _RootNode({
    required this.root,
    required this.center,
    required this.radius,
    required this.angle,
    required this.app,
  });

  final RootEntry root;
  final Offset center;
  final double radius;
  final double angle;
  final AppState app;

  @override
  Widget build(BuildContext context) {
    const nodeSize = 30.0;
    final x = center.dx + radius * math.cos(angle);
    final y = center.dy + radius * math.sin(angle);
    final unlocked = root.words.any((w) => app.stateFor(w.en).unlocked);
    return Positioned(
      left: x - nodeSize / 2,
      top: y - nodeSize / 2,
      child: GestureDetector(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => TerritoryScreen(app: app, rootId: root.id),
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
                color: unlocked
                    ? RootMapTheme.orange
                    : RootMapTheme.background,
                border: Border.all(color: RootMapTheme.orange, width: 2),
              ),
              child: Center(
                child: Text(
                  root.root.split(' ').first[0].toUpperCase(),
                  style: TextStyle(
                    color: unlocked ? Colors.black : RootMapTheme.orange,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 2),
            SizedBox(
              width: 52,
              child: Text(
                root.root.split(' ').first,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: root.dev ? RootMapTheme.teal : Colors.white,
                  fontSize: 9,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrbitPainter extends CustomPainter {
  _OrbitPainter({required this.center, required this.radius});

  final Offset center;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = RootMapTheme.orange.withAlpha(90)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(center, radius, paint);
    canvas.drawCircle(center, radius * 0.55, paint..color = RootMapTheme.orange.withAlpha(40));
    // Spokes from center to the ring.
    for (var i = 0; i < 12; i++) {
      final a = (i / 12) * math.pi * 2;
      canvas.drawLine(
        center,
        Offset(
          center.dx + radius * 0.55 * math.cos(a),
          center.dy + radius * 0.55 * math.sin(a),
        ),
        paint..color = RootMapTheme.orange.withAlpha(30),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _OrbitPainter oldDelegate) => false;
}

class _Legend extends StatelessWidget {
  const _Legend({required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _dot(RootMapTheme.orange, '词根'),
          const SizedBox(width: 16),
          _dot(RootMapTheme.teal, '开发词根'),
          const SizedBox(width: 16),
          _dot(Colors.white, '已解锁变实心'),
        ],
      ),
    );
  }

  Widget _dot(Color color, String label) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(color: RootMapTheme.textMuted, fontSize: 11)),
      ],
    );
  }
}
