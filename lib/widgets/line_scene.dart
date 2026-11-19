import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// White line-art scene, drawn with [CustomPainter].
///
/// The web map uses a white line-style 3D scene per word; here each of the
/// 81 scene kinds maps to a small hand-drawn line icon in the same style
/// (white strokes on black). Unknown kinds fall back to a generic orbit.
class LineScene extends StatelessWidget {
  const LineScene({super.key, required this.kind, this.size = 180});

  final String kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: RootMapTheme.surface,
        border: Border.all(color: RootMapTheme.lineWhite.withAlpha(60)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: CustomPaint(
        painter: _LineScenePainter(_group(kind)),
        size: Size(size, size),
      ),
    );
  }

  static String _group(String kind) {
    const eye = {'eye', 'suspect', 'predict'};
    const book = {'book', 'docpen', 'docstamp', 'scroll', 'report', 'dictate'};
    const coin = {'coin', 'piggy'};
    const vehicle = {'truck', 'tractor', 'crane'};
    const heart = {'heartfeel', 'respect'};
    const hand = {'hand', 'handshake', 'grab'};
    const road = {'road', 'movearrows', 'steps', 'footstep', 'stepsback'};
    const mountain = {'stone', 'cliff', 'wall', 'crackwall', 'pillar'};
    const building = {'hall', 'factory', 'framebuild', 'stage', 'theater'};
    const signal = {'signal', 'chat', 'camera', 'projector'};
    const tools = {'tools', 'fork', 'penrevise', 'pendraw', 'keyhold'};
    if (eye.contains(kind)) return 'eye';
    if (book.contains(kind)) return 'book';
    if (coin.contains(kind)) return 'coin';
    if (vehicle.contains(kind)) return 'vehicle';
    if (heart.contains(kind)) return 'heart';
    if (hand.contains(kind)) return 'hand';
    if (road.contains(kind)) return 'road';
    if (mountain.contains(kind)) return 'mountain';
    if (building.contains(kind)) return 'building';
    if (signal.contains(kind)) return 'signal';
    if (tools.contains(kind)) return 'tools';
    const direct = {
      'bulb',
      'flag',
      'volcano',
      'dna',
      'sprout',
      'shieldcheck',
      'scales',
      'telescope',
      'chartdown',
      'magnify',
      'cube',
      'shapes',
      'magnet',
      'arrowtarget',
      'atlas',
      'board',
      'folder',
      'sign',
      'stamp',
      'suitcase',
      'syringe',
      'doorintro',
      'doorvisit',
      'eject',
      'extract',
      'interrupt',
      'dismiss',
      'distract',
      'reject',
      'submit',
      'conduct',
      'contract',
      'clash',
      'crossline',
      'shapeshift',
      'harborIn',
      'harborOut',
      'pipe',
    };
    if (direct.contains(kind)) return kind;
    return 'orbit';
  }
}

class _LineScenePainter extends CustomPainter {
  _LineScenePainter(this.group);

  final String group;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = RootMapTheme.lineWhite
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final accent = Paint()
      ..color = RootMapTheme.orange
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.32;

    void circle(Offset o, double rad, [Paint? p]) =>
        canvas.drawCircle(o, rad, p ?? paint);
    void line(Offset a, Offset b, [Paint? p]) =>
        canvas.drawLine(a, b, p ?? paint);

