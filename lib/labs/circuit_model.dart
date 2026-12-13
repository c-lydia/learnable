import 'dart:math' as math;

import 'custom_component.dart';

enum CircuitPartKind {
  resistor,
  led,
  switchContact,
  pushButton,
  potentiometer,
  diode,
  photoresistor,
  thermistor,
  voltmeter,
  ammeter,
  custom,
}

extension CircuitPartDescription on CircuitPartKind {
  String get label => switch (this) {
    CircuitPartKind.resistor => 'Resistor',
    CircuitPartKind.led => 'LED',
    CircuitPartKind.switchContact => 'Switch',
    CircuitPartKind.pushButton => 'Push button',
    CircuitPartKind.potentiometer => 'Potentiometer',
    CircuitPartKind.diode => 'Diode',
    CircuitPartKind.photoresistor => 'Light sensor',
    CircuitPartKind.thermistor => 'NTC thermistor',
    CircuitPartKind.voltmeter => 'Voltmeter',
    CircuitPartKind.ammeter => 'Ammeter',
    CircuitPartKind.custom => 'Custom component',
  };
  bool get isDiode =>
      this == CircuitPartKind.led || this == CircuitPartKind.diode;
  bool get isContact =>
      this == CircuitPartKind.switchContact ||
      this == CircuitPartKind.pushButton;
}

class CircuitPart {
  CircuitPart(
    this.id,
    this.kind,
    this.x,
    this.y, {
    this.resistance = 330,
    this.closed = true,
    double? level,
    this.definition,
  }) : level =
           level ??
           (kind == CircuitPartKind.photoresistor
               ? 100
               : kind == CircuitPartKind.thermistor
               ? 25
               : .5);
  final String id;
  final CircuitPartKind kind;
  final CustomComponentDefinition? definition;
  double x, y, resistance, level;
  bool closed;
  String get label => definition?.name ?? kind.label;
  List<String> get pinNames =>
      definition?.pins ??
      ['A', 'B', if (kind == CircuitPartKind.potentiometer) 'W'];
  double get forwardDrop => kind == CircuitPartKind.led ? 2 : .7;
  double get sensorResistance => kind == CircuitPartKind.photoresistor
      ? 10000 * math.pow(100 / level.clamp(1, 10000), .7).toDouble()
      : 10000 *
            math.exp(
              3950 * (1 / (level.clamp(-20, 100) + 273.15) - 1 / 298.15),
            );
  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind.name,
    'x': x,
    'y': y,
    'resistance': resistance,
    'closed': closed,
    'level': level,
    if (definition != null) 'definition': definition!.toJson(),
  };
}

class CircuitResult {
  const CircuitResult(
    this.voltages,
    this.currents, {
    this.error,
    this.floating = const {},
  });
  final Map<String, double> voltages, currents;
  final String? error;
  final Set<String> floating;
}

/// Small DC nodal solver. LEDs use a piecewise 2 V drop + 20 ohm model.
/// It models a circuit, not the instruction set or electrical limits of an MCU.
class CircuitModel {
  final List<CircuitPart> parts = [];
  final List<(String, String)> wires = [];
  final Map<String, bool> outputs = {'D2': true, 'D3': false};
  String board = 'Arduino Uno';
  double get supply => board == 'Arduino Uno' ? 5 : 3.3;
  List<String> get pins => [
    'board:VCC',
    'board:GND',
    'board:D2',
    'board:D3',
    for (final p in parts)
      for (final pin in p.pinNames) '${p.id}:$pin',
  ];

  CircuitModel();
  factory CircuitModel.example() {
    return CircuitModel()
      ..parts.addAll([
        CircuitPart('R1', CircuitPartKind.resistor, 340, 130),
        CircuitPart('L2', CircuitPartKind.led, 610, 260),
      ])
      ..wires.addAll([
        ('board:D2', 'R1:A'),
        ('R1:B', 'L2:A'),
        ('L2:B', 'board:GND'),
      ]);
  }

