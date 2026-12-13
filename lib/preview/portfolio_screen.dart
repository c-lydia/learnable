import 'package:flutter/material.dart';

import '../design_system/adventure_page.dart';
import '../design_system/adventure_theme.dart';
import 'studio.dart';
import 'workshop_screens.dart';

Future<void> showPublishDialog(
  BuildContext context,
  PreviewStudio studio,
  StudioProject project,
) async {
  if (project.snapshots.isEmpty) studio.snapshot(project);
  final published = await showDialog<bool>(
    context: context,
    builder: (_) => _PublicationDialog(studio: studio, project: project),
  );
  if (published == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text(
          'Added to your local portfolio preview. Nothing was posted online.',
        ),
        action: SnackBarAction(
          label: 'View',
          onPressed: () => Navigator.of(context).push<void>(
            MaterialPageRoute(builder: (_) => PortfolioScreen(studio: studio)),
          ),
        ),
      ),
    );
  }
}

class PortfolioScreen extends StatelessWidget {
  const PortfolioScreen({super.key, required this.studio});
  final PreviewStudio studio;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: studio,
    builder: (context, _) => AdventurePage(
      title: 'Portfolio',
      realm: AdventureRealm.beacon,
      chapter: 'THE BEACON · YOUR SELECTED WORK',
      heading: 'Let your ideas shine.',
      children: [
        const PreviewBadge(
          text: 'LOCAL SHOWCASE · NOTHING IS PUBLISHED ONLINE',
        ),
        const SizedBox(height: 16),
        const Text(
          'Choose a source snapshot and the files you want to show. Your working drafts stay outside the showcase.',
        ),
        const SizedBox(height: 24),
        if (studio.portfolio.isEmpty)
          StudioPanel(
            accent: AdventureColors.success,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.flare, size: 48, color: AdventureColors.gold),
                const SizedBox(height: 16),
                Text(
                  'Your beacon is waiting.',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Open a project and select Portfolio preview to prepare your first entry.',
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => ProjectsScreen(studio: studio),
                    ),
                  ),
                  icon: const Icon(Icons.construction),
                  label: const Text('Open workshop'),
                ),
              ],
            ),
          ),
        for (final entry in studio.portfolio.reversed)
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: StudioPanel(
              accent: AdventureColors.success,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'MOTOR CONTROL · C++',
                    style: TextStyle(color: AdventureColors.cyan, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    entry.title,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    entry.description.isEmpty
                        ? 'A small experiment in turning code into motion.'
                        : entry.description,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${entry.files.length} selected files · Fixed source snapshot',
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _view(context, entry),
                        icon: const Icon(Icons.visibility_outlined),
                        label: const Text('View showcase'),
                      ),
                      TextButton(
                        onPressed: () => studio.unpublish(entry),
                        child: const Text('Remove from preview'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
  void _view(BuildContext context, PortfolioEntry entry) {
    final project = studio.projects.firstWhere((p) => p.id == entry.projectId);
    final source = project.snapshots.firstWhere(
      (s) => s.id == entry.snapshotId,
    );
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => AdventurePage(
          title: 'Project showcase',
          realm: AdventureRealm.beacon,
          chapter: 'PORTFOLIO PREVIEW · SNAPSHOT REVISION ${source.revision}',
          heading: entry.title,
          children: [
            Text(entry.description),
            const SizedBox(height: 24),
            for (final file in entry.files)
              Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: StudioPanel(
                  accent: AdventureColors.success,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        file,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const Divider(height: 32),
                      SelectableText(
                        source.files[file]!,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 13,
                          height: 1.6,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PublicationDialog extends StatefulWidget {
  const _PublicationDialog({required this.studio, required this.project});
  final PreviewStudio studio;
  final StudioProject project;
  @override
  State<_PublicationDialog> createState() => _PublicationDialogState();
}

class _PublicationDialogState extends State<_PublicationDialog> {
  late SourceSnapshot _source = widget.project.snapshots.last;
  late final _title = TextEditingController(text: widget.project.name);
  final _description = TextEditingController();
  final Set<String> _files = {'controller.cpp'};
  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Prepare your portfolio entry'),
    content: SizedBox(
      width: 520,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'This adds an entry to the local showcase only. Select exactly which files to include.',
            ),
            const SizedBox(height: 20),
            DropdownButtonFormField<String>(
              initialValue: _source.id,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Source snapshot'),
              items: widget.project.snapshots
                  .map(
                    (s) => DropdownMenuItem(
                      value: s.id,
                      child: Text(
                        'Snapshot ${widget.project.snapshots.indexOf(s) + 1} · revision ${s.revision}',
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (id) => setState(() {
                _source = widget.project.snapshots.firstWhere(
                  (s) => s.id == id,
                );
                _files.removeWhere((file) => !_source.files.containsKey(file));
              }),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _title,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'Showcase title'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _description,
              maxLines: 3,
              maxLength: 400,
              decoration: const InputDecoration(
                labelText: 'What did you explore?',
              ),
            ),
            const SizedBox(height: 12),
            for (final file in _source.files.keys)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(file),
                subtitle: Text(
                  '${_source.files[file]!.length} characters in this snapshot',
                ),
                value: _files.contains(file),
                onChanged: (value) => setState(() {
                  if (value == true) {
                    _files.add(file);
                  } else {
                    _files.remove(file);
                  }
                }),
              ),
            const SizedBox(height: 12),
            const Text(
              'The rest of your project remains private. Later edits do not change this entry.',
              style: TextStyle(color: AdventureColors.muted),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _files.isEmpty
            ? null
            : () {
                widget.studio.publish(
                  widget.project,
                  _source,
                  _title.text,
                  _description.text,
                  _files.toList(),
                );
                Navigator.of(context).pop(true);
              },
        child: const Text('Add to preview portfolio'),
      ),
    ],
  );
}
