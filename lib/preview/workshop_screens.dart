import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design_system/adventure_page.dart';
import '../design_system/adventure_theme.dart';
import 'portfolio_screen.dart';
import 'studio.dart';

class ProjectsScreen extends StatelessWidget {
  const ProjectsScreen({super.key, required this.studio});
  final PreviewStudio studio;

  Future<void> _create(BuildContext context) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _ProjectNameDialog(),
    );
    if (name == null || !context.mounted) return;
    if (!studio.enrolled) studio.enroll();
    final project = studio.createProject(name);
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => WorkspaceScreen(studio: studio, project: project),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: studio,
    builder: (context, _) => AdventurePage(
      title: 'Workshop',
      chapter: 'THE WORKSHOP · PRIVATE PROJECTS',
      heading: 'Ideas in. Motion out.',
      children: [
        if (studio.notice != null) ...[
          LumaNote(message: studio.notice!),
          const SizedBox(height: 16),
        ],
        const Text(
          'Keep your work private, shape your controller, and capture each experiment as a source snapshot.',
        ),
        const SizedBox(height: 16),
        const PreviewBadge(text: 'LOCAL PROJECTS · NO CODE IS EXECUTED'),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: () => _create(context),
          icon: const Icon(Icons.add),
          label: Text(
            studio.enrolled ? 'Create project' : 'Enroll and create project',
          ),
        ),
        const SizedBox(height: 24),
        if (studio.projects.isEmpty)
          const StudioPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.construction, size: 40, color: AdventureColors.gold),
                SizedBox(height: 16),
                Text('Your workbench is ready.'),
                SizedBox(height: 8),
                Text(
                  'Create your first motor-control project. We’ll start you with controller.cpp and a project README.',
                ),
              ],
            ),
          ),
        for (final project in studio.projects.reversed)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: StudioPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'PRIVATE · C++ · MOTOR CONTROL',
                    style: TextStyle(color: AdventureColors.cyan, fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    project.name,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${project.draftFiles.length} files · ${project.snapshots.length} snapshots · Revision ${project.revision}',
                  ),
                  if (project.dirty)
                    const Text(
                      'Unsaved draft changes',
                      style: TextStyle(color: AdventureColors.gold),
                    ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) =>
                            WorkspaceScreen(studio: studio, project: project),
                      ),
                    ),
                    icon: const Icon(Icons.code),
                    label: const Text('Open workspace'),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 24),
        const LumaNote(
          message: 'A snapshot keeps an experiment’s code still, even when your next idea changes the working files.',
        ),
      ],
    ),
  );
}

class _ProjectNameDialog extends StatefulWidget {
  const _ProjectNameDialog();
  @override
  State<_ProjectNameDialog> createState() => _ProjectNameDialogState();
}

class _ProjectNameDialogState extends State<_ProjectNameDialog> {
  final _name = TextEditingController(text: 'My motor controller');
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Create your project'),
    content: SizedBox(
      width: 400,
      child: TextField(
        controller: _name,
        autofocus: true,
        maxLength: 60,
        decoration: const InputDecoration(labelText: 'Project name'),
        onSubmitted: (_) => Navigator.of(context).pop(_name.text),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.of(context).pop(_name.text),
        child: const Text('Create project'),
      ),
    ],
  );
}

class _SaveIntent extends Intent {
  const _SaveIntent();
}

class WorkspaceScreen extends StatefulWidget {
  const WorkspaceScreen({
    super.key,
    required this.studio,
    required this.project,
  });
  final PreviewStudio studio;
  final StudioProject project;
  @override
  State<WorkspaceScreen> createState() => _WorkspaceScreenState();
}

class _WorkspaceScreenState extends State<WorkspaceScreen> {
  late final _code = TextEditingController(
    text: widget.project.draftFiles['controller.cpp'],
  );
  String _file = 'controller.cpp';
  PreviewOutcome _outcome = PreviewOutcome.success;
  String? _selectedRun;
  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _selectFile(String file) {
    setState(() {
      _file = file;
      _code.text = widget.project.draftFiles[file]!;
    });
  }

