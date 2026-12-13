import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../design_system/adventure_theme.dart';
import 'robot_model.dart';

class RobotScenePainter extends CustomPainter {
  RobotScenePainter({
    required this.robot,
    required this.azimuth,
    required this.elevation,
    required this.distance,
    required this.grid,
    required this.axes,
    required this.trail,
    required this.selectedPart,
    required this.sensors,
  }) : super(repaint: robot);
  final RobotLabModel robot;
  final double azimuth, elevation, distance;
  final bool grid, axes, trail;
  final String selectedPart;
  final Set<String> sensors;
  late Size _size;
  late V3 _right, _up, _toward;
  final List<_Face> _faces = [];
  double _depth(V3 v) => distance - (v - const V3(0, 0, .45)).dot(_toward);
  Offset _project(V3 v) {
    final p = v - const V3(0, 0, .45);
    final factor =
        math.min(_size.width, _size.height) * 1.65 / math.max(.4, _depth(v));
    return Offset(
      _size.width / 2 + p.dot(_right) * factor,
      _size.height * .56 - p.dot(_up) * factor,
    );
  }

  void _line(Canvas c, V3 a, V3 b, Color color, [double width = 1]) =>
      c.drawLine(
        _project(a),
        _project(b),
        Paint()
          ..color = color
          ..strokeWidth = width,
      );
  void _face(List<V3> vertices, Color color, String part) {
    _faces.add(
      _Face(
        vertices,
        part == selectedPart
            ? Color.lerp(color, AdventureColors.gold, .65)!
            : color,
      ),
    );
  }

  V3 _world(V3 point) => V3(
    robot.x +
        point.x * math.cos(robot.heading) -
        point.y * math.sin(robot.heading),
    robot.y +
        point.x * math.sin(robot.heading) +
        point.y * math.cos(robot.heading),
    point.z,
  );
  void _box(
    V3 center,
    V3 dimensions,
    Color color,
    String part, {
    bool rover = false,
  }) {
    final points = <V3>[];
    for (final z in [-1.0, 1.0]) {
      for (final y in [-1.0, 1.0]) {
        for (final x in [-1.0, 1.0]) {
          final v =
              center +
              V3(
                dimensions.x * x / 2,
                dimensions.y * y / 2,
                dimensions.z * z / 2,
              );
          points.add(rover ? _world(v) : v);
        }
      }
    }
    _solid(points, color, part);
  }

  void _solid(List<V3> p, Color color, String part) {
    const sides = [
      [0, 1, 3, 2],
      [4, 6, 7, 5],
      [0, 4, 5, 1],
      [2, 3, 7, 6],
      [0, 2, 6, 4],
      [1, 5, 7, 3],
    ];
    for (var i = 0; i < sides.length; i++) {
      _face(
        sides[i].map((j) => p[j]).toList(),
        Color.lerp(
          color,
          i == 1 ? Colors.white : Colors.black,
          i == 1 ? .18 : .08 + i * .035,
        )!,
        part,
      );
    }
  }

  void _cylinder(
    V3 center,
    V3 axis,
    double radius,
    double length,
    Color color,
    String part, {
    bool rover = false,
    double rotation = 0,
  }) {
    final n = axis.normalized;
    final a = n
        .cross(n.z.abs() > .8 ? const V3(0, 1, 0) : const V3(0, 0, 1))
        .normalized;
    final b = n.cross(a).normalized;
    final front = <V3>[], back = <V3>[];
    for (var i = 0; i < 18; i++) {
      final t = i * math.pi * 2 / 18 + rotation;
      final ring = a * (radius * math.cos(t)) + b * (radius * math.sin(t));
      final p = center + ring + n * (length / 2),
          q = center + ring - n * (length / 2);
      front.add(rover ? _world(p) : p);
      back.add(rover ? _world(q) : q);
    }
    _face(front, Color.lerp(color, Colors.white, .15)!, part);
    _face(back, color, part);
    for (var i = 0; i < 18; i++) {
      _face(
        [front[i], back[i], back[(i + 1) % 18], front[(i + 1) % 18]],
        Color.lerp(color, Colors.black, .12 + (i % 3) * .08)!,
        part,
      );
    }
  }

  void _beam(
    V3 start,
    V3 end,
    Color color,
    String part, {
    double width = .24,
    double thickness = .2,
  }) {
    final direction = (end - start).normalized;
    final side = direction.cross(const V3(0, 0, 1)).normalized;
    final up = direction.cross(side).normalized;
    final points = <V3>[];
    for (final t in [start, end]) {
      for (final y in [-1.0, 1.0]) {
        for (final x in [-1.0, 1.0]) {
          points.add(t + side * (x * width / 2) + up * (y * thickness / 2));
        }
      }
    }
    _solid(points, color, part);
  }

