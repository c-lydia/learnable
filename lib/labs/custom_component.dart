/// A user-authored DC component. Definitions are immutable; placed instances
/// keep their own definition when the library version changes.
class CustomComponentDefinition {
  CustomComponentDefinition._(this.name, this.pins, this.source, this.branches);
  final String name, source;
  final List<String> pins;
  final List<ComponentBranch> branches;

  factory CustomComponentDefinition.create({
    required String name,
    required List<String> pins,
    required String source,
  }) {
    name = name.trim();
    if (name.isEmpty || name.length > 40) {
      throw const FormatException(
        'Give your component a name of 1–40 characters.',
      );
    }
    pins = pins.map((p) => p.trim()).toList();
    if (pins.length < 2 ||
        pins.length > 8 ||
        pins.toSet().length != pins.length ||
        pins.any((p) => !RegExp(r'^[A-Za-z][A-Za-z0-9_]{0,7}$').hasMatch(p))) {
      throw const FormatException(
        'Use 2–8 unique pins, each starting with a letter and containing up to 8 letters, numbers, or underscores.',
      );
    }
    if (source.length > 6000) {
      throw const FormatException('Keep the model under 6,000 characters.');
    }
    final branches = <ComponentBranch>[];
    final lines = source.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].split('#').first.trim();
      if (line.isEmpty) continue;
      final fields = line.split(RegExp(r'\s+'));
      final isDiode = fields.first.toUpperCase() == 'D';
      if ((!isDiode && fields.first.toUpperCase() != 'R') ||
          fields.length != (isDiode ? 5 : 4)) {
        throw FormatException(
          'Line ${i + 1}: use R pin pin ohms or D anode cathode volts ohms.',
        );
      }
      if (!pins.contains(fields[1]) ||
          !pins.contains(fields[2]) ||
          fields[1] == fields[2]) {
        throw FormatException(
          'Line ${i + 1}: connect two different pins from your pin list.',
        );
      }
      final r = double.tryParse(fields.last);
      final drop = isDiode ? double.tryParse(fields[3]) : null;
      if (r == null ||
          !r.isFinite ||
          r < .01 ||
          r > 1e9 ||
          (isDiode &&
              (drop == null || !drop.isFinite || drop < 0 || drop > 20))) {
        throw FormatException(
          'Line ${i + 1}: resistance must be 0.01–1e9 Ω; diode drop must be 0–20 V.',
        );
      }
      branches.add(ComponentBranch(fields[1], fields[2], r, drop));
    }
    if (branches.isEmpty || branches.length > 16) {
      throw const FormatException('Define 1–16 resistor or diode branches.');
    }
    if (pins.any((p) => !branches.any((b) => b.a == p || b.b == p))) {
      throw const FormatException(
        'Every pin must appear in at least one branch.',
      );
    }
    return CustomComponentDefinition._(
      name,
      List.unmodifiable(pins),
      source.trim(),
      List.unmodifiable(branches),
    );
  }

  Map<String, dynamic> toJson() => {
    'version': 1,
    'name': name,
    'pins': pins,
    'model': source,
  };
  factory CustomComponentDefinition.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1 ||
        json['name'] is! String ||
        json['pins'] is! List ||
        json['model'] is! String ||
        (json['pins'] as List).any((p) => p is! String)) {
      throw const FormatException(
        'Expected a version 1 component with name, pins, and model fields.',
      );
    }
    return CustomComponentDefinition.create(
      name: json['name'] as String,
      pins: List<String>.from(json['pins'] as List),
      source: json['model'] as String,
    );
  }
}

class ComponentBranch {
  const ComponentBranch(this.a, this.b, this.resistance, this.forwardDrop);
  final String a, b;
  final double resistance;
  final double? forwardDrop;
}

const customComponentExample = 'R IN OUT 1000\nR OUT GND 1000';
