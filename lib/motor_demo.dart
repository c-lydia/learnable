import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'design_system/adventure_theme.dart';

/// A visual speed experiment, not a simulation of a physical motor's RPM.
class MotorDemo extends StatefulWidget {
  const MotorDemo({super.key});

  @override
  State<MotorDemo> createState() => _MotorDemoState();
}

class _MotorDemoState extends State<MotorDemo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rotation = AnimationController(vsync: this);
  double _speed = 0;
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _updateRotation();
  }

  void _updateRotation() {
    if (_speed == 0 || _reduceMotion) {
      // Keep the current angle so stopping does not snap the blades back.
      _rotation.stop();
    } else {
      // At 100%, one turn takes 800 ms; at 50%, it takes 1600 ms.
      _rotation.repeat(
        period: Duration(milliseconds: (80000 / _speed).round()),
      );
    }
  }

  @override
  void dispose() {
    _rotation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final status = _speed == 0
        ? 'Stopped'
        : _reduceMotion
        ? 'Motion paused · ${_speed.round()}% speed'
        : 'Running · ${_speed.round()}% speed';

    return Card(
      color: AdventureColors.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AdventureColors.line),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Try the motor',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            const Text(
              'Move the speed slider and watch the fan. '
              'Bring it back to zero to stop.',
              style: TextStyle(height: 1.5),
            ),
            const SizedBox(height: 20),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 240),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: ExcludeSemantics(
                    child: RepaintBoundary(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          const CustomPaint(painter: _FanHousingPainter()),
                          RotationTransition(
                            key: const ValueKey('fan-rotation'),
                            turns: _rotation,
                            child: const CustomPaint(
                              painter: _FanBladesPainter(),
                            ),
                          ),
                          Center(
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AdventureColors.gold,
                                  width: 3,
                                ),
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    AdventureColors.line,
                                    AdventureColors.sky,
                                  ],
                                ),
                              ),
                              child: const Icon(
                                Icons.bolt,
                                size: 20,
                                color: AdventureColors.gold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: Text(
                status,
                style: const TextStyle(color: AdventureColors.cyan),
              ),
            ),
            const SizedBox(height: 20),
            const Text('Motor speed'),
            Semantics(
              label: 'Motor speed',
              child: Slider(
                value: _speed,
                min: 0,
                max: 100,
                divisions: 20,
                label: '${_speed.round()}%',
                semanticFormatterCallback: (value) =>
                    '${value.round()} percent',
                onChanged: (value) {
                  setState(() => _speed = value);
                  _updateRotation();
                },
              ),
            ),
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [Text('0% · Off'), Text('100%')],
            ),
            const SizedBox(height: 16),
            Text(
              _reduceMotion
                  ? 'Animation is paused by your reduced-motion setting. '
                        'You can still adjust the speed value.'
                  : 'Visual demo · The percentage controls this animation, '
                        'not a measured motor speed.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AdventureColors.muted, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _FanHousingPainter extends CustomPainter {
  const _FanHousingPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.shortestSide / 240);
    const bounds = Rect.fromLTWH(-114, -114, 228, 228);
    canvas.drawCircle(
      Offset.zero,
      114,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AdventureColors.line, Color(0xFF283A52)],
        ).createShader(bounds),
    );
    canvas.drawCircle(
      Offset.zero,
      100,
      Paint()..color = const Color(0xFF131F32),
    );
    for (final radius in [96.0, 108.0]) {
      canvas.drawCircle(
        Offset.zero,
        radius,
        Paint()
          ..color = const Color(0xFFB5AD8A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }
    for (var i = 0; i < 8; i++) {
      final angle = i * math.pi / 4;
      final screw = Offset(math.cos(angle), math.sin(angle)) * 105;
      canvas.drawCircle(screw, 3, Paint()..color = AdventureColors.gold);
    }
  }

  @override
  bool shouldRepaint(_FanHousingPainter oldDelegate) => false;
}

class _FanBladesPainter extends CustomPainter {
  const _FanBladesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.shortestSide / 240);
    final blade = Path()
      ..moveTo(-10, -8)
      ..cubicTo(-48, -38, -48, -83, -18, -88)
      ..cubicTo(15, -95, 51, -65, 35, -46)
      ..quadraticBezierTo(10, -36, 10, -8)
      ..close();
    final fill = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AdventureColors.success, Color(0xFF528D9D)],
      ).createShader(const Rect.fromLTWH(-48, -95, 99, 90));
    for (var i = 0; i < 3; i++) {
      canvas.drawPath(blade, fill);
      canvas.drawPath(
        blade,
        Paint()
          ..color = const Color(0xFFCAE8D8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      canvas.rotate(math.pi * 2 / 3);
    }
  }

  @override
  bool shouldRepaint(_FanBladesPainter oldDelegate) => false;
}
