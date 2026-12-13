import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnable/learning_journey.dart';
import 'package:learnable/main.dart';
import 'package:learnable/world_map_painter.dart';

void main() {
  for (final size in [
    const Size(390, 844),
    const Size(844, 390),
    const Size(1440, 900),
  ]) {
    testWidgets(
      'Library, map, and Journal share practice completion at $size',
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

        await tester.tapAt(WorldMapPainter.libraryCenter(size));
        await tester.pumpAndSettle();
        expect(find.byType(LibraryScreen), findsOneWidget);
        await tapText('Begin introduction');
        await tapText('The motor driver');
        await tapText('Complete lesson');
        expect(find.byType(LibraryScreen), findsOneWidget);
        expect(
          find.text('Introduction completed · This session'),
          findsOneWidget,
        );
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text('Workshop ✓'), findsOneWidget);

        await tester.tapAt(WorldMapPainter.observatoryCenter(size));
        await tester.pumpAndSettle();
        expect(find.byType(QuestJournalScreen), findsOneWidget);
        expect(
          find.text('1 of 1 available practice checkpoints'),
          findsOneWidget,
        );
        expect(find.text('Ready to create'), findsOneWidget);
        expect(find.text('Open portfolio'), findsOneWidget);
        expect(find.text('Planned'), findsNothing);
        await tapText('Review introduction');
        await tapText('Back to your journey');
        expect(
          find.text('1 of 1 available practice checkpoints'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Navigation works at narrow width with large text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 700);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(const LearnableApp(preview: true));
    expect(tester.takeException(), isNull);

    final libraryNav = find.widgetWithText(TextButton, 'Library');
    await tester.ensureVisible(libraryNav);
    await tester.tap(libraryNav);
    await tester.pumpAndSettle();
    expect(find.byType(LibraryScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pageBack();
    await tester.pumpAndSettle();

    final journalNav = find.widgetWithText(TextButton, 'Quest journal');
    await tester.ensureVisible(journalNav);
    await tester.tap(journalNav);
    await tester.pumpAndSettle();
    expect(find.byType(QuestJournalScreen), findsOneWidget);
    expect(find.text('0 of 1 available practice checkpoints'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
