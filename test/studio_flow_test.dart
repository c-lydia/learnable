import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnable/main.dart';
import 'package:learnable/design_system/adventure_theme.dart';
import 'package:learnable/identity/app_session.dart';
import 'package:learnable/identity/preview_api.dart';
import 'package:learnable/preview/profile_screens.dart';
import 'package:learnable/preview/studio.dart';
import 'package:learnable/preview/workshop_screens.dart';

void main() {
  for (final size in [const Size(390, 844), const Size(1440, 900)]) {
    testWidgets('Enroll, edit, run, submit, and showcase at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const LearnableApp(preview: true));
      Future<void> tap(String text) async {
        final target = find.text(text).last;
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tap('Library');
      await tap('Enroll in preview course');
      expect(find.text('Enrolled · Motor Control Basics v1'), findsOneWidget);
      await tap('Open your projects');
      await tap('Create project');
      await tester.enterText(find.byType(TextField), 'Wind engine');
      await tap('Create project');
      expect(find.byType(WorkspaceScreen), findsOneWidget);
      final editor = find.byKey(const ValueKey('code-editor'));
      await tester.ensureVisible(editor);
      await tester.enterText(editor, '$starterCode\n// My first experiment');
      await tap('Save');
      expect(find.text('Saved · revision 2'), findsOneWidget);
      await tap('Run');
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Practice run · Completed'), findsOneWidget);
      await tap('Submit');
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Demo assessment passed · 92 / 100'), findsOneWidget);
      await tap('Portfolio preview');
      await tap('Add to preview portfolio');
      await tap('View');
      expect(find.text('Wind engine'), findsOneWidget);
      await tap('View showcase');
      expect(find.textContaining('// My first experiment'), findsOneWidget);
      expect(find.text('README.md'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap('Remove from preview');
      expect(find.text('Your beacon is waiting.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'Preferences and staff screens fit narrow screens with large text',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 700);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final session = AppSession(api: PreviewLearningApi(), preview: true);
      addTearDown(session.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAdventureTheme(),
          builder: (_, child) => MediaQuery(
            data: const MediaQueryData(
              textScaler: TextScaler.linear(2),
              disableAnimations: true,
            ),
            child: child!,
          ),
          home: SettingsScreen(session: session),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Reduce motion'));
      await tester.tap(find.text('Reduce motion'));
      await tester.pumpAndSettle();
      expect(session.studio.reduceMotion, isTrue);
      await tester.ensureVisible(find.text('Content studio'));
      await tester.tap(find.text('Content studio'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Visible in preview Library'));
      await tester.tap(find.text('Visible in preview Library'));
      await tester.ensureVisible(find.text('Save course preview'));
      await tester.tap(find.text('Save course preview'));
      await tester.pumpAndSettle();
      expect(session.studio.coursePublished, isFalse);
      expect(tester.takeException(), isNull);
    },
  );
}