  void _run(bool assessment) {
    final run = widget.studio.start(
      widget.project,
      assessment: assessment,
      outcome: _outcome,
    );
    setState(() => _selectedRun = run.id);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.studio,
    builder: (context, _) {
      final projectRuns = widget.studio.runs
          .where((r) => r.projectId == widget.project.id)
          .toList()
          .reversed
          .toList();
      final active = projectRuns.where((r) => r.active).firstOrNull;
      final selected =
          projectRuns.where((r) => r.id == _selectedRun).firstOrNull ??
          projectRuns.firstOrNull;
      return Shortcuts(
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.keyS, control: true):
              _SaveIntent(),
          SingleActivator(LogicalKeyboardKey.keyS, meta: true): _SaveIntent(),
        },
        child: Actions(
          actions: {
            _SaveIntent: CallbackAction<_SaveIntent>(
              onInvoke: (_) {
                widget.studio.save(widget.project);
                return null;
              },
            ),
          },
          child: AdventurePage(
            title: widget.project.name,
            chapter: 'PRIVATE WORKSPACE · MOTOR CONTROL v1',
            heading: 'Build your control spell.',
            width: 1280,
            children: [
              const PreviewBadge(
                text:
                    'DEMO LAB · EDITS ARE SAVED LOCALLY · RESULTS ARE EXAMPLES',
              ),
              const SizedBox(height: 16),
              Text(
                'Edit your C++ draft, save a revision, then Run or Submit a fixed snapshot. The preview replays the selected example; it does not compile your code.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: () => widget.studio.save(widget.project),
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('Save'),
                  ),
                  OutlinedButton.icon(
                    onPressed: active == null ? () => _run(false) : null,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Run'),
                  ),
                  OutlinedButton.icon(
                    onPressed: active == null ? () => _run(true) : null,
                    icon: const Icon(Icons.task_alt),
                    label: const Text('Submit'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => showPublishDialog(
                      context,
                      widget.studio,
                      widget.project,
                    ),
                    icon: const Icon(Icons.public),
                    label: const Text('Portfolio preview'),
                  ),
                  Text(
                    widget.project.dirty
                        ? 'Unsaved changes'
                        : 'Saved · revision ${widget.project.revision}',
                    style: TextStyle(
                      color: widget.project.dirty
                          ? AdventureColors.gold
                          : AdventureColors.success,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: 340,
                child: DropdownButtonFormField<PreviewOutcome>(
                  initialValue: _outcome,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Preview result scenario',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: PreviewOutcome.success,
                      child: Text('Successful result'),
                    ),
                    DropdownMenuItem(
                      value: PreviewOutcome.needsTuning,
                      child: Text('Needs tuning'),
                    ),
                    DropdownMenuItem(
                      value: PreviewOutcome.compileError,
                      child: Text('Compilation error'),
                    ),
                    DropdownMenuItem(
                      value: PreviewOutcome.timeout,
                      child: Text('Time limit reached'),
                    ),
                  ],
                  onChanged: active == null
                      ? (value) => setState(() => _outcome = value!)
                      : null,
                ),
              ),
              const SizedBox(height: 24),
              LayoutBuilder(
                builder: (context, constraints) {
                  final editor = _editor(context);
                  final results = _results(context, selected);
                  if (constraints.maxWidth < 900) {
                    return Column(
                      children: [editor, const SizedBox(height: 24), results],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: editor),
                      const SizedBox(width: 24),
                      Expanded(flex: 2, child: results),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
              StudioPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Experiment history',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    if (projectRuns.isEmpty)
                      const Text(
                        'Your first Run will appear here with its source snapshot.',
                      ),
                    for (final run in projectRuns)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          run.assessment
                              ? Icons.task_alt
                              : Icons.science_outlined,
                          color: AdventureColors.cyan,
                        ),
                        title: Text(
                          '${run.assessment ? "Assessment" : "Practice run"} · ${run.label}',
                        ),
                        subtitle: Text(
                          'Snapshot ${widget.project.snapshots.indexWhere((s) => s.id == run.snapshotId) + 1} · ${run.assessment ? "Demo grading" : "Practice only"}',
                        ),
                        trailing: run.active
                            ? IconButton(
                                tooltip: 'Cancel run',
                                onPressed: () => widget.studio.cancel(run),
                                icon: const Icon(Icons.stop_circle_outlined),
                              )
                            : const Icon(Icons.chevron_right),
                        onTap: () => setState(() => _selectedRun = run.id),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget _editor(BuildContext context) => StudioPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: widget.project.draftFiles.keys
              .map(
                (file) => ChoiceChip(
                  label: Text(file),
                  selected: file == _file,
                  onSelected: (_) => _selectFile(file),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 380,
          child: TextField(
            key: const ValueKey('code-editor'),
            controller: _code,
            expands: true,
            minLines: null,
            maxLines: null,
            maxLength: 20000,
            autocorrect: false,
            enableSuggestions: false,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 13,
              height: 1.7,
              color: AdventureColors.ink,
            ),
            decoration: InputDecoration(
              labelText: _file,
              alignLabelWithHint: true,
            ),
            onChanged: (text) =>
                widget.studio.edit(widget.project, _file, text),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Ctrl/Cmd + S to save · Drafts remain private',
          style: TextStyle(color: AdventureColors.muted, fontSize: 12),
        ),
      ],
    ),
  );

  Widget _results(BuildContext context, StudioRun? run) => StudioPanel(
    accent: AdventureColors.cyan,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Lab results', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        if (run == null) ...[
          const Icon(
            Icons.science_outlined,
            size: 48,
            color: AdventureColors.gold,
          ),
          const SizedBox(height: 12),
          const Text('Your next experiment starts here.'),
          const SizedBox(height: 8),
          const Text(
            'Run gives practice feedback. Submit opens the assessment flow.',
          ),
        ] else ...[
          Semantics(
            liveRegion: true,
            child: AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 300),
              child: Row(
                key: ValueKey(run.status),
                children: [
                  Icon(
                    run.status == RunStatus.succeeded
                        ? Icons.verified_outlined
                        : run.active
                        ? Icons.hourglass_top
                        : Icons.info_outline,
                    color: run.status == RunStatus.succeeded
                        ? AdventureColors.success
                        : AdventureColors.gold,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      run.label,
                      style: const TextStyle(color: AdventureColors.gold),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (run.active) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
            TextButton.icon(
              onPressed: () => widget.studio.cancel(run),
              icon: const Icon(Icons.stop),
              label: const Text('Cancel run'),
            ),
          ],
          if (run.status == RunStatus.succeeded) ...[
            const SizedBox(height: 16),
            SizedBox(
              height: 180,
              width: double.infinity,
              child: CustomPaint(
                painter: _ResponsePainter(
                  tuned: run.outcome == PreviewOutcome.success,
                ),
              ),
            ),
            const Text(
              'Example speed response · seconds / rpm',
              style: TextStyle(color: AdventureColors.muted, fontSize: 11),
            ),
          ],
          if (run.assessment && run.status == RunStatus.succeeded) ...[
            const SizedBox(height: 16),
            Text(
              run.passed
                  ? 'Demo assessment passed · 92 / 100'
                  : 'Needs tuning · 58 / 100',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              run.passed
                  ? 'Example rubric met. The journal shows 100 demo XP, awarded once.'
                  : 'Example feedback: reduce overshoot and steady-state error, then submit another snapshot.',
            ),
          ],
          const SizedBox(height: 16),
          SelectableText(
            run.log,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: () {
              final source = widget.project.snapshots.firstWhere(
                (s) => s.id == run.snapshotId,
              );
              showDialog<void>(
                context: context,
                builder: (_) => AlertDialog(
                  title: Text('Source snapshot · revision ${source.revision}'),
                  content: SizedBox(
                    width: 640,
                    child: SingleChildScrollView(
                      child: SelectableText(
                        source.files['controller.cpp']!,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              );
            },
            icon: const Icon(Icons.history),
            label: const Text('View source snapshot'),
          ),
        ],
      ],
    ),
  );
}

class _ResponsePainter extends CustomPainter {
  const _ResponsePainter({required this.tuned});
  final bool tuned;
  @override
  void paint(Canvas canvas, Size size) {
    final area = Rect.fromLTWH(30, 10, size.width - 40, size.height - 35);
    final grid = Paint()
      ..color = AdventureColors.line
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = area.top + area.height * i / 4;
      canvas.drawLine(Offset(area.left, y), Offset(area.right, y), grid);
    }
    final target = area.bottom - area.height * 100 / 140;
    for (double x = area.left; x < area.right; x += 10) {
      canvas.drawLine(
        Offset(x, target),
        Offset(math.min(x + 5, area.right), target),
        Paint()
          ..color = AdventureColors.gold
          ..strokeWidth = 1.5,
      );
    }
    final path = Path();
    for (var i = 0; i <= 120; i++) {
      final t = i / 120 * 5;
      final response = tuned
          ? 100 * (1 - math.exp(-t * 2.8) * math.cos(t * 2))
          : 92 * (1 - math.exp(-t * 1.0) * math.cos(t * 3));
      final point = Offset(
        area.left + area.width * i / 120,
        area.bottom - area.height * response / 140,
      );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = AdventureColors.cyan
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    for (final entry in {
      '0': Offset(12, area.bottom - 8),
      '100': Offset(0, target - 8),
      '0s': Offset(area.left, area.bottom + 6),
      '5s': Offset(area.right - 18, area.bottom + 6),
    }.entries) {
      final painter = TextPainter(
        text: TextSpan(
          text: entry.key,
          style: const TextStyle(color: AdventureColors.muted, fontSize: 10),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, entry.value);
    }
  }

  @override
  bool shouldRepaint(_ResponsePainter oldDelegate) =>
      oldDelegate.tuned != tuned;
}
