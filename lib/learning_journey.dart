import 'dart:async';

import 'package:flutter/material.dart';

import 'design_system/adventure_theme.dart';
import 'design_system/adventure_page.dart';
import 'preview/studio.dart';
import 'learning/catalog_screens.dart';

enum ProgressSaveState { sessionOnly, saved, saving, failed }

/// Introductory practice only. Saving it never awards a course grade or XP.
class LearningJourney extends ChangeNotifier {
  LearningJourney({
    this._introCompleted = false,
    Future<void> Function()? persistIntro,
    this._savedLabel,
    this._progressDescription,
  }) : _persistIntro = persistIntro,
       saveState = persistIntro == null
           ? ProgressSaveState.sessionOnly
           : ProgressSaveState.saved;

  final Future<void> Function()? _persistIntro;
  final String Function()? _savedLabel;
  final String Function()? _progressDescription;
  String get progressDescription =>
      _progressDescription?.call() ??
      'Practice progress is saved to your account after confirmation.';
  bool _introCompleted;
  bool _disposed = false;
  ProgressSaveState saveState;
  bool get introCompleted => _introCompleted;
  bool get hasAccount => _persistIntro != null;
  String get completionLabel => switch (saveState) {
    ProgressSaveState.sessionOnly => 'This session',
    ProgressSaveState.saved => _savedLabel?.call() ?? 'Saved to your account',
    ProgressSaveState.saving => 'Saving…',
    ProgressSaveState.failed => 'Not saved yet',
  };

  void completeIntro() {
    if (_introCompleted) return;
    _introCompleted = true;
    if (_persistIntro == null) {
      notifyListeners();
    } else {
      unawaited(retrySave());
    }
  }

  Future<void> retrySave() async {
    if (_disposed ||
        _persistIntro == null ||
        !_introCompleted ||
        saveState == ProgressSaveState.saving) {
      return;
    }
    saveState = ProgressSaveState.saving;
    notifyListeners();
    try {
      await _persistIntro();
      if (!_disposed) saveState = ProgressSaveState.saved;
    } catch (_) {
      if (!_disposed) saveState = ProgressSaveState.failed;
    }
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({
    super.key,
    required this.journey,
    required this.onOpenLesson,
    this.studio,
    this.onOpenProjects,
  });

  final LearningJourney journey;
  final VoidCallback onOpenLesson;
  final PreviewStudio? studio;
  final VoidCallback? onOpenProjects;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([journey, studio]),
    builder: (context, _) => _content(context),
  );

