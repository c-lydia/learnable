import 'package:flutter/material.dart';

import '../design_system/adventure_page.dart';
import '../design_system/adventure_theme.dart';
import 'studio.dart';

class ContentStudioScreen extends StatefulWidget {
  const ContentStudioScreen({super.key, required this.studio});
  final PreviewStudio studio;
  @override
  State<ContentStudioScreen> createState() => _ContentStudioScreenState();
}

class _ContentStudioScreenState extends State<ContentStudioScreen> {
  late final _description = TextEditingController(
    text: widget.studio.courseDescription,
  );
  late bool _published = widget.studio.coursePublished;
  bool _saved = false;
  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AdventurePage(
    title: 'Content studio',
    realm: AdventureRealm.library,
    chapter: 'STAFF PREVIEW · COURSE PUBLISHING',
    heading: 'Prepare the next discovery.',
    width: 760,
    children: [
      const PreviewBadge(text: 'LOCAL STAFF SCREEN PREVIEW'),
      const SizedBox(height: 24),
      StudioPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Motor Control Basics',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            const Text('Course v1 · 1 introduction · 1 C++ motor lab'),
            const SizedBox(height: 24),
            TextField(
              controller: _description,
              maxLines: 4,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: 'Catalog description',
              ),
              onChanged: (_) => setState(() => _saved = false),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Visible in preview Library'),
              subtitle: const Text('Existing preview enrollments keep access.'),
              value: _published,
              onChanged: (value) => setState(() {
                _published = value;
                _saved = false;
              }),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                widget.studio.updateCourse(_description.text, _published);
                setState(() => _saved = true);
              },
              child: const Text('Save course preview'),
            ),
            if (_saved)
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: Text(
                  'Preview catalog updated',
                  style: TextStyle(color: AdventureColors.success),
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

class RunMonitorScreen extends StatefulWidget {
  const RunMonitorScreen({super.key, required this.studio});
  final PreviewStudio studio;
  @override
  State<RunMonitorScreen> createState() => _RunMonitorScreenState();
}

class _RunMonitorScreenState extends State<RunMonitorScreen> {
  String _filter = 'All';
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.studio,
    builder: (context, _) {
      final runs = widget.studio.runs
          .where(
            (r) =>
                _filter == 'All' ||
                (_filter == 'Active'
                    ? r.active
                    : r.status == RunStatus.failed ||
                          r.status == RunStatus.timedOut),
          )
          .toList()
          .reversed;
      return AdventurePage(
        title: 'Run monitor',
        realm: AdventureRealm.observatory,
        chapter: 'OPERATOR PREVIEW · EXECUTION SUPPORT',
        heading: 'Keep the workshop moving.',
        children: [
          const PreviewBadge(text: 'LOCAL JOB HISTORY · NO EXECUTION SERVICE'),
          const SizedBox(height: 24),
          Wrap(
            spacing: 8,
            children: ['All', 'Active', 'Errors']
                .map(
                  (f) => ChoiceChip(
                    label: Text(f),
                    selected: _filter == f,
                    onSelected: (_) => setState(() => _filter = f),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 24),
          if (runs.isEmpty)
            const StudioPanel(
              child: Text(
                'No runs match this view. Start an experiment in the Workshop.',
              ),
            ),
          for (final run in runs)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: StudioPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${widget.studio.projects.firstWhere((p) => p.id == run.projectId).name} · ${run.label}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      run.assessment
                          ? 'Assessment preview'
                          : 'Practice preview',
                    ),
                    const SizedBox(height: 12),
                    SelectableText(
                      run.log,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                      ),
                    ),
                    if (run.active)
                      TextButton.icon(
                        onPressed: () => widget.studio.cancel(run),
                        icon: const Icon(Icons.stop),
                        label: const Text('Cancel run'),
                      ),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}