  CircuitPart add(CircuitPartKind kind) {
    if (parts.length >= 24 ||
        pins.length + (kind == CircuitPartKind.potentiometer ? 3 : 2) > 100) {
      throw StateError(
        'This circuit is full. Remove a component before placing another.',
      );
    }
    if (kind == CircuitPartKind.custom) {
      throw ArgumentError('Use addCustom with a component definition.');
    }
    var n = parts.length + 1;
    final prefix = switch (kind) {
      CircuitPartKind.resistor => 'R',
      CircuitPartKind.led => 'L',
      CircuitPartKind.switchContact => 'S',
      CircuitPartKind.pushButton => 'B',
      CircuitPartKind.potentiometer => 'P',
      CircuitPartKind.diode => 'D',
      CircuitPartKind.photoresistor => 'LS',
      CircuitPartKind.thermistor => 'NTC',
      CircuitPartKind.voltmeter => 'VM',
      CircuitPartKind.ammeter => 'AM',
      CircuitPartKind.custom => 'C',
    };
    while (parts.any((p) => p.id == '$prefix$n')) {
      n++;
    }
    final part = CircuitPart(
      '$prefix$n',
      kind,
      300 + (parts.length % 3) * 200.0,
      100 + (parts.length ~/ 3) * 130.0,
    );
    part.y = part.y.clamp(40, 480);
    if (kind == CircuitPartKind.pushButton) part.closed = false;
    if (kind == CircuitPartKind.potentiometer) part.resistance = 10000;
    parts.add(part);
    return part;
  }

  CircuitPart addCustom(CustomComponentDefinition definition) {
    if (parts.length >= 24 || pins.length + definition.pins.length > 100) {
      throw StateError(
        'This circuit is full. Remove a component before placing another.',
      );
    }
    var n = parts.length + 1;
    while (parts.any((p) => p.id == 'C$n')) {
      n++;
    }
    final part = CircuitPart(
      'C$n',
      CircuitPartKind.custom,
      300 + (parts.length % 3) * 200.0,
      (100 + (parts.length ~/ 3) * 130.0).clamp(40, 400),
      definition: definition,
    );
    parts.add(part);
    return part;
  }

  void remove(String id) {
    parts.removeWhere((p) => p.id == id);
    wires.removeWhere(
      (w) => w.$1.startsWith('$id:') || w.$2.startsWith('$id:'),
    );
  }

  void connect(String a, String b) {
    if (a == b || !pins.contains(a) || !pins.contains(b)) return;
    if (wires.any(
      (w) => (w.$1 == a && w.$2 == b) || (w.$1 == b && w.$2 == a),
    )) {
      return;
    }
    wires.add((a, b));
  }

  Map<String, dynamic> toJson() => {
    'board': board,
    'outputs': outputs,
    'parts': parts.map((p) => p.toJson()).toList(),
    'wires': wires.map((w) => [w.$1, w.$2]).toList(),
  };
  factory CircuitModel.fromJson(Map<String, dynamic> value) {
    final model = CircuitModel();
    if ([
      'Arduino Uno',
      'ESP32',
      'Raspberry Pi Pico',
    ].contains(value['board'])) {
      model.board = value['board'] as String;
    }
    final savedOutputs = value['outputs'];
    if (savedOutputs is Map) {
      for (final pin in model.outputs.keys.toList()) {
        model.outputs[pin] = savedOutputs[pin] == true;
      }
    }
    for (final p in (value['parts'] as List? ?? []).take(24)) {
      final resistance = (p['resistance'] as num).toDouble();
      model.parts.add(
        CircuitPart(
          p['id'] as String,
          CircuitPartKind.values.byName(p['kind'] as String),
          (p['x'] as num).toDouble().clamp(220, 820),
          (p['y'] as num).toDouble().clamp(20, 500),
          resistance: resistance.isFinite ? resistance.clamp(10, 1000000) : 330,
          closed: p['closed'] == true,
          level: (p['level'] as num?)?.toDouble(),
          definition: p['kind'] == 'custom'
              ? CustomComponentDefinition.fromJson(
                  Map<String, dynamic>.from(p['definition'] as Map),
                )
              : null,
        ),
      );
    }
    for (final w in value['wires'] as List? ?? []) {
      model.connect(w[0] as String, w[1] as String);
    }
    return model;
  }