  Widget _content(BuildContext context) {
    return AdventurePage(
      title: 'Library',
      realm: AdventureRealm.library,
      width: 900,
      chapter: 'THE ARCHIVE · COURSES & LESSONS',
      heading: 'A little knowledge.\nA world of possibility.',
      children: [
        const Text(
          'Explore 17 subjects across hardware, robotics, programming, AI, and systems. '
          'Choose a course to read its starter lesson and try a checkpoint.',
        ),
        const SizedBox(height: 24),
        if (studio != null) ...[
          CatalogBrowser(studio: studio!),
          const SizedBox(height: 32),
          Text(
            'Motor Control quickstart',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 16),
        ],
        if (studio == null || studio!.coursePublished || studio!.enrolled)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ListenableBuilder(
                listenable: journey,
                builder: (context, _) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.auto_stories_outlined,
                      size: 36,
                      color: AdventureColors.gold,
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'CHAPTER 01 · CONTROL SYSTEMS',
                      style: TextStyle(color: AdventureColors.cyan),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Motor Control Basics',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 12),
                    if (studio != null) ...[
                      Text(studio!.courseDescription),
                      const SizedBox(height: 12),
                      const Text(
                        'COURSE v1 · BEGINNER · C++ · NO PREREQUISITES',
                        style: TextStyle(
                          color: AdventureColors.muted,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    const Text(
                      'Discover how code becomes motion, experiment with the fan, '
                      'and answer Luma’s checkpoint.',
                    ),
                    const SizedBox(height: 16),
                    Text(
                      journey.introCompleted
                          ? 'Introduction completed · ${journey.completionLabel}'
                          : 'Introduction available · No prerequisites',
                      style: const TextStyle(color: AdventureColors.success),
                    ),
                    const SizedBox(height: 24),
                    if (journey.saveState == ProgressSaveState.failed) ...[
                      TextButton.icon(
                        onPressed: journey.retrySave,
                        icon: const Icon(Icons.sync),
                        label: const Text('Retry saving'),
                      ),
                      const SizedBox(height: 12),
                    ],
                    FilledButton.icon(
                      onPressed: onOpenLesson,
                      icon: const Icon(Icons.arrow_forward),
                      label: Text(
                        journey.introCompleted
                            ? 'Review introduction'
                            : 'Begin introduction',
                      ),
                    ),
                    if (studio != null) ...[
                      const SizedBox(height: 12),
                      if (!studio!.enrolled)
                        OutlinedButton.icon(
                          onPressed: studio!.enroll,
                          icon: const Icon(Icons.bookmark_add_outlined),
                          label: const Text('Enroll in preview course'),
                        )
                      else ...[
                        const Text(
                          'Enrolled · Motor Control Basics v1',
                          style: TextStyle(color: AdventureColors.success),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: onOpenProjects,
                          icon: const Icon(Icons.construction),
                          label: const Text('Open your projects'),
                        ),
                      ],
                      const SizedBox(height: 24),
                      const Divider(),
                      const ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.auto_stories_outlined),
                        title: Text('01 · From code to motion'),
                        subtitle: Text(
                          'Read, experiment with the fan, and complete the checkpoint.',
                        ),
                      ),
                      const ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.code),
                        title: Text('02 · Build a controller'),
                        subtitle: Text(
                          'Create a private project and edit the starter C++ files.',
                        ),
                      ),
                      const ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.science_outlined),
                        title: Text('03 · Explore the motor lab'),
                        subtitle: Text(
                          'Run a snapshot, inspect example telemetry, and preview assessment.',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 24),
        const LumaNote(
          message:
              'Your first step is understanding the parts. '
              'Then open the Workshop to turn an idea into a project.',
        ),
      ],
    );
  }
}

class QuestJournalScreen extends StatelessWidget {
  const QuestJournalScreen({
    super.key,
    required this.journey,
    required this.onOpenLesson,
    this.studio,
    this.onOpenProjects,
    this.onOpenPortfolio,
  });

