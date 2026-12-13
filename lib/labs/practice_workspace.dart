import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design_system/adventure_page.dart';
import '../design_system/adventure_theme.dart';
import '../learning/course_catalog.dart';
import '../preview/studio.dart';
import '../robotics/robot_lab.dart';
import 'circuit_experiment.dart';
import 'circuit_lab.dart';
import 'data_plot_panel.dart';
import 'external_link.dart';
import 'lab_catalog.dart';

class PracticeWorkspace extends StatefulWidget {
  const PracticeWorkspace({
    super.key,
    required this.course,
    required this.studio,
  });
  final LearnableCourse course;
  final PreviewStudio studio;
  @override
  State<PracticeWorkspace> createState() => _PracticeWorkspaceState();
}

class _PracticeWorkspaceState extends State<PracticeWorkspace> {
  late final LabDraft _draft = widget.studio.labFor(widget.course.id);
  late String _file = _draft.files.keys.first;
  late final _editor = TextEditingController(text: _draft.files[_file]);
  late final _evidence = TextEditingController(text: _draft.evidence);
  LabKind get _kind => labKindFor(widget.course.id);
  PracticeSpec get _practice => practices[widget.course.id]!;
  @override
  void dispose() {
    _editor.dispose();
    _evidence.dispose();
    super.dispose();
  }

