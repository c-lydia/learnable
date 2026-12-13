import 'dart:async';

import 'package:flutter/foundation.dart';

import '../labs/lab_catalog.dart';
import '../labs/custom_component.dart';

const starterCode = '''// Motor Control Basics · controller.cpp
// Return a normalized motor input between 0 and 1.
double control(double target, double measured) {
  const double kp = 0.02;
  const double error = target - measured;
  const double output = kp * error;
  return output < 0 ? 0 : (output > 1 ? 1 : output);
}
''';

enum RunStatus { queued, running, succeeded, failed, timedOut, cancelled }

enum PreviewOutcome { success, needsTuning, compileError, timeout }

class SourceSnapshot {
  SourceSnapshot({
    required this.id,
    required this.revision,
    required Map<String, String> files,
  }) : files = Map.unmodifiable(files);
  final String id;
  final int revision;
  final Map<String, String> files;
  Map<String, dynamic> toJson() => {
    'id': id,
    'revision': revision,
    'files': files,
  };
  factory SourceSnapshot.fromJson(Map<String, dynamic> json) => SourceSnapshot(
    id: json['id'] as String,
    revision: json['revision'] as int,
    files: Map<String, String>.from(json['files'] as Map),
  );
}

class StudioProject {
  StudioProject({
    required this.id,
    required this.name,
    required this.draftFiles,
    required this.savedFiles,
    this.revision = 1,
    List<SourceSnapshot>? snapshots,
  }) : snapshots = snapshots ?? [];
  final String id;
  String name;
  Map<String, String> draftFiles;
  Map<String, String> savedFiles;
  int revision;
  final List<SourceSnapshot> snapshots;
  bool get dirty => !mapEquals(draftFiles, savedFiles);
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'draftFiles': draftFiles,
    'savedFiles': savedFiles,
    'revision': revision,
    'snapshots': snapshots.map((s) => s.toJson()).toList(),
  };
  factory StudioProject.fromJson(Map<String, dynamic> j) => StudioProject(
    id: j['id'] as String,
    name: j['name'] as String,
    draftFiles: Map<String, String>.from(j['draftFiles'] as Map),
    savedFiles: Map<String, String>.from(j['savedFiles'] as Map),
    revision: j['revision'] as int,
    snapshots: (j['snapshots'] as List)
        .map(
          (s) => SourceSnapshot.fromJson(Map<String, dynamic>.from(s as Map)),
        )
        .toList(),
  );
}

class StudioRun {
  StudioRun({
    required this.id,
    required this.projectId,
    required this.snapshotId,
    required this.assessment,
    required this.outcome,
    this.status = RunStatus.queued,
    this.interrupted = false,
  });
  final String id;
  final String projectId;
  final String snapshotId;
  final bool assessment;
  final PreviewOutcome outcome;
  RunStatus status;
  bool interrupted;
  bool get active => status == RunStatus.queued || status == RunStatus.running;
  bool get passed =>
      assessment &&
      status == RunStatus.succeeded &&
      outcome == PreviewOutcome.success;
  String get label => switch (status) {
    RunStatus.queued => 'Queued',
    RunStatus.running => 'Running',
    RunStatus.succeeded => 'Completed',
    RunStatus.failed => 'Compilation failed',
    RunStatus.timedOut => 'Timed out',
    RunStatus.cancelled => 'Cancelled',
  };
  String get log => interrupted
      ? 'The preview was reloaded while this run was active. Start a new run to replay it.'
      : switch (status) {
          RunStatus.queued =>
            'Snapshot captured. Waiting for the preview runner…',
          RunStatus.running => 'Replaying the example motor response…',
          RunStatus.failed => 'Example compiler diagnostic\ncontroller.cpp:4: error: expected ";" after declaration\n\nThis is a preview scenario, not a diagnostic from your edited code.',
          RunStatus.timedOut => 'Example time limit reached. In a connected lab, the run would be stopped and its output retained.',
          RunStatus.cancelled =>
            'Run cancelled. Your project and source snapshot are unchanged.',
          RunStatus.succeeded =>
            'Example response loaded.\nTarget: 100 rpm\nRise time: ${outcome == PreviewOutcome.needsTuning ? "1.8" : "0.7"} s\nOvershoot: ${outcome == PreviewOutcome.needsTuning ? "18.0" : "4.2"}%\nSteady-state error: ${outcome == PreviewOutcome.needsTuning ? "8.5" : "1.4"}%\n\nFrontend fixture: C++ was not compiled or executed.',
        };
  Map<String, dynamic> toJson() => {
    'id': id,
    'projectId': projectId,
    'snapshotId': snapshotId,
    'assessment': assessment,
    'outcome': outcome.name,
    'status': status.name,
    'interrupted': interrupted,
  };
  factory StudioRun.fromJson(Map<String, dynamic> j) {
    final status = RunStatus.values.byName(j['status'] as String);
    final interrupted =
        status == RunStatus.queued || status == RunStatus.running;
    return StudioRun(
      id: j['id'] as String,
      projectId: j['projectId'] as String,
      snapshotId: j['snapshotId'] as String,
      assessment: j['assessment'] as bool,
      outcome: PreviewOutcome.values.byName(j['outcome'] as String),
      status: interrupted ? RunStatus.cancelled : status,
      interrupted: interrupted || j['interrupted'] == true,
    );
  }
}

