import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnable/design_system/adventure_theme.dart';
import 'package:learnable/labs/circuit_lab.dart';
import 'package:learnable/labs/circuit_model.dart';
import 'package:learnable/labs/signal_plot.dart';
import 'package:learnable/preview/studio.dart';

void main() {
  testWidgets(
    'Circuit controls remain usable with large text on a narrow screen',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 740);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final studio = PreviewStudio();
      addTearDown(studio.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAdventureTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child!,
          ),
          home: CircuitLabScreen(studio: studio, courseId: 'electronics'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Run GPIO code'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'Potentiometer wiper, sensor response, diode and meters solve electrically',
    () {
      final model = CircuitModel();
      final pot = model.add(CircuitPartKind.potentiometer)..level = .25;
      model.connect('board:VCC', '${pot.id}:A');
      model.connect('board:GND', '${pot.id}:B');
      expect(model.solve().voltages['${pot.id}:W'], closeTo(3.75, 1e-8));
      final meter = model.add(CircuitPartKind.voltmeter);
      model.connect('${pot.id}:W', '${meter.id}:A');
      model.connect('board:GND', '${meter.id}:B');
      expect(model.solve().voltages['${meter.id}:A'], closeTo(3.75, 1e-7));
      pot.level = .75;
      expect(model.solve().voltages['${meter.id}:A'], closeTo(1.25, 1e-7));
      final ldr = model.add(CircuitPartKind.photoresistor);
      expect(ldr.sensorResistance, closeTo(10000, 1e-9));
      ldr.level = 1000;
      expect(ldr.sensorResistance, lessThan(10000));
      final ntc = model.add(CircuitPartKind.thermistor);
      expect(ntc.sensorResistance, closeTo(10000, 1e-9));
      ntc.level = 50;
      expect(ntc.sensorResistance, lessThan(10000));
      final series = CircuitModel();
      final resistor = series.add(CircuitPartKind.resistor)..resistance = 1000;
      final diode = series.add(CircuitPartKind.diode);
      final ammeter = series.add(CircuitPartKind.ammeter);
      series.connect('board:VCC', '${resistor.id}:A');
      series.connect('${resistor.id}:B', '${diode.id}:A');
      series.connect('${diode.id}:B', '${ammeter.id}:A');
      series.connect('${ammeter.id}:B', 'board:GND');
      expect(series.solve().currents[ammeter.id], closeTo(4.3 / 1001.01, 1e-9));
      final button = series.add(CircuitPartKind.pushButton);
      expect(button.closed, isFalse);
      series.wires.removeLast();
      series.connect('${ammeter.id}:B', '${button.id}:A');
      series.connect('${button.id}:B', 'board:GND');
      expect(series.solve().currents[ammeter.id]!.abs(), lessThan(1e-8));
      button.closed = true;
      expect(series.solve().currents[ammeter.id], closeTo(4.3 / 1001.11, 1e-9));
    },
  );

  testWidgets(
    'Component library adds a controllable three-terminal potentiometer',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final studio = PreviewStudio();
      addTearDown(studio.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAdventureTheme(),
          home: CircuitLabScreen(studio: studio, courseId: 'electronics'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add component · 10'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Potentiometer'));
      await tester.tap(find.text('Potentiometer'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pin-P3:W')), findsOneWidget);
      final slider = find.byKey(const ValueKey('potentiometer-level'));
      await tester.ensureVisible(slider);
      tester.widget<Slider>(slider).onChanged!(.25);
      await tester.pump();
      final stored = CircuitModel.fromJson(
        studio.labFor('electronics').circuit,
      );
      expect(stored.parts.last.level, .25);
      expect(tester.takeException(), isNull);
    },
  );

  test('LED current follows the actual circuit and board voltage', () {
    final model = CircuitModel.example();
    var result = model.solve();
    expect(result.error, isNull);
    expect(result.currents['R1'], closeTo(3 / 350, 1e-9));
    expect(result.currents['L2'], closeTo(result.currents['R1']!, 1e-9));
    expect(result.voltages['L2:A'], closeTo(2 + 3 / 350 * 20, 1e-9));
    model.board = 'ESP32';
    result = model.solve();
    expect(result.currents['L2'], closeTo(1.3 / 350, 1e-9));
    model.outputs['D2'] = false;
    expect(model.solve().currents['L2'], closeTo(0, 1e-9));
  });

  test('Series and parallel resistors satisfy Ohm’s law', () {
    final model = CircuitModel()
      ..parts.addAll([
        CircuitPart('R1', CircuitPartKind.resistor, 0, 0, resistance: 1000),
        CircuitPart('R2', CircuitPartKind.resistor, 0, 0, resistance: 1000),
      ]);
    model.connect('board:VCC', 'R1:A');
    model.connect('R1:B', 'R2:A');
    model.connect('R2:B', 'board:GND');
    expect(model.solve().currents['R1'], closeTo(.0025, 1e-9));
    expect(model.solve().voltages['R1:B'], closeTo(2.5, 1e-9));
    model.wires.clear();
    for (final part in model.parts) {
      model.connect('board:VCC', '${part.id}:A');
      model.connect('board:GND', '${part.id}:B');
    }
    expect(
      model.solve().currents.values.reduce((a, b) => a + b),
      closeTo(.01, 1e-9),
    );
  });

  test(
    'Open switches, reverse LEDs, floating pins and shorts are distinguished',
    () {
      final model = CircuitModel.example();
      model.wires.removeLast();
      model.parts.add(
        CircuitPart('S3', CircuitPartKind.switchContact, 0, 0, closed: false),
      );
      model.connect('L2:B', 'S3:A');
      model.connect('S3:B', 'board:GND');
      expect(model.solve().currents['L2']!.abs(), lessThan(1e-8));
      model.parts.last.closed = true;
      expect(model.solve().currents['L2'], closeTo(3 / 350.1, 1e-9));
      model.wires.clear();
      model.connect('board:VCC', 'L2:B');
      model.connect('board:GND', 'L2:A');
      expect(model.solve().currents['L2']!.abs(), lessThan(1e-8));
      expect(model.solve().floating, contains('R1:A'));
      model.connect('board:GND', 'board:VCC');
      expect(model.solve().error, contains('Short circuit'));
      expect(model.solve().currents, isEmpty);
    },
  );

  test(
    'Circuit reload preserves topology and removing parts removes their wires',
    () {
      final model = CircuitModel.example();
      final restored = CircuitModel.fromJson(
        jsonDecode(jsonEncode(model.toJson())) as Map<String, dynamic>,
      );
      expect(restored.solve().currents['L2'], closeTo(3 / 350, 1e-9));
      restored.remove('L2');
      expect(restored.wires, [('board:D2', 'R1:A')]);
      expect(restored.solve().error, isNull);
    },
  );

  test('GPIO program rejects unsupported firmware and unbounded loops', () {
    final program = parseGpioScript(defaultGpioScript);
    expect(program, hasLength(4));
    expect(program.first.pin, 'D2');
    expect(program[1].waitMs, 500);
    for (final invalid in [
      'SET D2 HIGH',
      'WAIT 0',
      'WAIT 99999999999999999999999999999',
      'SET D9 HIGH\nWAIT 100',
      'digitalWrite(2, HIGH);',
    ]) {
      expect(() => parseGpioScript(invalid), throwsFormatException);
    }
  });

  for (final size in [const Size(390, 844), const Size(1440, 900)]) {
    testWidgets(
      'Learner GPIO code drives the built-in circuit and trace at $size',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final studio = PreviewStudio();
        addTearDown(studio.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: buildAdventureTheme(),
            home: CircuitLabScreen(studio: studio, courseId: 'electronics'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('8.57 mA'), findsOneWidget);
        final editor = find.byKey(const ValueKey('gpio-code'));
        await tester.ensureVisible(editor);
        await tester.enterText(
          editor,
          'SET D2 HIGH\nWAIT 100\nSET D2 LOW\nWAIT 100',
        );
        await tester.pump();
        await tester.ensureVisible(find.text('Run GPIO code'));
        await tester.tap(find.text('Run GPIO code'));
        await tester.pump(const Duration(milliseconds: 120));
        expect(find.text('0.00 mA'), findsOneWidget);
        final samples = tester
            .widget<SignalPlot>(find.byType(SignalPlot))
            .samples;
        expect(samples.first.dy, greaterThan(2));
        expect(samples.last.dy, closeTo(0, 1e-8));
        await tester.tap(find.text('Stop sequence'));
        await tester.pumpAndSettle();
        expect(
          studio.labFor('electronics').files['sequence.gpio'],
          contains('WAIT 100'),
        );
        expect(studio.labFor('electronics').circuit['wires'], hasLength(3));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Wiring pins detects a supply short and allows disconnecting it',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final studio = PreviewStudio();
      addTearDown(studio.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAdventureTheme(),
          home: CircuitLabScreen(studio: studio, courseId: 'electronics'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pin-board:VCC')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('pin-board:GND')));
      await tester.pump();
      expect(find.textContaining('Short circuit:'), findsOneWidget);
      await tester.ensureVisible(find.text('Wires · 4'));
      await tester.tap(find.text('Wires · 4'));
      await tester.pumpAndSettle();
      final remove = find.byTooltip('Disconnect board:VCC to board:GND');
      await tester.ensureVisible(remove);
      await tester.tap(remove);
      await tester.pumpAndSettle();
      expect(find.textContaining('Short circuit:'), findsNothing);
      expect(find.text('8.57 mA'), findsOneWidget);
    },
  );
}