  CircuitResult solve() {
    final parent = {for (final pin in pins) pin: pin};
    String root(String pin) {
      if (parent[pin] != pin) parent[pin] = root(parent[pin]!);
      return parent[pin]!;
    }

    for (final wire in wires) {
      parent[root(wire.$1)] = root(wire.$2);
    }
    final fixed = <String, double>{};
    for (final entry in {
      'board:GND': 0.0,
      'board:VCC': supply,
      for (final p in outputs.entries) 'board:${p.key}': p.value ? supply : 0.0,
    }.entries) {
      final node = root(entry.key);
      if (fixed.containsKey(node) &&
          (fixed[node]! - entry.value).abs() > .001) {
        return const CircuitResult(
          {},
          {},
          error: 'Short circuit: wires join outputs at different voltages. Disconnect that wire before running.',
        );
      }
      fixed[node] = entry.value;
    }
    final nodes = pins.map(root).toSet();
    final unknown = nodes.where((n) => !fixed.containsKey(n)).toList();
    final indices = {for (var i = 0; i < unknown.length; i++) unknown[i]: i};
    final diodes = <({String id, String a, String b, double threshold})>[
      for (final p in parts)
        if (p.kind.isDiode)
          (id: p.id, a: '${p.id}:A', b: '${p.id}:B', threshold: p.forwardDrop)
        else if (p.definition != null)
          for (var i = 0; i < p.definition!.branches.length; i++)
            if (p.definition!.branches[i].forwardDrop != null)
              (
                id: '${p.id}/${i + 1}',
                a: '${p.id}:${p.definition!.branches[i].a}',
                b: '${p.id}:${p.definition!.branches[i].b}',
                threshold: p.definition!.branches[i].forwardDrop!,
              ),
    ];
    final ledOn = {for (final d in diodes) d.id: false};
    var voltage = Map<String, double>.of(fixed);
    var converged = false;
    double resistance(CircuitPart p) => switch (p.kind) {
      CircuitPartKind.resistor => p.resistance.clamp(10, 1000000),
      CircuitPartKind.led => ledOn[p.id]! ? 20 : 1e12,
      CircuitPartKind.diode => ledOn[p.id]! ? 1 : 1e12,
      CircuitPartKind.switchContact ||
      CircuitPartKind.pushButton => p.closed ? .1 : 1e12,
      CircuitPartKind.photoresistor ||
      CircuitPartKind.thermistor => p.sensorResistance,
      CircuitPartKind.voltmeter => 1e12,
      CircuitPartKind.ammeter => .01,
      CircuitPartKind.potentiometer => p.resistance.clamp(10, 1000000),
      CircuitPartKind.custom => throw StateError(
        'Custom parts use their own branches.',
      ),
    };
    List<({String id, String a, String b, double r, double drop})> branches() =>
        [
          for (final p in parts)
            if (p.definition != null) ...[
              for (var i = 0; i < p.definition!.branches.length; i++)
                (
                  id: '${p.id}/${i + 1}',
                  a: '${p.id}:${p.definition!.branches[i].a}',
                  b: '${p.id}:${p.definition!.branches[i].b}',
                  r:
                      p.definition!.branches[i].forwardDrop != null &&
                          !ledOn['${p.id}/${i + 1}']!
                      ? 1e12
                      : p.definition!.branches[i].resistance,
                  drop:
                      p.definition!.branches[i].forwardDrop != null &&
                          ledOn['${p.id}/${i + 1}']!
                      ? p.definition!.branches[i].forwardDrop!
                      : 0.0,
                ),
            ] else if (p.kind == CircuitPartKind.potentiometer) ...[
              (
                id: p.id,
                a: '${p.id}:A',
                b: '${p.id}:W',
                r: math.max(1, resistance(p) * p.level.clamp(0, 1)),
                drop: 0.0,
              ),
              (
                id: '${p.id}:lower',
                a: '${p.id}:W',
                b: '${p.id}:B',
                r: math.max(1, resistance(p) * (1 - p.level.clamp(0, 1))),
                drop: 0.0,
              ),
            ] else
              (
                id: p.id,
                a: '${p.id}:A',
                b: '${p.id}:B',
                r: resistance(p),
                drop: p.kind.isDiode && ledOn[p.id]! ? p.forwardDrop : 0.0,
              ),
        ];
    for (var iteration = 0; iteration < 50; iteration++) {
      final matrix = List.generate(
        unknown.length,
        (_) => List.filled(unknown.length + 1, 0.0),
      );
      // Tiny shunt stabilizes disconnected nodes; these are flagged below.
      for (var i = 0; i < unknown.length; i++) {
        matrix[i][i] = 1e-15;
      }
      for (final branch in branches()) {
        final a = root(branch.a), b = root(branch.b);
        final g = 1 / branch.r;
        final drop = branch.drop;
        for (final edge in [(a, b, drop), (b, a, -drop)]) {
          final row = indices[edge.$1];
          if (row == null) continue;
          matrix[row][row] += g;
          final column = indices[edge.$2];
          if (column != null) {
            matrix[row][column] -= g;
          } else {
            matrix[row][unknown.length] += g * fixed[edge.$2]!;
          }
          matrix[row][unknown.length] += g * edge.$3;
        }
      }
      // Gaussian elimination with partial pivoting for this bounded small netlist.
      for (var i = 0; i < unknown.length; i++) {
        var pivot = i;
        for (var j = i + 1; j < unknown.length; j++) {
          if (matrix[j][i].abs() > matrix[pivot][i].abs()) pivot = j;
        }
        final swap = matrix[i];
        matrix[i] = matrix[pivot];
        matrix[pivot] = swap;
        final divisor = matrix[i][i];
        if (divisor.abs() < 1e-20) {
          return const CircuitResult(
            {},
            {},
            error: 'Circuit could not be solved. Check disconnected wiring.',
          );
        }
        for (var k = i; k <= unknown.length; k++) {
          matrix[i][k] /= divisor;
        }
        for (var j = 0; j < unknown.length; j++) {
          if (j == i) continue;
          final factor = matrix[j][i];
          for (var k = i; k <= unknown.length; k++) {
            matrix[j][k] -= factor * matrix[i][k];
          }
        }
      }
      voltage = {
        ...fixed,
        for (var i = 0; i < unknown.length; i++) unknown[i]: matrix[i].last,
      };
      var changed = false;
      for (final diode in diodes) {
        final on =
            voltage[root(diode.a)]! - voltage[root(diode.b)]! >
            (diode.threshold + (ledOn[diode.id]! ? -1e-8 : 1e-8));
        if (on != ledOn[diode.id]) {
          ledOn[diode.id] = on;
          changed = true;
        }
      }
      if (!changed) {
        converged = true;
        break;
      }
    }
    if (!converged) {
      return const CircuitResult(
        {},
        {},
        error: 'Diode model did not converge. Simplify the circuit and check polarity.',
      );
    }
    final anchored = fixed.keys.toSet();
    for (var i = 0; i < pins.length; i++) {
      for (final branch in branches()) {
        if (branch.r >= 1e12) continue;
        final a = root(branch.a), b = root(branch.b);
        if (anchored.contains(a)) anchored.add(b);
        if (anchored.contains(b)) anchored.add(a);
      }
    }
    final floating = pins.where((p) => !anchored.contains(root(p))).toSet();
    return CircuitResult(
      {
        for (final pin in pins)
          if (!floating.contains(pin)) pin: voltage[root(pin)]!,
      },
      {
        for (final branch in branches())
          branch.id: floating.contains(branch.a) || floating.contains(branch.b)
              ? 0
              : (voltage[root(branch.a)]! -
                        voltage[root(branch.b)]! -
                        branch.drop) /
                    branch.r,
      },
      floating: floating,
    );
  }
}

