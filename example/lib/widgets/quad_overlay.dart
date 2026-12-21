import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../dto/quad_data.dart';

class QuadOverlayStream extends StatelessWidget {
  final ValueListenable<QuadOverlayData> listenable;

  const QuadOverlayStream({required this.listenable, super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<QuadOverlayData>(
      valueListenable: listenable,
      builder: (context, data, _) {
        if (data.isEmpty) {
          return const SizedBox.shrink();
        }
        return LayoutBuilder(
          builder: (context, constraints) {
            final avail = Size(constraints.maxWidth, constraints.maxHeight);
            if (!avail.width.isFinite ||
                !avail.height.isFinite ||
                avail.isEmpty) {
              return const SizedBox.shrink();
            }
            return CustomPaint(
              size: avail,
              painter: _QuadPainter(data: data, available: avail),
            );
          },
        );
      },
    );
  }
}

class _QuadPainter extends CustomPainter {
  static const _color = Color(0xFF4CAF50);

  final QuadOverlayData data;
  final Size available;

  _QuadPainter({required this.data, required this.available});

  @override
  void paint(Canvas canvas, Size size) {
    final src = data.sourceSize;
    if (src.width <= 0 || src.height <= 0) {
      return;
    }
    final scaleByW = available.width / src.width;
    final scaleByH = available.height / src.height;
    final scale = max(scaleByW, scaleByH);
    final translateX = (available.width - src.width * scale) / 2;
    final translateY = (available.height - src.height * scale) / 2;

    final paint = Paint()
      ..color = _color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    for (final quad in data.quads) {
      if (quad.points.length < 4) {
        continue;
      }
      final points = quad.points
          .map(
            (p) => Offset(p.x * scale + translateX, p.y * scale + translateY),
          )
          .toList();

      final path = Path()
        ..moveTo(points[0].dx, points[0].dy)
        ..lineTo(points[1].dx, points[1].dy)
        ..lineTo(points[2].dx, points[2].dy)
        ..lineTo(points[3].dx, points[3].dy)
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _QuadPainter oldDelegate) {
    return oldDelegate.data != data || oldDelegate.available != available;
  }
}