class PortfolioEntry {
  PortfolioEntry({
    required this.id,
    required this.projectId,
    required this.snapshotId,
    required this.title,
    required this.description,
    required List<String> files,
  }) : files = List.unmodifiable(files);
  final String id;
  final String projectId;
  final String snapshotId;
  final String title;
  final String description;
  final List<String> files;
  Map<String, dynamic> toJson() => {
    'id': id,
    'projectId': projectId,
    'snapshotId': snapshotId,
    'title': title,
    'description': description,
    'files': files,
  };
  factory PortfolioEntry.fromJson(Map<String, dynamic> j) => PortfolioEntry(
    id: j['id'] as String,
    projectId: j['projectId'] as String,
    snapshotId: j['snapshotId'] as String,
    title: j['title'] as String,
    description: j['description'] as String,
    files: List<String>.from(j['files'] as List),
  );
}

/// All execution, grades, XP, and publication here are clearly labeled UI fixtures.
class PreviewStudio extends ChangeNotifier {
  PreviewStudio({
    Map<String, dynamic>? initial,
    this.persist,
    this.phaseDuration = const Duration(milliseconds: 900),
  }) {
    if (initial != null) {
      final library = initial['customComponents'];
      if (library is Map) {
        for (final entry in library.entries) {
          try {
            customComponents[entry.key
                as String] = CustomComponentDefinition.fromJson(
              Map<String, dynamic>.from(entry.value as Map),
            );
          } catch (_) {
            notice = 'A custom component could not be read; your other saved work is available.';
          }
        }
      }
      try {
        enrolled = initial['enrolled'] == true;
        courseEnrollments.addAll(
          List<String>.from(initial['courseEnrollments'] as List? ?? []),
        );
        starterCompletions.addAll(
          List<String>.from(initial['starterCompletions'] as List? ?? []),
        );
        robotChoice =
            [
              'arm',
              'rover',
              'mecanum',
              'swerve',
              'omni',
            ].contains(initial['robotChoice'])
            ? initial['robotChoice'] as String
            : 'rover';
        final savedLabs = initial['labDrafts'] as Map? ?? {};
        for (final entry in savedLabs.entries) {
          labDrafts[entry.key as String] = LabDraft.fromJson(
            Map<String, dynamic>.from(entry.value as Map),
          );
        }
        rewardEarned = initial['rewardEarned'] == true;
        reduceMotion = initial['reduceMotion'] == true;
        largeText = initial['largeText'] == true;
        coursePublished = initial['coursePublished'] != false;
        courseDescription =
            initial['courseDescription'] as String? ?? courseDescription;
        projects.addAll(
          (initial['projects'] as List? ?? []).map(
            (p) => StudioProject.fromJson(Map<String, dynamic>.from(p as Map)),
          ),
        );
        runs.addAll(
          (initial['runs'] as List? ?? []).map(
            (r) => StudioRun.fromJson(Map<String, dynamic>.from(r as Map)),
          ),
        );
        portfolio.addAll(
          (initial['portfolio'] as List? ?? []).map(
            (e) => PortfolioEntry.fromJson(Map<String, dynamic>.from(e as Map)),
          ),
        );
        bool hasSource(String projectId, String snapshotId) => projects.any(
          (p) =>
              p.id == projectId && p.snapshots.any((s) => s.id == snapshotId),
        );
        runs.removeWhere((r) => !hasSource(r.projectId, r.snapshotId));
        portfolio.removeWhere((entry) {
          if (!hasSource(entry.projectId, entry.snapshotId)) return true;
          final source = projects
              .firstWhere((p) => p.id == entry.projectId)
              .snapshots
              .firstWhere((s) => s.id == entry.snapshotId);
          return entry.files.isEmpty ||
              entry.files.any((file) => !source.files.containsKey(file));
        });
      } catch (_) {
        labDrafts.clear();
        courseEnrollments.clear();
        starterCompletions.clear();
        projects.clear();
        runs.clear();
        portfolio.clear();
        enrolled = false;
        rewardEarned = false;
        notice = 'Some saved preview data could not be read. A fresh workspace is ready.';
      }
    }
  }

