import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design_system/adventure_theme.dart';
import '../preview/studio.dart';
import 'circuit_model.dart';
import 'custom_component.dart';

class ComponentSelection {
  const ComponentSelection.builtIn(this.kind) : definition = null;
  const ComponentSelection.custom(this.definition) : kind = null;
  final CircuitPartKind? kind;
  final CustomComponentDefinition? definition;
}

class ComponentLibraryDialog extends StatelessWidget {
  const ComponentLibraryDialog({
    super.key,
    required this.studio,
    required this.describe,
  });
  final PreviewStudio studio;
  final String Function(CircuitPartKind) describe;

  Future<void> _edit(
    BuildContext context, {
    String? id,
    CustomComponentDefinition? initial,
  }) async {
    final definition = await showDialog<CustomComponentDefinition>(
      context: context,
      builder: (_) => CustomComponentEditor(initial: initial),
    );
    if (definition == null || !context.mounted) return;
    studio.saveCustomComponent(definition, id: id);
    if (id == null) {
      Navigator.pop(context, ComponentSelection.custom(definition));
    }
  }

  Future<void> _import(BuildContext context) async {
    final definition = await showDialog<CustomComponentDefinition>(
      context: context,
      builder: (_) => const _ImportComponent(),
    );
    if (definition != null && context.mounted) {
      await _edit(context, initial: definition);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: studio,
    builder: (context, _) => AlertDialog(
      title: const Text('Component library'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () => _edit(context),
                    icon: const Icon(Icons.add_box_outlined),
                    label: const Text('Create component'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _import(context),
                    icon: const Icon(Icons.input),
                    label: const Text('Import JSON'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'My components · ${studio.customComponents.length}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              const Text(
                'Create reusable DC components with your own pins and resistor/diode networks. Saved in your local profile and available in every circuit lab.',
                style: TextStyle(fontSize: 12, color: AdventureColors.muted),
              ),
              for (final entry in studio.customComponents.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      OutlinedButton(
                        onPressed: () => Navigator.pop(
                          context,
                          ComponentSelection.custom(entry.value),
                        ),
                        child: Text('Place ${entry.value.name}'),
                      ),
                      Text(
                        entry.value.pins.join(' · '),
                        style: const TextStyle(fontSize: 12),
                      ),
                      Wrap(
                        children: [
                          TextButton(
                            onPressed: () => _edit(
                              context,
                              id: entry.key,
                              initial: entry.value,
                            ),
                            child: const Text('Edit definition'),
                          ),
                          TextButton(
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(
                                  text: const JsonEncoder.withIndent('  ')
                                      .convert(entry.value.toJson()),
                                ),
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Component JSON copied'),
                                  ),
                                );
                              }
                            },
                            child: const Text('Copy JSON'),
                          ),
                          TextButton(
                            onPressed: () =>
                                studio.removeCustomComponent(entry.key),
                            child: const Text('Remove from library'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              if (studio.customComponents.isNotEmpty)
                const Text(
                  'Editing or removing a library definition leaves placed components unchanged.',
                  style: TextStyle(fontSize: 12, color: AdventureColors.muted),
                ),
              const Divider(height: 28),
              Text(
                'Built-in components',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              for (final kind in CircuitPartKind.values.where(
                (k) => k != CircuitPartKind.custom,
              ))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    kind.label,
                    style: const TextStyle(color: AdventureColors.gold),
                  ),
                  subtitle: Text(
                    describe(kind),
                    style: const TextStyle(fontSize: 12),
                  ),
                  onTap: () =>
                      Navigator.pop(context, ComponentSelection.builtIn(kind)),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

class CustomComponentEditor extends StatefulWidget {
  const CustomComponentEditor({super.key, this.initial});
  final CustomComponentDefinition? initial;
  @override
  State<CustomComponentEditor> createState() => _CustomComponentEditorState();
}

class _CustomComponentEditorState extends State<CustomComponentEditor> {
  CustomComponentDefinition _definition() => CustomComponentDefinition.create(
    name: _name.text,
    pins: _pins.text.split(','),
    source: _source.text,
  );

  void _save() {
    try {
      Navigator.pop(context, _definition());
    } on FormatException {
      setState(() {});
    }
  }

  late final _name = TextEditingController(
    text: widget.initial?.name ?? 'My voltage divider',
  );
  late final _pins = TextEditingController(
    text: widget.initial?.pins.join(', ') ?? 'IN, OUT, GND',
  );
  late final _source = TextEditingController(
    text: widget.initial?.source ?? customComponentExample,
  );
  @override
  void dispose() {
    _name.dispose();
    _pins.dispose();
    _source.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    CustomComponentDefinition? valid;
    String? error;
    try {
      valid = _definition();
    } on FormatException catch (e) {
      error = e.message;
    }
    return AlertDialog(
      title: Text(
        widget.initial == null
            ? 'Create your component'
            : 'Component definition',
      ),
      content: SizedBox(
        width: 540,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Define a DC network that the simulator can calculate. Resistors and piecewise diodes are supported; firmware, logic chips, and time-dependent models are not supported here yet.',
              ),
              const SizedBox(height: 16),
              TextField(
                key: const ValueKey('custom-name'),
                controller: _name,
                maxLength: 40,
                decoration: const InputDecoration(labelText: 'Component name'),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('custom-pins'),
                controller: _pins,
                maxLength: 80,
                decoration: const InputDecoration(
                  labelText: 'Pins · comma separated',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              const SelectableText(
                'R pin1 pin2 resistance_ohms\nD anode cathode forward_volts series_ohms\n\nExample: D OUT GND 2 20\nPin names are case-sensitive. Use # for comments.',
                style: TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
              const SizedBox(height: 16),
              TextField(
                key: const ValueKey('custom-model'),
                controller: _source,
                minLines: 5,
                maxLines: 10,
                maxLength: 6000,
                autocorrect: false,
                enableSuggestions: false,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                decoration: const InputDecoration(
                  labelText: 'Electrical model',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Text(
                  error ??
                      '${valid!.pins.length} pins · ${valid.branches.length} branches · Ready to simulate',
                  style: TextStyle(
                    color: error == null
                        ? AdventureColors.success
                        : Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
              if (valid != null) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: valid.pins
                      .map((p) => Chip(label: Text(p)))
                      .toList(),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: valid == null ? null : _save,
          child: const Text('Save component'),
        ),
      ],
    );
  }
}

class _ImportComponent extends StatefulWidget {
  const _ImportComponent();
  @override
  State<_ImportComponent> createState() => _ImportComponentState();
}

class _ImportComponentState extends State<_ImportComponent> {
  final _json = TextEditingController();
  String? _error;
  @override
  void dispose() {
    _json.dispose();
    super.dispose();
  }

  void _read() {
    try {
      if (_json.text.length > 10000) {
        throw const FormatException(
          'Use a definition under 10,000 characters.',
        );
      }
      final json = jsonDecode(_json.text);
      if (json is! Map<String, dynamic>) {
        throw const FormatException('Paste a component JSON object.');
      }
      Navigator.pop(context, CustomComponentDefinition.fromJson(json));
    } on FormatException catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Import component JSON'),
    content: SizedBox(
      width: 540,
      child: SingleChildScrollView(
        child: TextField(
          key: const ValueKey('custom-import'),
          controller: _json,
          minLines: 6,
          maxLines: 12,
          maxLength: 10000,
          decoration: InputDecoration(
            labelText: 'Paste exported component JSON',
            errorText: _error,
            errorMaxLines: 5,
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _read, child: const Text('Review component')),
    ],
  );
}
