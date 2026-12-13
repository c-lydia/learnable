import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnable/design_system/adventure_theme.dart';
import 'package:learnable/labs/circuit_lab.dart';
import 'package:learnable/labs/circuit_model.dart';
import 'package:learnable/labs/component_library.dart';
import 'package:learnable/labs/custom_component.dart';
import 'package:learnable/preview/studio.dart';

CustomComponentDefinition divider([String name = 'My divider']) =>
    CustomComponentDefinition.create(
      name: name,
      pins: ['IN', 'OUT', 'GND'],
      source: customComponentExample,
    );

void main() {
  test('Custom network solves, reloads, and connects arbitrary named pins', () {
    final circuit = CircuitModel();
    final part = circuit.addCustom(divider());
    circuit.connect('board:VCC', '${part.id}:IN');
    circuit.connect('board:GND', '${part.id}:GND');
    expect(circuit.pins, contains('${part.id}:OUT'));
    final result = circuit.solve();
    expect(result.error, isNull);
    expect(result.voltages['${part.id}:OUT'], closeTo(2.5, 1e-8));
    expect(result.currents['${part.id}/1'], closeTo(.0025, 1e-8));
    final restored = CircuitModel.fromJson(
      jsonDecode(jsonEncode(circuit.toJson())) as Map<String, dynamic>,
    );
    expect(restored.parts.single.label, 'My divider');
    expect(restored.solve().voltages['${part.id}:OUT'], closeTo(2.5, 1e-8));
    restored.remove(part.id);
    expect(restored.wires, isEmpty);
  });

  test('Custom diode model participates in the nonlinear solver', () {
    final definition = CustomComponentDefinition.create(
      name: 'Indicator module',
      pins: ['IN', 'LED', 'GND'],
      source: 'R IN LED 330\nD LED GND 2 20',
    );
    final circuit = CircuitModel();
    final part = circuit.addCustom(definition);
    circuit.connect('board:VCC', '${part.id}:IN');
    circuit.connect('board:GND', '${part.id}:GND');
    expect(circuit.solve().error, isNull);
    expect(circuit.solve().currents['${part.id}/2'], closeTo(3 / 350, 1e-8));
    circuit.outputs['D2'] = false;
    circuit.wires.clear();
    circuit.connect('board:VCC', '${part.id}:GND');
    circuit.connect('board:GND', '${part.id}:IN');
    expect(circuit.solve().currents['${part.id}/2']!.abs(), lessThan(1e-8));
  });

  test(
    'Validation rejects undefined pins, invalid values, and unsupported models',
    () {
      for (final source in [
        'R IN MISSING 1000',
        'R IN OUT NaN\nR OUT GND 1000',
        'R IN OUT 0\nR OUT GND 1000',
        'D IN OUT -1 10\nR OUT GND 1000',
        'R IN IN 1000',
        'C IN OUT 0.001',
        'R IN OUT 1000',
        '',
      ]) {
        expect(
          () => CustomComponentDefinition.create(
            name: 'Mine',
            pins: ['IN', 'OUT', 'GND'],
            source: source,
          ),
          throwsFormatException,
        );
      }
      expect(
        () => CustomComponentDefinition.create(
          name: 'Mine',
          pins: ['A', 'A'],
          source: 'R A A 1000',
        ),
        throwsFormatException,
      );
      expect(
        () => CustomComponentDefinition.create(
          name: '',
          pins: ['A', 'B'],
          source: 'R A B 1000',
        ),
        throwsFormatException,
      );
      expect(
        () => CustomComponentDefinition.fromJson({'version': 99}),
        throwsFormatException,
      );
      expect(
        () => CustomComponentDefinition.fromJson({
          'version': 1,
          'name': 'Wrong pins',
          'pins': [2, 3],
          'model': 'R A B 1000',
        }),
        throwsFormatException,
      );
    },
  );

  test(
    'Library edits and deletion preserve placed copies across profile reloads',
    () {
      final studio = PreviewStudio();
      addTearDown(studio.dispose);
      final original = divider();
      final id = studio.saveCustomComponent(original);
      final circuit = CircuitModel()..addCustom(original);
      studio.labFor('electronics').circuit = circuit.toJson();
      studio.saveCustomComponent(divider('Revised divider'), id: id);
      final restored = PreviewStudio(
        initial:
            jsonDecode(jsonEncode(studio.toJson())) as Map<String, dynamic>,
      );
      addTearDown(restored.dispose);
      expect(restored.customComponents[id]!.name, 'Revised divider');
      expect(
        CircuitModel.fromJson(restored.labFor('electronics').circuit)
            .parts
            .single
            .label,
        'My divider',
      );
      restored.removeCustomComponent(id);
      expect(restored.customComponents, isEmpty);
      expect(
        CircuitModel.fromJson(restored.labFor('electronics').circuit)
            .parts
            .single
            .definition,
        isNotNull,
      );
      final bad = PreviewStudio(
        initial: {
          ...studio.toJson(),
          'customComponents': {
            'bad': {'version': 999},
            'good': original.toJson(),
          },
        },
      );
      addTearDown(bad.dispose);
      expect(bad.customComponents.keys, ['good']);
      expect(bad.labFor('electronics').circuit, isNotEmpty);
    },
  );

  for (final size in [const Size(390, 844), const Size(1440, 900)]) {
    testWidgets(
      'Learner creates, places, wires and reuses a custom component at $size',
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
        Future<void> tap(Finder finder) async {
          await tester.ensureVisible(finder);
          await tester.tap(finder);
          await tester.pumpAndSettle();
        }

        await tap(find.text('Add component · 10'));
        await tap(find.text('Create component'));
        await tester.enterText(
          find.byKey(const ValueKey('custom-name')),
          'My sensor divider',
        );
        await tap(find.text('Save component'));
        expect(studio.customComponents.values.single.name, 'My sensor divider');
        expect(find.byKey(const ValueKey('pin-C3:OUT')), findsOneWidget);
        expect(find.text('Add component · 11'), findsOneWidget);
        await tap(find.byKey(const ValueKey('pin-board:VCC')));
        await tap(find.byKey(const ValueKey('pin-C3:IN')));
        await tap(find.byKey(const ValueKey('pin-board:GND')));
        await tap(find.byKey(const ValueKey('pin-C3:GND')));
        final saved = CircuitModel.fromJson(
          studio.labFor('electronics').circuit,
        );
        expect(saved.solve().voltages['C3:OUT'], closeTo(2.5, 1e-8));
        await tap(find.text('Add component · 11'));
        await tap(find.text('Place My sensor divider'));
        expect(find.byKey(const ValueKey('pin-C4:OUT')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Editor validation disables saving and importing requires a valid definition',
    (tester) async {
      final studio = PreviewStudio();
      addTearDown(studio.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAdventureTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => ComponentLibraryDialog(
                    studio: studio,
                    describe: (kind) => kind.label,
                  ),
                ),
                child: const Text('Library'),
              ),
            ),
          ),
        ),
      );
      Future<void> tap(String text) async {
        final f = find.text(text);
        await tester.ensureVisible(f);
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tap('Library');
      await tap('Import JSON');
      await tester.enterText(
        find.byKey(const ValueKey('custom-import')),
        '{"version":99}',
      );
      await tap('Review component');
      expect(find.textContaining('Expected a version 1'), findsOneWidget);
      expect(studio.customComponents, isEmpty);
      await tester.enterText(
        find.byKey(const ValueKey('custom-import')),
        jsonEncode(divider('Imported divider').toJson()),
      );
      await tap('Review component');
      expect(find.byType(CustomComponentEditor), findsOneWidget);
      final source = find.byKey(const ValueKey('custom-model'));
      await tester.ensureVisible(source);
      await tester.enterText(source, 'R IN unknown 1000');
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Save component'),
            )
            .onPressed,
        isNull,
      );
      await tester.enterText(source, customComponentExample);
      await tester.pump();
      await tap('Save component');
      expect(studio.customComponents.values.single.name, 'Imported divider');
      expect(tester.takeException(), isNull);
    },
  );
}
