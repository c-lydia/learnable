import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:learnable/preview/studio.dart';

void main() {
  test(
    'Snapshots and selected portfolio files remain fixed after draft edits',
    () {
      final studio = PreviewStudio()..enroll();
      addTearDown(studio.dispose);
      final project = studio.createProject('Wind engine');
      final source = studio.snapshot(project);
      studio.edit(project, 'controller.cpp', 'new code');
      expect(project.dirty, isTrue);
      studio.save(project);
      expect(source.files['controller.cpp'], starterCode);
      expect(project.revision, 2);
      expect(
        () => source.files['controller.cpp'] = 'overwrite',
        throwsUnsupportedError,
      );
      final entry = studio.publish(
        project,
        source,
        'Wind engine',
        'An experiment',
        ['controller.cpp'],
      );
      expect(entry.files, ['controller.cpp']);
      expect(
        () => studio.publish(project, source, '', '', ['secret.txt']),
        throwsStateError,
      );
      final restored = PreviewStudio(
        initial:
            jsonDecode(jsonEncode(studio.toJson())) as Map<String, dynamic>,
      );
      addTearDown(restored.dispose);
      expect(restored.projects.single.savedFiles['controller.cpp'], 'new code');
      expect(
        restored.projects.single.snapshots.single.files['controller.cpp'],
        starterCode,
      );
      expect(restored.portfolio.single.files, ['controller.cpp']);
      restored.unpublish(restored.portfolio.single);
      expect(restored.portfolio, isEmpty);
      expect(restored.projects.single.snapshots, hasLength(1));
    },
  );

  testWidgets('Cancellation, error paths, and once-only assessment reward', (
    tester,
  ) async {
    final studio = PreviewStudio(
      phaseDuration: const Duration(milliseconds: 20),
    )..enroll();
    addTearDown(studio.dispose);
    final project = studio.createProject('Test');
    final cancelled = studio.start(
      project,
      assessment: true,
      outcome: PreviewOutcome.success,
    );
    studio.cancel(cancelled);
    await tester.pump(const Duration(milliseconds: 100));
    expect(cancelled.status, RunStatus.cancelled);
    expect(studio.demoXp, 0);
    for (final outcome in PreviewOutcome.values) {
      final run = studio.start(project, assessment: true, outcome: outcome);
      expect(
        () => studio.start(project, assessment: false, outcome: outcome),
        throwsStateError,
      );
      await tester.pump(const Duration(milliseconds: 20));
      expect(run.status, RunStatus.running);
      await tester.pump(const Duration(milliseconds: 20));
      expect(run.active, isFalse);
      expect(run.passed, outcome == PreviewOutcome.success);
      expect(run.status, switch (outcome) {
        PreviewOutcome.compileError => RunStatus.failed,
        PreviewOutcome.timeout => RunStatus.timedOut,
        _ => RunStatus.succeeded,
      });
    }
    expect(studio.demoXp, 100);
    studio.start(project, assessment: true, outcome: PreviewOutcome.success);
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 20));
    expect(studio.demoXp, 100);
  });

  test(
    'Reload cancels interrupted runs and rejects dangling showcase references',
    () {
      final studio = PreviewStudio()..enroll();
      addTearDown(studio.dispose);
      final project = studio.createProject('Test');
      studio.start(project, assessment: false, outcome: PreviewOutcome.success);
      final json =
          jsonDecode(jsonEncode(studio.toJson())) as Map<String, dynamic>;
      final restored = PreviewStudio(initial: json);
      addTearDown(restored.dispose);
      expect(restored.runs.single.interrupted, isTrue);
      expect(restored.runs.single.status, RunStatus.cancelled);
      (json['runs'] as List).first['snapshotId'] = 'missing';
      final cleaned = PreviewStudio(initial: json);
      addTearDown(cleaned.dispose);
      expect(cleaned.runs, isEmpty);
    },
  );
}
