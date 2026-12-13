import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnable/main.dart';
import 'package:learnable/world_map_painter.dart';
import 'package:learnable/workshop_quest.dart';

void main() {
  testWidgets(
    'Map zoom preserves clickable islands and resets after returning',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const LearnableApp(preview: true));
      final viewer = tester.widget<InteractiveViewer>(
        find.byType(InteractiveViewer),
      );
      await tester.tap(find.byTooltip('Zoom in'));
      await tester.pumpAndSettle();
      expect(
        viewer.transformationController!.value.getMaxScaleOnAxis(),
        greaterThan(1),
      );
      await tester.tap(find.byKey(const ValueKey('library-target')));
      await tester.pumpAndSettle();
      expect(find.text('Begin introduction'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Reset map view'));
      await tester.pumpAndSettle();
      expect(viewer.transformationController!.value, Matrix4.identity());
      expect(tester.takeException(), isNull);
    },
  );

  for (final size in [const Size(390, 844), const Size(1440, 900)]) {
    testWidgets('World map paints without errors at $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const LearnableApp(preview: true));
      expect(find.text('The Aether Archipelago'), findsOneWidget);
      final map = find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.painter is WorldMapPainter,
      );
      expect(tester.getSize(map), size);
      expect(tester.takeException(), isNull);
    });
  }

  for (final size in [
    const Size(390, 844),
    const Size(844, 390),
    const Size(1440, 900),
  ]) {
    testWidgets('Workshop quest and lesson navigation work at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const LearnableApp(preview: true));

      // Tap the painted workshop, rather than an unrelated navigation button.
      await tester.tapAt(WorldMapPainter.workshopCenter(size));
      await tester.pumpAndSettle();
      expect(find.byType(WorkshopQuestDialog), findsOneWidget);
      expect(
        find.text('Learn how to control your first motor.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('Close quest'));
      await tester.pumpAndSettle();
      expect(find.byType(WorkshopQuestDialog), findsNothing);

      await tester.tapAt(WorldMapPainter.workshopCenter(size));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Start lesson'));
      await tester.tap(find.text('Start lesson'));
      await tester.pumpAndSettle();
      expect(find.byType(MotorBasicsLesson), findsOneWidget);
      expect(find.byType(WorkshopQuestDialog), findsNothing);
      expect(find.text('From code to motion'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text('Return to map'));
      await tester.tap(find.text('Return to map'));
      await tester.pumpAndSettle();
      expect(find.text('The Aether Archipelago'), findsOneWidget);
      expect(find.byType(MotorBasicsLesson), findsNothing);
      expect(find.text('Workshop ✓'), findsNothing);

      // Returning from the lesson leaves the workshop usable.
      await tester.tapAt(WorldMapPainter.workshopCenter(size));
      await tester.pumpAndSettle();
      expect(find.byType(WorkshopQuestDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final size in [const Size(390, 844), const Size(1440, 900)]) {
    testWidgets(
      'Checkpoint gates completion and preserves it on review at $size',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(const LearnableApp(preview: true));

        Future<void> tapText(String text) async {
          await tester.ensureVisible(find.text(text));
          await tester.tap(find.text(text));
          await tester.pumpAndSettle();
        }

        final completeButton = find.widgetWithText(
          FilledButton,
          'Complete lesson',
        );
        await tester.tapAt(WorldMapPainter.workshopCenter(size));
        await tester.pumpAndSettle();
        await tapText('Start lesson');
        expect(tester.widget<FilledButton>(completeButton).onPressed, isNull);

        await tapText('The program');
        expect(find.textContaining('The program describes'), findsOneWidget);
        expect(tester.widget<FilledButton>(completeButton).onPressed, isNull);
        await tapText('The motor driver');
        expect(find.textContaining('Correct!'), findsOneWidget);
        expect(
          tester.widget<FilledButton>(completeButton).onPressed,
          isNotNull,
        );

        // Changing the selection must invalidate a previously correct answer.
        await tapText('The controller');
        expect(find.textContaining('Correct!'), findsNothing);
        expect(tester.widget<FilledButton>(completeButton).onPressed, isNull);
        await tapText('The motor driver');
        await tapText('Complete lesson');
        expect(find.text('Workshop ✓'), findsOneWidget);
        expect(find.byType(MotorBasicsLesson), findsNothing);

        await tester.tapAt(WorldMapPainter.workshopCenter(size));
        await tester.pumpAndSettle();
        expect(find.text('✓ Lesson completed'), findsOneWidget);
        await tapText('Review lesson');
        await tapText('Return to map');
        expect(find.text('Workshop ✓'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