  void _save() => widget.studio.saveLab();
  Future<void> _addFile() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _NewLabFile(),
    );
    if (name == null || !mounted) return;
    if (_draft.files.containsKey(name)) {
      setState(() {
        _file = name;
        _editor.text = _draft.files[name]!;
      });
      return;
    }
    setState(() {
      _draft.files[name] = '';
      _file = name;
      _editor.text = '';
    });
    _save();
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _editor.text));
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Copied $_file')));
    }
  }

  void _openExternal(String url) {
    if (openLabSite(url)) return;
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Open in your browser'),
        content: SelectableText(url),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AdventurePage(
    title: labTitle(_kind),
    chapter: '${widget.course.title.toUpperCase()} · LESSON PRACTICE',
    heading: _practice.title,
    realm: AdventureRealm.workshop,
    width: 1280,
    children: [
      Text(_practice.goal, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 16),
      PreviewBadge(
        text: _kind == LabKind.hardware
            ? 'BUILT-IN CIRCUITS · LOCAL DRAFTS'
            : 'LOCAL DRAFTS · EXECUTION SERVICES NOT CONNECTED',
      ),
      const SizedBox(height: 20),
      StudioPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your exercise',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < _practice.steps.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('${i + 1}. ${_practice.steps[i]}'),
              ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Show a hint'),
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(_practice.hint),
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),
      LayoutBuilder(
        builder: (context, constraints) {
          final editor = _editorPanel(context), lab = _labPanel(context);
          if (constraints.maxWidth < 900) {
            return Column(children: [editor, const SizedBox(height: 24), lab]);
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: editor),
              const SizedBox(width: 24),
              Expanded(flex: 2, child: lab),
            ],
          );
        },
      ),
      if (_kind == LabKind.hardware) ...[
        const SizedBox(height: 24),
        const CircuitExperiment(),
      ],
      if (!{
        'flutter',
        'git',
        'docker',
        'linux',
      }.contains(widget.course.id)) ...[
        const SizedBox(height: 24),
        DataPlotPanel(
          initialCsv: _draft.plotCsv,
          onChanged: (value) {
            _draft.plotCsv = value;
            _save();
          },
        ),
      ],
      const SizedBox(height: 24),
      StudioPanel(
        accent: AdventureColors.success,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Evidence & self-review',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            const Text(
              'These are your own checks, not an automatically verified grade. Record actual observations; leave a check unset until you have tested it.',
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < _practice.checks.length; i++)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_practice.checks[i]),
                value: _draft.checks.contains(i),
                onChanged: (checked) {
                  setState(() {
                    if (checked == true) {
                      _draft.checks.add(i);
                    } else {
                      _draft.checks.remove(i);
                    }
                    _draft.reviewed = false;
                  });
                  _save();
                },
              ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('practice-evidence'),
              controller: _evidence,
              minLines: 3,
              maxLines: 8,
              decoration: const InputDecoration(
                labelText:
                    'What did you observe? Include results and an explanation.',
              ),
              onChanged: (text) {
                setState(() {
                  _draft.evidence = text;
                  _draft.reviewed = false;
                });
                _save();
              },
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed:
                  _draft.checks.length == _practice.checks.length &&
                      _draft.evidence.trim().length >= 10
                  ? () {
                      setState(() => _draft.reviewed = true);
                      _save();
                    }
                  : null,
              icon: const Icon(Icons.bookmark_added_outlined),
              label: const Text('Save practice self-review'),
            ),
            if (_draft.reviewed)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                  'Self-review saved locally · Not an official assessment',
                  style: TextStyle(color: AdventureColors.success),
                ),
              ),
          ],
        ),
      ),
    ],
  );
  Widget _editorPanel(BuildContext context) => StudioPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Your source files',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final name in _draft.files.keys)
              ChoiceChip(
                label: Text(name),
                selected: _file == name,
                onSelected: (_) => setState(() {
                  _file = name;
                  _editor.text = _draft.files[name]!;
                }),
              ),
            ActionChip(
              label: const Text('Add file'),
              avatar: const Icon(Icons.add, size: 18),
              onPressed: _addFile,
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 380,
          child: TextField(
            key: const ValueKey('practice-editor'),
            controller: _editor,
            expands: true,
            minLines: null,
            maxLines: null,
            maxLength: 30000,
            autocorrect: false,
            enableSuggestions: false,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 13,
              height: 1.7,
            ),
            decoration: InputDecoration(
              labelText: _file,
              alignLabelWithHint: true,
            ),
            onChanged: (text) {
              setState(() {
                _draft.files[_file] = text;
                _draft.reviewed = false;
              });
              _save();
            },
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          children: [
            TextButton.icon(
              onPressed: _copy,
              icon: const Icon(Icons.copy),
              label: const Text('Copy file'),
            ),
            const Chip(label: Text('Draft saved locally')),
          ],
        ),
        if (widget.studio.notice != null)
          Text(
            widget.studio.notice!,
            style: const TextStyle(color: AdventureColors.gold),
          ),
      ],
    ),
  );
  Widget _labPanel(BuildContext context) => StudioPanel(
    accent: AdventureColors.cyan,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(switch (_kind) {
          LabKind.robotics => 'Robot viewport',
          LabKind.ros => 'Two-machine workspace',
          LabKind.flutter => 'App preview',
          LabKind.hardware => 'Circuit workspace',
          LabKind.computer => 'Computer sessions',
          LabKind.programming => 'Output & rendered project',
        }, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 14),
        if (_kind == LabKind.robotics) ...[
          const Text(
            'Choose a base, sensor suite, and task. Write controller code beside the 3D viewport. Manual kinematics work locally; running your source against the robot requires an execution adapter.',
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () async {
              await Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => RobotLabScreen(
                    studio: widget.studio,
                    courseId: widget.course.id,
                  ),
                ),
              );
              if (mounted) {
                setState(() => _editor.text = _draft.files[_file] ?? '');
              }
            },
            icon: const Icon(Icons.view_in_ar),
            label: const Text('Open robot & code workspace'),
          ),
        ],
        if (_kind == LabKind.ros || _kind == LabKind.computer) ...[
          const Text(
            'Configure and save your source and command notebooks here. The machine sessions below need a provisioned runtime; they are not connected virtual machines.',
          ),
          const SizedBox(height: 16),
          for (final name in [
            'VM A · publisher / client',
            'VM B · subscriber / server',
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AdventureColors.night,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AdventureColors.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(color: AdventureColors.gold),
                    ),
                    const SizedBox(height: 10),
                    const SelectableText(
                      'Session: not provisioned\nTerminal: awaiting runtime\nNetwork: private-lab (requested)',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        height: 1.7,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (_kind == LabKind.ros)
            const Text(
              'Edit network.yaml to define the ROS domain IDs. Topic traffic and message inspection will appear after both machines are connected.',
            ),
        ],
        if (_kind == LabKind.flutter) ...[
          const Icon(
            Icons.phone_android,
            size: 56,
            color: AdventureColors.violet,
          ),
          const SizedBox(height: 12),
          const Text(
            'Write your Flutter app in main.dart. A rendered app needs a Flutter compiler/runner. You can copy the file to DartPad to run it now; its edits and output are separate from this saved workspace.',
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => _openExternal('https://dartpad.dev/'),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Open DartPad'),
          ),
        ],
        if (_kind == LabKind.programming) ...[
          const Icon(Icons.terminal, size: 48, color: AdventureColors.cyan),
          const SizedBox(height: 12),
          const Text(
            'Build your own project files. Console output, visual rendering, plots, or inference results belong here when a compatible runner is connected. This frontend does not execute the source or invent output.',
          ),
          const SizedBox(height: 16),
          const OutlinedButton(
            onPressed: null,
            child: Text('Run · execution service required'),
          ),
        ],
        if (_kind == LabKind.hardware) ...[
          const Text(
            'Build your circuit inside Learnable. Choose a board, choose from ten component models, connect pins, and inspect calculated currents and voltages. Run your own GPIO sequence and watch the trace.',
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () async {
              await Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => CircuitLabScreen(
                    studio: widget.studio,
                    courseId: widget.course.id,
                  ),
                ),
              );
              if (mounted) {
                setState(() => _editor.text = _draft.files[_file] ?? '');
              }
            },
            icon: const Icon(Icons.electrical_services),
            label: const Text('Open circuit simulator'),
          ),
          const SizedBox(height: 12),
          const Text(
            'The local simulator supports DC components and Learnable GPIO scripts. Full C/C++ firmware execution, MCU peripherals, and additional component models are still to be implemented.',
          ),
        ],
      ],
    ),
  );
}

class _NewLabFile extends StatefulWidget {
  const _NewLabFile();
  @override
  State<_NewLabFile> createState() => _NewLabFileState();
}

class _NewLabFileState extends State<_NewLabFile> {
  final _name = TextEditingController();
  String? _error;
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (!RegExp(r'^[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,79}$').hasMatch(name)) {
      setState(
        () => _error = 'Use a simple filename, such as main.py or main.cpp.',
      );
      return;
    }
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Add a source file'),
    content: TextField(
      controller: _name,
      autofocus: true,
      decoration: InputDecoration(labelText: 'Filename', errorText: _error),
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Add file')),
    ],
  );
}