    switch (group) {
      case 'eye':
        canvas.drawOval(Rect.fromCenter(center: c, width: r * 2.2, height: r), paint);
        circle(c, r * 0.45, accent);
        break;
      case 'book':
        final rect = Rect.fromCenter(center: c, width: r * 1.5, height: r * 1.7);
        canvas.drawRect(rect, paint);
        line(Offset(c.dx, rect.top), Offset(c.dx, rect.bottom));
        line(Offset(rect.left + 10, c.dy - r * 0.4), Offset(c.dx - 10, c.dy - r * 0.4));
        line(Offset(rect.left + 10, c.dy), Offset(c.dx - 10, c.dy));
        line(Offset(c.dx + 10, c.dy - r * 0.4), Offset(rect.right - 10, c.dy - r * 0.4));
        line(Offset(c.dx + 10, c.dy), Offset(rect.right - 10, c.dy));
        break;
      case 'bulb':
        circle(c, r * 0.55, accent);
        line(Offset(c.dx - r * 0.3, c.dy + r * 0.7), Offset(c.dx + r * 0.3, c.dy + r * 0.7));
        line(Offset(c.dx - r * 0.25, c.dy + r * 0.9), Offset(c.dx + r * 0.25, c.dy + r * 0.9));
        line(Offset(c.dx, c.dy - r), Offset(c.dx, c.dy - r * 1.2));
        break;
      case 'flag':
        line(Offset(c.dx - r * 0.5, c.dy - r), Offset(c.dx - r * 0.5, c.dy + r));
        final flag = Path()
          ..moveTo(c.dx - r * 0.5, c.dy - r)
          ..lineTo(c.dx + r * 0.7, c.dy - r * 0.6)
          ..lineTo(c.dx - r * 0.5, c.dy - r * 0.2)
          ..close();
        canvas.drawPath(flag, accent);
        break;
      case 'coin':
        circle(c, r * 0.7, accent);
        circle(c, r * 0.45);
        break;
      case 'volcano':
        final tri = Path()
          ..moveTo(c.dx - r, c.dy + r * 0.8)
          ..lineTo(c.dx, c.dy - r)
          ..lineTo(c.dx + r, c.dy + r * 0.8)
          ..close();
        canvas.drawPath(tri, paint);
        line(Offset(c.dx - r * 0.25, c.dy - r * 0.7), Offset(c.dx, c.dy - r * 1.15), accent);
        line(Offset(c.dx + r * 0.25, c.dy - r * 0.7), Offset(c.dx, c.dy - r * 1.15), accent);
        break;
      case 'dna':
        for (var i = 0; i < 4; i++) {
          final y = c.dy - r + i * (2 * r / 3);
          line(Offset(c.dx - r * 0.5, y), Offset(c.dx + r * 0.5, y));
        }
        canvas.drawArc(Rect.fromCenter(center: c, width: r, height: 2 * r), 0, math.pi, false, paint);
        canvas.drawArc(Rect.fromCenter(center: c, width: r, height: 2 * r), math.pi, math.pi, false, accent);
        break;
      case 'sprout':
        line(Offset(c.dx, c.dy + r), Offset(c.dx, c.dy - r * 0.2));
        canvas.drawArc(Rect.fromCenter(center: Offset(c.dx - r * 0.4, c.dy - r * 0.3), width: r * 0.8, height: r * 0.6), math.pi, math.pi * 0.9, false, accent);
        canvas.drawArc(Rect.fromCenter(center: Offset(c.dx + r * 0.4, c.dy - r * 0.3), width: r * 0.8, height: r * 0.6), 0, math.pi * 0.9, false, paint);
        break;
      case 'shieldcheck':
        final shield = Path()
          ..moveTo(c.dx, c.dy - r)
          ..lineTo(c.dx + r * 0.8, c.dy - r * 0.6)
          ..lineTo(c.dx + r * 0.8, c.dy + r * 0.2)
          ..quadraticBezierTo(c.dx + r * 0.8, c.dy + r * 0.9, c.dx, c.dy + r)
          ..quadraticBezierTo(c.dx - r * 0.8, c.dy + r * 0.9, c.dx - r * 0.8, c.dy + r * 0.2)
          ..lineTo(c.dx - r * 0.8, c.dy - r * 0.6)
          ..close();
        canvas.drawPath(shield, paint);
        line(Offset(c.dx - r * 0.4, c.dy), Offset(c.dx - r * 0.1, c.dy + r * 0.3), accent);
        line(Offset(c.dx - r * 0.1, c.dy + r * 0.3), Offset(c.dx + r * 0.45, c.dy - r * 0.35), accent);
        break;
      case 'scales':
        line(Offset(c.dx, c.dy - r), Offset(c.dx, c.dy + r));
        line(Offset(c.dx - r, c.dy - r * 0.6), Offset(c.dx + r, c.dy - r * 0.6));
        canvas.drawArc(Rect.fromCenter(center: Offset(c.dx - r * 0.7, c.dy - r * 0.2), width: r * 0.6, height: r * 0.5), 0, math.pi, false, paint);
        canvas.drawArc(Rect.fromCenter(center: Offset(c.dx + r * 0.7, c.dy - r * 0.2), width: r * 0.6, height: r * 0.5), 0, math.pi, false, accent);
        break;
      case 'telescope':
        line(Offset(c.dx - r, c.dy + r * 0.5), Offset(c.dx + r * 0.6, c.dy - r * 0.4));
        line(Offset(c.dx + r * 0.6, c.dy - r * 0.4), Offset(c.dx + r * 0.8, c.dy - r * 0.6), accent);
        line(Offset(c.dx - r * 0.2, c.dy + r * 0.1), Offset(c.dx - r * 0.4, c.dy + r));
        line(Offset(c.dx + r * 0.2, c.dy + r * 0.3), Offset(c.dx, c.dy + r));
        break;
      case 'chartdown':
        line(Offset(c.dx - r, c.dy + r * 0.2), Offset(c.dx - r * 0.3, c.dy - r * 0.4));
        line(Offset(c.dx - r * 0.3, c.dy - r * 0.4), Offset(c.dx + r * 0.3, c.dy + r * 0.1));
        line(Offset(c.dx + r * 0.3, c.dy + r * 0.1), Offset(c.dx + r, c.dy - r * 0.6), accent);
        line(Offset(c.dx - r, c.dy + r), Offset(c.dx + r, c.dy + r));
        break;
      case 'magnify':
        circle(Offset(c.dx - r * 0.2, c.dy - r * 0.2), r * 0.55, accent);
        line(Offset(c.dx + r * 0.2, c.dy + r * 0.2), Offset(c.dx + r, c.dy + r));
        break;
      case 'cube':
      case 'shapes':
        final cube = Path()
          ..moveTo(c.dx, c.dy - r)
          ..lineTo(c.dx + r * 0.9, c.dy - r * 0.4)
          ..lineTo(c.dx + r * 0.9, c.dy + r * 0.5)
          ..lineTo(c.dx, c.dy + r)
          ..lineTo(c.dx - r * 0.9, c.dy + r * 0.5)
          ..lineTo(c.dx - r * 0.9, c.dy - r * 0.4)
          ..close();
        canvas.drawPath(cube, paint);
        line(Offset(c.dx, c.dy - r), Offset(c.dx, c.dy + r * 0.2), accent);
        break;
      case 'magnet':
        canvas.drawArc(Rect.fromCenter(center: c, width: r * 1.6, height: r * 1.6), math.pi, math.pi, false, paint);
        line(Offset(c.dx - r * 0.8, c.dy), Offset(c.dx - r * 0.8, c.dy - r * 0.4), accent);
        line(Offset(c.dx + r * 0.8, c.dy), Offset(c.dx + r * 0.8, c.dy - r * 0.4), accent);
        break;
      case 'heart':
        final heart = Path()
          ..moveTo(c.dx, c.dy + r * 0.7)
          ..cubicTo(c.dx - r * 1.1, c.dy - r * 0.2, c.dx - r * 0.6, c.dy - r, c.dx, c.dy - r * 0.3)
          ..cubicTo(c.dx + r * 0.6, c.dy - r, c.dx + r * 1.1, c.dy - r * 0.2, c.dx, c.dy + r * 0.7);
        canvas.drawPath(heart, accent);
        break;
      case 'vehicle':
        final body = Rect.fromCenter(center: c, width: r * 1.8, height: r * 0.8);
        canvas.drawRect(body, paint);
        circle(Offset(c.dx - r * 0.5, c.dy + r * 0.6), r * 0.25, accent);
        circle(Offset(c.dx + r * 0.5, c.dy + r * 0.6), r * 0.25, accent);
        break;
      case 'road':
        line(Offset(c.dx - r, c.dy + r), Offset(c.dx, c.dy - r));
        line(Offset(c.dx + r, c.dy + r), Offset(c.dx, c.dy - r));
        line(Offset(c.dx, c.dy + r * 0.5), Offset(c.dx, c.dy), accent);
        break;
      case 'mountain':
        final m = Path()
          ..moveTo(c.dx - r, c.dy + r * 0.8)
          ..lineTo(c.dx - r * 0.3, c.dy - r * 0.6)
          ..lineTo(c.dx + r * 0.1, c.dy + r * 0.2)
          ..lineTo(c.dx + r * 0.5, c.dy - r * 0.9)
          ..lineTo(c.dx + r, c.dy + r * 0.8)
          ..close();
        canvas.drawPath(m, paint);
        break;
      case 'building':
        canvas.drawRect(Rect.fromCenter(center: c, width: r * 1.6, height: r * 1.2), paint);
        line(Offset(c.dx, c.dy - r * 0.6), Offset(c.dx, c.dy + r * 0.6), accent);
        break;
      case 'signal':
        for (var i = 0; i < 3; i++) {
          canvas.drawArc(Rect.fromCenter(center: c, width: r * (0.6 + i * 0.5), height: r * (0.6 + i * 0.5)), -math.pi / 3, math.pi * 2 / 3, false, i == 2 ? accent : paint);
        }
        circle(c, r * 0.12, accent);
        break;
      case 'tools':
        line(Offset(c.dx - r * 0.6, c.dy + r * 0.6), Offset(c.dx + r * 0.6, c.dy - r * 0.6), accent);
        line(Offset(c.dx + r * 0.6, c.dy + r * 0.6), Offset(c.dx - r * 0.6, c.dy - r * 0.6));
        break;
      case 'arrowtarget':
        circle(c, r * 0.8);
        circle(c, r * 0.45, accent);
        line(Offset(c.dx, c.dy - r), Offset(c.dx, c.dy + r * 0.2), accent);
        break;
      case 'atlas':
      case 'board':
      case 'folder':
      case 'sign':
      case 'stamp':
      case 'suitcase':
      case 'syringe':
      case 'doorintro':
      case 'doorvisit':
      case 'eject':
      case 'extract':
      case 'interrupt':
      case 'dismiss':
      case 'distract':
      case 'reject':
      case 'submit':
      case 'conduct':
      case 'contract':
      case 'clash':
      case 'crossline':
      case 'shapeshift':
      case 'harborIn':
      case 'harborOut':
      case 'pipe':
        canvas.drawRect(Rect.fromCenter(center: c, width: r * 1.5, height: r * 1.1), paint);
        line(Offset(c.dx - r * 0.5, c.dy), Offset(c.dx + r * 0.5, c.dy), accent);
        break;
      case 'orbit':
      default:
        circle(c, r * 0.8);
        canvas.drawOval(Rect.fromCenter(center: c, width: r * 2.2, height: r * 0.8), accent);
        circle(c, r * 0.15, accent);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _LineScenePainter oldDelegate) =>
      oldDelegate.group != group;
}
