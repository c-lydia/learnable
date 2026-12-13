import 'dart:math' as math;

import 'package:flutter/foundation.dart';

enum RobotKind { rover, mecanum, swerve, omni, arm }

extension RobotDescription on RobotKind {
  String get label => switch (this) {
    RobotKind.rover => 'Differential drive',
    RobotKind.mecanum => 'Mecanum',
    RobotKind.swerve => 'Swerve',
    RobotKind.omni => 'Omni drive',
    RobotKind.arm => 'Robot arm',
  };
  bool get holonomic =>
      this == RobotKind.mecanum ||
      this == RobotKind.swerve ||
      this == RobotKind.omni;
}

class V3 {
  const V3(this.x, this.y, this.z);
  final double x, y, z;
  V3 operator +(V3 b) => V3(x + b.x, y + b.y, z + b.z);
  V3 operator -(V3 b) => V3(x - b.x, y - b.y, z - b.z);
  V3 operator *(double scale) => V3(x * scale, y * scale, z * scale);
  double dot(V3 b) => x * b.x + y * b.y + z * b.z;
  V3 cross(V3 b) => V3(y * b.z - z * b.y, z * b.x - x * b.z, x * b.y - y * b.x);
  double get length => math.sqrt(dot(this));
  V3 get normalized => length == 0 ? const V3(0, 0, 0) : this * (1 / length);
}

class LabObstacle {
  const LabObstacle(this.x, this.y, this.width, this.depth, this.height);
  final double x, y, width, depth, height;
}

const labObstacles = [
  LabObstacle(1.6, 1.15, .8, .8, .65),
  LabObstacle(-1.7, -1.25, .7, 1.1, .45),
];

/// Local kinematics only. No ROS transport, contact dynamics, or sensor physics.
class RobotLabModel extends ChangeNotifier {
  RobotKind kind = RobotKind.rover;
  double sideways = 0;
  double x = 0,
      y = 0,
      heading = 0,
      forward = 0,
      turn = 0,
      elapsed = 0,
      wheelLeft = 0,
      wheelRight = 0;
  double base = 0, shoulder = .65, elbow = -.5, gripper = .5;
  bool blocked = false;
  final List<V3> trail = [const V3(0, 0, .012)];
  final List<(double, double, double, double)> telemetry = [];
  static const wheelTrack = .76, wheelRadius = .24, footprint = .48;
  void choose(RobotKind value) {
    kind = value;
    reset();
  }

  void command({double? speed, double? steering, double? lateral}) {
    if (lateral != null && lateral.isFinite) sideways = lateral.clamp(-.8, .8);
    if (speed != null && speed.isFinite) forward = speed.clamp(-.8, .8);
    if (steering != null && steering.isFinite) turn = steering.clamp(-1.5, 1.5);
    notifyListeners();
  }

  bool _collision(double px, double py) {
    if (px.abs() > 3.5 - footprint || py.abs() > 3.5 - footprint) return true;
    return labObstacles.any((o) {
      final cx = px.clamp(o.x - o.width / 2, o.x + o.width / 2);
      final cy = py.clamp(o.y - o.depth / 2, o.y + o.depth / 2);
      return math.pow(px - cx, 2) + math.pow(py - cy, 2) <
          footprint * footprint;
    });
  }

  void step(double dt) {
    if (kind == RobotKind.arm || !dt.isFinite || dt <= 0) return;
    dt = dt.clamp(0, .05);
    final mid = heading + turn * dt / 2;
    final strafe = kind.holonomic ? sideways : 0.0;
    final nx = x + (forward * math.cos(mid) - strafe * math.sin(mid)) * dt,
        ny = y + (forward * math.sin(mid) + strafe * math.cos(mid)) * dt;
    blocked = _collision(nx, ny);
    if (!blocked) {
      x = nx;
      y = ny;
    }
    heading = math.atan2(
      math.sin(heading + turn * dt),
      math.cos(heading + turn * dt),
    );
    if (!blocked) {
      wheelLeft += (forward - turn * wheelTrack / 2) * dt / wheelRadius;
      wheelRight += (forward + turn * wheelTrack / 2) * dt / wheelRadius;
    }
    elapsed += dt;
    telemetry.add((elapsed, x, y, heading));
    if (telemetry.length > 300) telemetry.removeAt(0);
    final point = V3(x, y, .012);
    if ((point - trail.last).length > .04) {
      trail.add(point);
      if (trail.length > 240) trail.removeAt(0);
    }
    notifyListeners();
  }

  void joint({double? yaw, double? lift, double? bend, double? opening}) {
    if (yaw != null && yaw.isFinite) base = yaw.clamp(-math.pi, math.pi);
    if (lift != null && lift.isFinite) shoulder = lift.clamp(.2, 1.4);
    if (bend != null && bend.isFinite) elbow = bend.clamp(-.8, 1.4);
    if (opening != null && opening.isFinite) gripper = opening.clamp(0, 1);
    notifyListeners();
  }

  List<V3> get armPoints {
    const origin = V3(0, 0, .55);
    V3 segment(double angle, double length) => V3(
      math.cos(base) * math.cos(angle) * length,
      math.sin(base) * math.cos(angle) * length,
      math.sin(angle) * length,
    );
    final joint = origin + segment(shoulder, .9);
    return [origin, joint, joint + segment(shoulder + elbow, .75)];
  }

  void reset() {
    telemetry.clear();
    sideways = 0;
    x = 0;
    y = 0;
    heading = 0;
    forward = 0;
    turn = 0;
    elapsed = 0;
    wheelLeft = 0;
    wheelRight = 0;
    blocked = false;
    base = 0;
    shoulder = .65;
    elbow = -.5;
    gripper = .5;
    trail
      ..clear()
      ..add(const V3(0, 0, .012));
    notifyListeners();
  }
}