  final void Function(Map<String, dynamic>)? persist;
  final Duration phaseDuration;
  final List<StudioProject> projects = [];
  final List<StudioRun> runs = [];
  final List<PortfolioEntry> portfolio = [];
  final Map<String, Timer> _timers = {};
  final Map<String, LabDraft> labDrafts = {};
  final Map<String, CustomComponentDefinition> customComponents = {};
  final Set<String> courseEnrollments = {};
  final Set<String> starterCompletions = {};
  String robotChoice = 'rover';
  bool enrolled = false;
  bool rewardEarned = false;
  bool reduceMotion = false;
  bool largeText = false;
  bool coursePublished = true;
  String courseDescription =
      'Discover feedback, build a C++ controller, and explore a motor’s response.';
  String? notice;
  int _sequence = 0;
  String _id(String prefix) =>
      '$prefix-${DateTime.now().microsecondsSinceEpoch}-${_sequence++}';
  int get demoXp => rewardEarned ? 100 : 0;
  bool get hasSuccessfulRun =>
      runs.any((r) => !r.assessment && r.status == RunStatus.succeeded);
  bool get hasAssessment => runs.any((r) => r.passed);

  Map<String, dynamic> toJson() => {
    'enrolled': enrolled,
    'courseEnrollments': courseEnrollments.toList(),
    'starterCompletions': starterCompletions.toList(),
    'robotChoice': robotChoice,
    'labDrafts': labDrafts.map((key, value) => MapEntry(key, value.toJson())),
    'customComponents': customComponents.map(
      (key, value) => MapEntry(key, value.toJson()),
    ),
    'rewardEarned': rewardEarned,
    'reduceMotion': reduceMotion,
    'largeText': largeText,
    'coursePublished': coursePublished,
    'courseDescription': courseDescription,
    'projects': projects.map((p) => p.toJson()).toList(),
    'runs': runs.map((r) => r.toJson()).toList(),
    'portfolio': portfolio.map((e) => e.toJson()).toList(),
  };
  void _changed() {
    try {
      persist?.call(toJson());
    } catch (_) {
      notice = 'Changes are in memory but could not be saved locally.';
    }
    notifyListeners();
  }

  LabDraft labFor(String id) =>
      labDrafts.putIfAbsent(id, () => LabDraft(files: starterFiles(id)));
  void saveLab() => _changed();

  String saveCustomComponent(
    CustomComponentDefinition definition, {
    String? id,
  }) {
    final key = id ?? _id('component');
    customComponents[key] = definition;
    _changed();
    return key;
  }

  void removeCustomComponent(String id) {
    customComponents.remove(id);
    _changed();
  }