class GpioInstruction {
  const GpioInstruction(this.pin, this.high, this.waitMs);
  final String? pin;
  final bool high;
  final int waitMs;
}

/// Learnable's explicit GPIO teaching language, not a C++ interpreter.
List<GpioInstruction> parseGpioScript(String text) {
  final program = <GpioInstruction>[];
  final lines = text.split('\n');
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i].split('#').first.trim().toUpperCase();
    if (line.isEmpty) continue;
    final set = RegExp(r'^SET\s+(D[23])\s+(HIGH|LOW)$').firstMatch(line);
    final wait = RegExp(r'^WAIT\s+(\d+)$').firstMatch(line);
    if (set != null) {
      program.add(GpioInstruction(set[1], set[2] == 'HIGH', 0));
    } else if (wait != null &&
        int.tryParse(wait[1]!) != null &&
        int.parse(wait[1]!) >= 20 &&
        int.parse(wait[1]!) <= 60000) {
      program.add(GpioInstruction(null, false, int.parse(wait[1]!)));
    } else {
      throw FormatException(
        'Line ${i + 1}: use SET D2 HIGH/LOW, SET D3 HIGH/LOW, or WAIT 20–60000 (ms).',
      );
    }
    if (program.length > 1000) {
      throw const FormatException('Use at most 1,000 instructions.');
    }
  }
  if (!program.any((i) => i.waitMs > 0)) {
    throw const FormatException(
      'Add a WAIT instruction to set the sequence timing.',
    );
  }
  return program;
}

const defaultGpioScript =
    '# Learnable GPIO script · repeats while running\nSET D2 HIGH\nWAIT 500\nSET D2 LOW\nWAIT 500\n';