  final LearningJourney journey;
  final VoidCallback onOpenLesson;
  final PreviewStudio? studio;
  final VoidCallback? onOpenProjects;
  final VoidCallback? onOpenPortfolio;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([journey, studio]),
      builder: (context, _) => AdventurePage(
        title: 'Quest journal',
        realm: AdventureRealm.observatory,
        width: 900,
        chapter: 'THE OBSERVATORY · YOUR LEARNING JOURNEY',
        heading: 'A story you\nbuild yourself.',
        children: [
          const Text(
            'Learn, create, experiment, and share. '
            'Your practice checkpoint is the first step in this journey.',
          ),
          const SizedBox(height: 24),
          if (studio != null) ...[
            Text(
              '${studio!.courseEnrollments.length} course enrollments · ${studio!.starterCompletions.length} starter checkpoints completed',
              style: const TextStyle(color: AdventureColors.success),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${studio!.demoXp} demo XP',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Example rewards are earned once after a passed demo assessment. These are not official grades or XP.',
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${studio!.projects.length} projects · ${studio!.runs.length} experiments · ${studio!.portfolio.length} showcase entries',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    journey.introCompleted
                        ? 'Introduction completed'
                        : 'Your first quest awaits',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${journey.introCompleted ? 1 : 0} of 1 available practice checkpoints',
                  ),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: journey.introCompleted ? 1 : 0,
                    semanticsLabel: 'Introduction progress',
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    journey.hasAccount
                        ? '${journey.progressDescription} It does not award a course grade or XP.'
                        : 'Practice progress lasts for this session. '
                              'It does not award a course grade or XP.',
                    style: const TextStyle(color: AdventureColors.muted),
                  ),
                  if (journey.introCompleted && journey.hasAccount) ...[
                    const SizedBox(height: 12),
                    Text(journey.completionLabel),
                    if (journey.saveState == ProgressSaveState.failed)
                      TextButton.icon(
                        onPressed: journey.retrySave,
                        icon: const Icon(Icons.sync),
                        label: const Text('Retry saving'),
                      ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: onOpenLesson,
                    icon: Icon(
                      journey.introCompleted
                          ? Icons.replay
                          : Icons.arrow_forward,
                    ),
                    label: Text(
                      journey.introCompleted
                          ? 'Review introduction'
                          : 'Begin introduction',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          _JourneyStep(
            number: '01',
            title: 'Discover · Motor Control Basics',
            detail: 'Read the introduction, try the fan, and complete the checkpoint.',
            status: journey.introCompleted
                ? journey.completionLabel
                : 'Available now',
            available: true,
          ),
          _JourneyStep(
            number: '02',
            title: 'Create · Your private workshop',
            detail:
                'Create a project from starter C++ code and save your work.',
            status: studio?.projects.isNotEmpty == true
                ? 'Project created'
                : 'Ready to create',
            available: true,
            onTap: onOpenProjects,
            action: 'Open workshop',
          ),
          _JourneyStep(
            number: '03',
            title: 'Experiment · The motor lab',
            detail: 'Capture a source snapshot and inspect an example motor response.',
            status: studio?.hasSuccessfulRun == true
                ? 'Example run completed'
                : 'Ready to experiment',
            available: true,
            onTap: onOpenProjects,
            action: 'Visit the lab',
          ),
          _JourneyStep(
            number: '04',
            title: 'Prove · Assessment & XP',
            detail:
                'Preview assessment feedback and the once-only demo reward.',
            status: studio?.hasAssessment == true
                ? 'Demo assessment passed'
                : 'Ready to submit a snapshot',
            available: true,
            onTap: onOpenProjects,
            action: 'Open assessment workspace',
          ),
          _JourneyStep(
            number: '05',
            title: 'Share · Your portfolio beacon',
            detail: 'Choose a snapshot and selected files for your local showcase. Sharing is optional.',
            status: studio?.portfolio.isNotEmpty == true
                ? 'Showcase prepared'
                : 'Your beacon is ready',
            available: true,
            onTap: onOpenPortfolio,
            action: 'Open portfolio',
          ),
          const SizedBox(height: 24),
          const LumaNote(
            message:
                'A checkpoint shows what you’ve learned so far. '
                'A working controller will be your next kind of evidence.',
          ),
        ],
      ),
    );
  }
}

class _JourneyStep extends StatelessWidget {
  const _JourneyStep({
    required this.number,
    required this.title,
    required this.detail,
    this.status = 'Planned',
    this.available = false,
    this.onTap,
    this.action,
  });
  final String number;
  final String title;
  final String detail;
  final String status;
  final bool available;
  final VoidCallback? onTap;
  final String? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: StudioPanel(
        accent: AdventureColors.cyan,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(6),
              child: Transform.rotate(
                angle: .785398,
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AdventureColors.sky,
                    border: Border.all(
                      color: available
                          ? AdventureColors.gold
                          : AdventureColors.line,
                    ),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  alignment: Alignment.center,
                  child: Transform.rotate(
                    angle: -.785398,
                    child: Text(
                      number,
                      style: const TextStyle(
                        color: AdventureColors.gold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(detail),
                  const SizedBox(height: 6),
                  Text(
                    status,
                    style: TextStyle(
                      color: available
                          ? AdventureColors.success
                          : AdventureColors.muted,
                      fontSize: 12,
                    ),
                  ),
                  if (onTap != null) ...[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: onTap,
                      icon: const Icon(Icons.arrow_forward),
                      label: Text(action!),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
