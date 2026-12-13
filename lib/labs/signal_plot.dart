import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../design_system/adventure_theme.dart';

class SignalPlot extends StatelessWidget {
  const SignalPlot({
    super.key,
    required this.samples,
    required this.xLabel,
    required this.yLabel,
    this.color = AdventureColors.cyan,
  });
  final List<Offset> samples;
  final String xLabel, yLabel;
  final Color color;
  @override
  Widget build(BuildContext context) => Semantics(
    label:
        '$yLabel versus $xLabel. ${samples.isEmpty ? "No samples yet" : "Latest value ${samples.last.dy.toStringAsFixed(3)}"}',
    child: SizedBox(
      height: 190,
      width: double.infinity,
      child: CustomPaint(
        painter: _SignalPainter(samples, xLabel, yLabel, color),
      ),
    ),
  );
}

class _SignalPainter extends CustomPainter {
  const _SignalPainter(this.samples, this.xLabel, this.yLabel, this.color);
  final List<Offset> samples;
  final String xLabel, yLabel;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)),
      Paint()..color = AdventureColors.night,
    );
    final bounds = Rect.fromLTWH(
      42,
      22,
      math.max(1, size.width - 56),
      size.height - 52,
    );
    void text(String value, Offset point) {
      final p = TextPainter(
        text: TextSpan(
          text: value,
          style: const TextStyle(color: AdventureColors.muted, fontSize: 10),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      p.paint(canvas, point);
    }

    text(yLabel, const Offset(8, 5));
    text(xLabel, Offset(bounds.right - 45, size.height - 17));
    if (samples.length < 2) {
      text(
        'Run or step to collect data',
        Offset(bounds.left, bounds.center.dy),
      );
      return;
    }
    final minX = samples.first.dx, maxX = samples.last.dx;
    final minY = math.min(0.0, samples.map((p) => p.dy).reduce(math.min));
    final maxY = math.max(
      minY + .001,
      samples.map((p) => p.dy).reduce(math.max),
    );
    for (var i = 0; i < 4; i++) {
      final y = bounds.bottom - i / 3 * bounds.height;
      canvas.drawLine(
        Offset(bounds.left, y),
        Offset(bounds.right, y),
        Paint()..color = AdventureColors.line.withValues(alpha: .5),
      );
      text((minY + (maxY - minY) * i / 3).toStringAsFixed(2), Offset(3, y - 5));
    }
    text(minX.toStringAsFixed(1), Offset(bounds.left, bounds.bottom + 7));
    text(maxX.toStringAsFixed(1), Offset(bounds.right - 20, bounds.bottom + 7));
    final path = Path();
    for (var i = 0; i < samples.length; i++) {
      final p = Offset(
        bounds.left +
            (samples[i].dx - minX) / math.max(.001, maxX - minX) * bounds.width,
        bounds.bottom - (samples[i].dy - minY) / (maxY - minY) * bounds.height,
      );
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_SignalPainter oldDelegate) => true;
}
