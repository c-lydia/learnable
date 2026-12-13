import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnable/design_system/adventure_theme.dart';
import 'package:learnable/labs/circuit_experiment.dart';
import 'package:learnable/labs/circuit_lab.dart';
import 'package:learnable/labs/data_plot_panel.dart';
import 'package:learnable/labs/lab_catalog.dart';
import 'package:learnable/labs/practice_workspace.dart';
import 'package:learnable/labs/signal_plot.dart';
import 'package:learnable/learning/catalog_screens.dart';
import 'package:learnable/learning/course_catalog.dart';
import 'package:learnable/preview/studio.dart';
import 'package:learnable/robotics/robot_lab.dart';
import 'package:learnable/robotics/robot_model.dart';

void main() {
  test(
    'Every requested subject has an introductory checkpoint and practice',
    () {
      expect(learnableCourses.map((c) => c.id).toSet(), {
        'microcontrollers',
        'electronics',
        'robotics',
        'control-systems',
        'software-engineering',
        'c-cpp',
        'embedded-systems',
        'yolo',
        'gpu-pipeline',
        'flutter',
        'oop',
        'python',
        'ros2',
        'distributed-systems',
        'linux',
        'git',
        'docker',
      });
      expect(learnableCourses, hasLength(17));
      for (final course in learnableCourses) {
        expect(course.correct, inInclusiveRange(0, course.answers.length - 1));
        expect(practices[course.id]!.steps, isNotEmpty);
        expect(starterFiles(course.id), isNotEmpty);
      }
      expect(labKindFor('ros2'), LabKind.ros);
      expect(labKindFor('control-systems'), LabKind.robotics);
      expect(labKindFor('embedded-systems'), LabKind.hardware);
      expect(labKindFor('distributed-systems'), LabKind.computer);
    },
  );

  test('Course progress, learner files, measurements and robot settings survive reload', () {
    final studio = PreviewStudio();
    addTearDown(studio.dispose);
    studio.completeStarter('robotics');
    expect(studio.starterCompletions, isEmpty);
    studio.enrollCourse('robotics');
    studio.completeStarter('robotics');
    studio.chooseRobot('swerve');
    final draft = studio.labFor('robotics');
    draft.files['controller.py'] = 'my own controller';
    draft.plotCsv = 'time (s),distance (m)\n0,0\n1,0.4';
    draft.robotConfiguration.addAll({
      'task': 'LIO',
      'sensors': ['IMU', 'LiDAR'],
    });
    draft.evidence = 'Observed straight motion and compared the frames.';
    draft.checks.addAll([0, 1, 2]);
    draft.reviewed = true;
    studio.saveLab();
    final restored = PreviewStudio(
      initial: jsonDecode(jsonEncode(studio.toJson())) as Map<String, dynamic>,
    );
    addTearDown(restored.dispose);
    expect(restored.starterCompletions, contains('robotics'));
    expect(restored.robotChoice, 'swerve');
    expect(restored.labFor('robotics').files, draft.files);
    expect(restored.labFor('robotics').plotCsv, draft.plotCsv);
    expect(restored.labFor('robotics').robotConfiguration['task'], 'LIO');
    expect(restored.labFor('robotics').reviewed, isTrue);
    expect(restored.demoXp, 0);
  });

  test('Robot integrates commands, distinguishes sideways motion and stops at boundaries', () {
    final robot = RobotLabModel();
    addTearDown(robot.dispose);
    robot.command(speed: .4, lateral: .6);
    for (var i = 0; i < 20; i++) {
      robot.step(.05);
    }
    expect(robot.x, closeTo(.4, 1e-9));
    expect(robot.y, 0);
    robot.reset();
    robot.command(steering: 1);
    for (var i = 0; i < 20; i++) {
      robot.step(.05);
    }
    expect(robot.heading, closeTo(1, 1e-9));
    expect(robot.x, 0);
    for (final kind in [RobotKind.mecanum, RobotKind.swerve, RobotKind.omni]) {
      robot.choose(kind);
      robot.command(lateral: .4);
      for (var i = 0; i < 20; i++) {
        robot.step(.05);
      }
      expect(robot.y, closeTo(.4, 1e-9));
      expect(robot.x, 0);
    }
    robot.choose(RobotKind.rover);
    robot.command(speed: .8);
    for (var i = 0; i < 400; i++) {
      robot.step(.05);
    }
    expect(robot.blocked, isTrue);
    expect(robot.x, lessThanOrEqualTo(3.5 - RobotLabModel.footprint));
    expect(robot.telemetry, hasLength(300));
    robot.command(speed: -.4);
    robot.step(.05);
    expect(robot.blocked, isFalse);
    robot.reset();
    expect(robot.telemetry, isEmpty);
  });

  test('Arm rotation preserves link lengths and changes tool pose', () {
    final robot = RobotLabModel()..choose(RobotKind.arm);
    addTearDown(robot.dispose);
    final before = robot.armPoints.last;
    robot.joint(yaw: math.pi / 2, lift: 1, bend: .4);
    final points = robot.armPoints;
    expect((points[1] - points[0]).length, closeTo(.9, 1e-9));
    expect((points[2] - points[1]).length, closeTo(.75, 1e-9));
    expect(points.last.x, closeTo(0, 1e-9));
    expect(points.last.y, greaterThan(0));
    expect(points.last.z, greaterThan(before.z));
  });

  test(
    'Plots parse observed values and reject invalid or unordered samples',
    () {
      final data = PlotData.parse(
        'time (s),voltage (V)\n0,0\n0.1,3.16\n0.2,4.32',
      );
      expect(data.samples.last, const Offset(.2, 4.32));
      expect(data.xLabel, 'time (s)');
      expect(PlotData.parse('0,-2\n1,-1').samples.first.dy, -2);
      for (final source in [
        '0,1\n0,2',
        '1,2\n0,1',
        '0,NaN',
        '0,Infinity',
        '0,1,2',
        '0,1\ninvalid,2',
      ]) {
        expect(() => PlotData.parse(source), throwsFormatException);
      }
    },
  );

  testWidgets('Circuit sliders recalculate response and initial current', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAdventureTheme(),
        home: const Scaffold(
          body: SingleChildScrollView(child: CircuitExperiment()),
        ),
      ),
    );
    var graph = tester.widget<SignalPlot>(find.byType(SignalPlot));
    expect(graph.samples.first, Offset.zero);
    expect(graph.samples.last.dx, closeTo(.5, 1e-9));
    expect(graph.samples[20].dy, closeTo(5 * (1 - math.exp(-1)), 1e-9));
    tester
        .widget<Slider>(find.byKey(const ValueKey('circuit-Resistance')))
        .onChanged!(2000);
    await tester.pump();
    graph = tester.widget<SignalPlot>(find.byType(SignalPlot));
    expect(graph.samples.last.dx, closeTo(1, 1e-9));
    expect(find.textContaining('Initial current: 2.50 mA'), findsOneWidget);
    tester
        .widget<Slider>(find.byKey(const ValueKey('circuit-Supply')))
        .onChanged!(0);
    await tester.pump();
    expect(
      tester
          .widget<SignalPlot>(find.byType(SignalPlot))
          .samples
          .every((p) => p.dy == 0),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  for (final size in [const Size(390, 844), const Size(1440, 900)]) {
    testWidgets('Robot selection and stepping work at $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final studio = PreviewStudio();
      addTearDown(studio.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAdventureTheme(),
          home: RobotLabScreen(studio: studio),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Step 50 ms'));
      await tester.tap(find.text('Step 50 ms'));
      await tester.pump();
      expect(find.text('Elapsed: 0.05 s'), findsOneWidget);
      final chooser = find.byType(DropdownButtonFormField<RobotKind>);
      await tester.ensureVisible(chooser);
      await tester.tap(chooser);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mecanum').last);
      await tester.pumpAndSettle();
      expect(studio.robotChoice, 'mecanum');
      expect(find.byKey(const ValueKey('Sideways speed')), findsOneWidget);
      await tester.ensureVisible(chooser);
      await tester.tap(chooser);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Robot arm').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('Tool position'), findsOneWidget);
      expect(find.text('Run robot'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'Hardware drafting, measurement plots and self-review preserve learner work',
    (tester) async {
      final studio = PreviewStudio();
      addTearDown(studio.dispose);
      final course = learnableCourses.firstWhere((c) => c.id == 'electronics');
      final draft = studio.labFor(course.id);
      draft.files['diagram.json'] = 'my existing wiring';
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAdventureTheme(),
          home: PracticeWorkspace(course: course, studio: studio),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tap(find.text('Open circuit simulator'));
      expect(find.byType(CircuitLabScreen), findsOneWidget);
      expect(find.text('Open Wokwi'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(draft.files['diagram.json'], 'my existing wiring');
      final csv = find.byKey(const ValueKey('measurement-csv'));
      await tester.ensureVisible(csv);
      await tester.enterText(csv, 'time (s),voltage (V)\n0,0\n1,4.5');
      await tester.pump();
      expect(draft.plotCsv, contains('1,4.5'));
      for (final check in practices[course.id]!.checks) {
        await tap(find.text(check));
      }
      final evidence = find.byKey(const ValueKey('practice-evidence'));
      await tester.ensureVisible(evidence);
      await tester.enterText(
        evidence,
        'I measured the circuit response and compared the current.',
      );
      await tester.pump();
      await tap(find.text('Save practice self-review'));
      expect(draft.reviewed, isTrue);
      final editor = find.byKey(const ValueKey('practice-editor'));
      await tester.ensureVisible(editor);
      await tester.enterText(editor, 'changed circuit');
      await tester.pump();
      expect(draft.reviewed, isFalse);
      expect(
        find.text('Self-review saved locally · Not an official assessment'),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'A course checkpoint requires the correct answer and opens its practice',
    (tester) async {
      final studio = PreviewStudio()..enrollCourse('python');
      addTearDown(studio.dispose);
      final course = learnableCourses.firstWhere((c) => c.id == 'python');
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAdventureTheme(),
          home: CatalogLessonScreen(course: course, studio: studio),
        ),
      );
      await tester.pumpAndSettle();
      final save = find.widgetWithText(FilledButton, 'Save checkpoint');
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      final answer = find.text(course.answers[course.correct]);
      await tester.ensureVisible(answer);
      await tester.tap(answer);
      await tester.pump();
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pump();
      expect(studio.starterCompletions, contains('python'));
      final practice = find.text('Practice this lesson');
      await tester.ensureVisible(practice);
      await tester.tap(practice);
      await tester.pumpAndSettle();
      expect(find.byType(PracticeWorkspace), findsOneWidget);
      expect(find.text('A reliable average'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
