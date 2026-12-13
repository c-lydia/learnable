import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnable/motor_demo.dart';

void main() {
  Future<void> showDemo(
    WidgetTester tester, {
    bool reduceMotion = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MediaQuery(
            data: MediaQueryData(disableAnimations: reduceMotion),
            child: const SingleChildScrollView(child: MotorDemo()),
          ),
        ),
      ),
    );
  }

  double rotation(WidgetTester tester) => tester
      .widget<RotationTransition>(find.byKey(const ValueKey('fan-rotation')))
      .turns
      .value;

  testWidgets('Slider starts, accelerates, stops, and resumes the fan', (
    tester,
  ) async {
    await showDemo(tester);
    expect(find.text('Stopped'), findsOneWidget);
    final initial = rotation(tester);
    await tester.pump(const Duration(milliseconds: 100));
    expect(rotation(tester), initial);

    final slider = find.byType(Slider);
    await tester.ensureVisible(slider);
    final bounds = tester.getRect(slider);
    await tester.tapAt(bounds.center);
    await tester.pump();
    expect(find.text('Running · 50% speed'), findsOneWidget);
    final halfSpeedStart = rotation(tester);
    await tester.pump(const Duration(milliseconds: 100));
    final halfSpeedDelta = (rotation(tester) - halfSpeedStart) % 1;
    expect(halfSpeedDelta, closeTo(.0625, .001));

    await tester.tapAt(Offset(bounds.right - 8, bounds.center.dy));
    await tester.pump();
    expect(find.text('Running · 100% speed'), findsOneWidget);
    final fullSpeedStart = rotation(tester);
    await tester.pump(const Duration(milliseconds: 100));
    final fullSpeedDelta = (rotation(tester) - fullSpeedStart) % 1;
    expect(fullSpeedDelta, closeTo(halfSpeedDelta * 2, .001));

    final beforeStop = rotation(tester);
    await tester.tapAt(Offset(bounds.left + 8, bounds.center.dy));
    await tester.pumpAndSettle();
    expect(find.text('Stopped'), findsOneWidget);
    expect(rotation(tester), beforeStop);
    await tester.pump(const Duration(seconds: 1));
    expect(rotation(tester), beforeStop);

    await tester.tapAt(bounds.center);
    await tester.pump();
    expect(rotation(tester), closeTo(beforeStop, .001));
    await tester.pump(const Duration(milliseconds: 100));
    expect(rotation(tester), isNot(beforeStop));

    // Leaving the lesson while the motor runs must dispose its ticker.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Reduced motion keeps the fan still while speed is adjustable', (
    tester,
  ) async {
    await showDemo(tester, reduceMotion: true);
    await tester.ensureVisible(find.byType(Slider));
    await tester.tap(find.byType(Slider));
    await tester.pumpAndSettle();
    expect(find.text('Motion paused · 50% speed'), findsOneWidget);
    expect(rotation(tester), 0);
    await tester.pump(const Duration(seconds: 1));
    expect(rotation(tester), 0);
    expect(tester.takeException(), isNull);
  });
}