  void enrollCourse(String id) {
    courseEnrollments.add(id);
    if (id == 'control-systems') enrolled = true;
    _changed();
  }

  void completeStarter(String id) {
    if (!courseEnrollments.contains(id)) return;
    starterCompletions.add(id);
    _changed();
  }

  void chooseRobot(String value) {
    if (!['arm', 'rover', 'mecanum', 'swerve', 'omni'].contains(value)) return;
    robotChoice = value;
    _changed();
  }

  void enroll() {
    enrolled = true;
    _changed();
  }

  StudioProject createProject(String name) {
    if (!enrolled) throw StateError('Enroll in the preview course first.');
    final files = <String, String>{
      'controller.cpp': starterCode,
      'README.md': '# My motor controller\n\nGoal: track a target motor speed using feedback.\n\nThis project belongs to the local frontend preview.\n',
    };
    final project = StudioProject(
      id: _id('project'),
      name: name.trim().isEmpty ? 'My motor controller' : name.trim(),
      draftFiles: Map.of(files),
      savedFiles: Map.of(files),
    );
    projects.add(project);
    _changed();
    return project;
  }

  void edit(StudioProject project, String file, String text) {
    project.draftFiles[file] = text;
    _changed();
  }

  void save(StudioProject project) {
    if (project.dirty) {
      project.savedFiles = Map.of(project.draftFiles);
      project.revision++;
    }
    _changed();
  }

  SourceSnapshot snapshot(StudioProject project) {
    save(project);
    final snapshot = SourceSnapshot(
      id: _id('snapshot'),
      revision: project.revision,
      files: project.savedFiles,
    );
    project.snapshots.add(snapshot);
    _changed();
    return snapshot;
  }

  StudioRun start(
    StudioProject project, {
    required bool assessment,
    required PreviewOutcome outcome,
  }) {
    if (runs.any((r) => r.projectId == project.id && r.active)) {
      throw StateError('A run is already active.');
    }
    final source = snapshot(project);
    final run = StudioRun(
      id: _id('run'),
      projectId: project.id,
      snapshotId: source.id,
      assessment: assessment,
      outcome: outcome,
    );
    runs.add(run);
    _changed();
    _timers[run.id] = Timer(phaseDuration, () {
      if (!run.active) return;
      run.status = RunStatus.running;
      _changed();
      _timers[run.id] = Timer(phaseDuration, () {
        if (!run.active) return;
        run.status = switch (outcome) {
          PreviewOutcome.compileError => RunStatus.failed,
          PreviewOutcome.timeout => RunStatus.timedOut,
          _ => RunStatus.succeeded,
        };
        if (run.passed) rewardEarned = true;
        _timers.remove(run.id);
        _changed();
      });
    });
    return run;
  }

  void cancel(StudioRun run) {
    if (!run.active) return;
    _timers.remove(run.id)?.cancel();
    run.status = RunStatus.cancelled;
    _changed();
  }

  PortfolioEntry publish(
    StudioProject project,
    SourceSnapshot source,
    String title,
    String description,
    List<String> files,
  ) {
    if (!project.snapshots.contains(source) ||
        files.isEmpty ||
        files.any((f) => !source.files.containsKey(f))) {
      throw StateError('Select a snapshot and at least one of its files.');
    }
    final entry = PortfolioEntry(
      id: _id('entry'),
      projectId: project.id,
      snapshotId: source.id,
      title: title.trim().isEmpty ? project.name : title.trim(),
      description: description.trim(),
      files: files,
    );
    portfolio.add(entry);
    _changed();
    return entry;
  }

  void unpublish(PortfolioEntry entry) {
    portfolio.remove(entry);
    _changed();
  }

  void setPreferences({bool? motion, bool? text}) {
    if (motion != null) reduceMotion = motion;
    if (text != null) largeText = text;
    _changed();
  }

  void updateCourse(String description, bool published) {
    courseDescription = description.trim();
    coursePublished = published;
    _changed();
  }

  @override
  void dispose() {
    for (final timer in _timers.values) {
      timer.cancel();
    }
    super.dispose();
  }
}