  @override
  void paint(Canvas canvas, Size size) {
    _size = size;
    _faces.clear();
    _toward = V3(
      math.cos(elevation) * math.cos(azimuth),
      math.cos(elevation) * math.sin(azimuth),
      math.sin(elevation),
    );
    _right = V3(-math.sin(azimuth), math.cos(azimuth), 0);
    _up = _toward.cross(_right);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -.4),
          radius: 1.2,
          colors: [Color(0xFF293D50), Color(0xFF111D2D)],
        ).createShader(Offset.zero & size),
    );
    final floor = Path()
      ..addPolygon([
        _project(const V3(-3.5, -3.5, 0)),
        _project(const V3(3.5, -3.5, 0)),
        _project(const V3(3.5, 3.5, 0)),
        _project(const V3(-3.5, 3.5, 0)),
      ], true);
    canvas.drawPath(floor, Paint()..color = const Color(0xFF223647));
    canvas.drawPath(
      floor,
      Paint()
        ..color = AdventureColors.gold.withValues(alpha: .4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    if (grid) {
      for (var i = -7; i <= 7; i++) {
        final n = i * .5;
        _line(canvas, V3(n, -3.5, 0), V3(n, 3.5, 0), const Color(0x334E8B9C));
        _line(canvas, V3(-3.5, n, 0), V3(3.5, n, 0), const Color(0x334E8B9C));
      }
    }
    if (trail && robot.kind != RobotKind.arm) {
      for (var i = 1; i < robot.trail.length; i++) {
        _line(
          canvas,
          robot.trail[i - 1],
          robot.trail[i],
          AdventureColors.cyan,
          2,
        );
      }
    }
    for (final o in labObstacles) {
      _box(
        V3(o.x, o.y, o.height / 2),
        V3(o.width, o.depth, o.height),
        const Color(0xFF6B647F),
        'obstacle',
      );
    }
    if (robot.kind != RobotKind.arm) {
      _box(
        const V3(0, 0, .36),
        const V3(.94, .62, .24),
        const Color(0xFFCBDCCF),
        'base_link',
        rover: true,
      );
      _box(
        const V3(-.08, 0, .53),
        const V3(.57, .48, .12),
        const Color(0xFF628DA0),
        'base_link',
        rover: true,
      );
      final wheelPositions = robot.kind == RobotKind.rover
          ? [const V3(0, -.39, .24), const V3(0, .39, .24)]
          : robot.kind == RobotKind.omni
          ? List.generate(
              3,
              (i) => V3(
                .43 * math.cos(i * math.pi * 2 / 3),
                .43 * math.sin(i * math.pi * 2 / 3),
                .24,
              ),
            )
          : [
              const V3(-.32, -.4, .24),
              const V3(.32, -.4, .24),
              const V3(-.32, .4, .24),
              const V3(.32, .4, .24),
            ];
      for (final center in wheelPositions) {
        final steering = robot.kind == RobotKind.swerve
            ? math.atan2(
                robot.sideways + robot.turn * center.x,
                robot.forward - robot.turn * center.y,
              )
            : robot.kind == RobotKind.omni
            ? math.atan2(center.y, center.x) - math.pi / 2
            : 0.0;
        final axis = V3(-math.sin(steering), math.cos(steering), 0);
        final side = center.y < 0 ? -1.0 : 1.0;
        final part = side < 0 ? 'right_wheel' : 'left_wheel';
        final angle = side < 0 ? robot.wheelRight : robot.wheelLeft;
        _cylinder(
          center,
          axis,
          .24,
          .16,
          const Color(0xFF162432),
          part,
          rover: true,
          rotation: angle,
        );
        _cylinder(
          center + axis * (side * .09),
          axis,
          .11,
          .015,
          AdventureColors.gold,
          part,
          rover: true,
          rotation: angle,
        );
        if (robot.kind == RobotKind.mecanum || robot.kind == RobotKind.omni) {
          for (var j = 0; j < 6; j++) {
            final a = j * math.pi / 3 + angle;
            final pos = center + V3(.205 * math.cos(a), 0, .205 * math.sin(a));
            _cylinder(
              pos,
              const V3(.5, 1, .5),
              .035,
              .18,
              const Color(0xFF7A9CA5),
              part,
              rover: true,
            );
          }
        }
      }
      _box(
        const V3(-.34, 0, .12),
        const V3(.13, .18, .22),
        const Color(0xFF213346),
        'caster',
        rover: true,
      );
      if (sensors.contains('LiDAR')) {
        _cylinder(
          const V3(.12, 0, .67),
          const V3(0, 0, 1),
          .13,
          .17,
          AdventureColors.cyan,
          'sensor',
          rover: true,
        );
      }
      if (sensors.contains('IMU')) {
        _box(
          const V3(-.18, 0, .63),
          const V3(.16, .14, .04),
          const Color(0xFF81C998),
          'sensor',
          rover: true,
        );
      }
      for (final sensor in ['RGB camera', 'Depth camera', 'IR', 'Ultrasonic']) {
        if (!sensors.contains(sensor)) continue;
        final y = sensor == 'RGB camera'
            ? -.17
            : sensor == 'Depth camera'
            ? .17
            : sensor == 'IR'
            ? -.1
            : .1;
        final z = (sensor == 'IR' || sensor == 'Ultrasonic') ? .28 : .57;
        _box(
          V3(.44, y, z),
          const V3(.1, .13, .1),
          const Color(0xFF647E94),
          'sensor',
          rover: true,
        );
        _cylinder(
          V3(.5, y, z),
          const V3(1, 0, 0),
          .035,
          .025,
          AdventureColors.cyan,
          'sensor',
          rover: true,
        );
      }
      if (sensors.contains('Odometry wheels')) {
        _cylinder(
          const V3(-.25, .25, .08),
          const V3(0, 1, 0),
          .08,
          .04,
          AdventureColors.violet,
          'sensor',
          rover: true,
        );
      }
      _box(
        const V3(.48, 0, .39),
        const V3(.025, .3, .07),
        AdventureColors.gold,
        'base_link',
        rover: true,
      );
    } else {
      _cylinder(
        const V3(0, 0, .1),
        const V3(0, 0, 1),
        .4,
        .2,
        const Color(0xFF6C8C9C),
        'base_link',
      );
      _cylinder(
        const V3(0, 0, .36),
        const V3(0, 0, 1),
        .19,
        .34,
        const Color(0xFFCEDCCF),
        'base_link',
      );
      final points = robot.armPoints;
      _beam(points[0], points[1], const Color(0xFF87BBC0), 'upper_arm');
      _beam(points[1], points[2], const Color(0xFFDCD4BE), 'forearm');
      final axis = V3(-math.sin(robot.base), math.cos(robot.base), 0);
      for (var i = 0; i < 2; i++) {
        _cylinder(
          points[i],
          axis,
          .17,
          .3,
          AdventureColors.gold,
          i == 0 ? 'shoulder' : 'elbow',
        );
      }
      _box(
        points[2],
        const V3(.22, .22, .18),
        const Color(0xFF5F8496),
        'gripper',
      );
      final forward = V3(math.cos(robot.base), math.sin(robot.base), 0);
      for (final sign in [-1.0, 1.0]) {
        final p = points[2] + axis * (sign * (.08 + robot.gripper * .12));
        _beam(
          p,
          p + forward * .24,
          AdventureColors.cyan,
          'gripper',
          width: .06,
          thickness: .08,
        );
      }
    }
    _faces.sort(
      (a, b) =>
          (b.vertices.map(_depth).reduce((x, y) => x + y) / b.vertices.length)
              .compareTo(
                a.vertices.map(_depth).reduce((x, y) => x + y) /
                    a.vertices.length,
              ),
    );
    for (final face in _faces) {
      final path = Path()
        ..addPolygon(face.vertices.map(_project).toList(), true);
      canvas.drawPath(path, Paint()..color = face.color);
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0x22435F6C)
          ..style = PaintingStyle.stroke
          ..strokeWidth = .6,
      );
    }
    if (axes) {
      void frame(V3 origin, double scale) {
        _line(
          canvas,
          origin,
          origin + V3(scale, 0, 0),
          const Color(0xFFFF968F),
          2.5,
        );
        _line(
          canvas,
          origin,
          origin + V3(0, scale, 0),
          const Color(0xFFA8DDB0),
          2.5,
        );
        _line(
          canvas,
          origin,
          origin + V3(0, 0, scale),
          AdventureColors.cyan,
          2.5,
        );
      }

      frame(const V3(-2.8, -2.8, .02), .65);
      frame(
        robot.kind == RobotKind.arm
            ? robot.armPoints.last
            : V3(robot.x, robot.y, .7),
        .4,
      );
    }
  }

  @override
  bool shouldRepaint(RobotScenePainter oldDelegate) => true;
}

class _Face {
  const _Face(this.vertices, this.color);
  final List<V3> vertices;
  final Color color;
}
