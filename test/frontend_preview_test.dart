import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnable/identity/preview_api.dart';
import 'package:learnable/main.dart';

void main() {
  test(
    'Preview restores local progress without an identity provider',
    () async {
      String? stored;
      PreviewLearningApi create() => PreviewLearningApi(
        read: () => stored,
        write: (value) => stored = value,
        persistent: true,
      );
      final first = create();
      expect(await first.restore(), isNull);
      first.travelerName = 'Lydia';
      await first.signIn();
      await first.saveIntro('');
      final restarted = create();
      final restored = await restarted.restore();
      expect(restored!.name, 'Lydia');
      expect(restored.introCompleted, isTrue);
      expect(restarted.isPreview, isTrue);
      expect(restarted.savedProgressLabel, 'Saved on this browser');
      await restarted.signOut('');
      expect(await create().restore(), isNull);
    },
  );

  test('Malformed preview storage returns to welcome safely', () async {
    final api = PreviewLearningApi(read: () => '{invalid', write: (_) {});
    expect(await api.restore(), isNull);
  });

  for (final size in [const Size(390, 844), const Size(1440, 900)]) {
    testWidgets('Frontend preview entry and profile work at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      String? stored;
      final api = PreviewLearningApi(
        read: () => stored,
        write: (value) => stored = value,
        persistent: true,
      );
      await tester.pumpWidget(LearnableApp(api: api));
      await tester.pumpAndSettle();
      expect(find.text('FRONTEND PREVIEW'), findsOneWidget);
      expect(find.text('Sign in'), findsNothing);
      await tester.enterText(find.byType(TextFormField), 'Lydia');
      await tester.ensureVisible(find.text('Enter preview'));
      await tester.tap(find.text('Enter preview'));
      await tester.pumpAndSettle();
      expect(find.text('The Aether Archipelago'), findsOneWidget);
      await tester.ensureVisible(find.byTooltip('Preview profile'));
      await tester.tap(find.byTooltip('Preview profile'));
      await tester.pumpAndSettle();
      expect(find.text('Lydia'), findsOneWidget);
      expect(find.text('Your local preview profile'), findsOneWidget);
      await tester.tap(find.text('Leave preview'));
      await tester.pumpAndSettle();
      expect(find.text('Enter preview'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
