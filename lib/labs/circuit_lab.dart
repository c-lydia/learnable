import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../design_system/adventure_theme.dart';
import '../preview/studio.dart';
import 'circuit_model.dart';
import 'component_library.dart';
import 'signal_plot.dart';

class CircuitLabScreen extends StatefulWidget {
  const CircuitLabScreen({
    super.key,
    required this.studio,
    required this.courseId,
  });
  final PreviewStudio studio;
  final String courseId;
  @override
  State<CircuitLabScreen> createState() => _CircuitLabScreenState();
}

class _CircuitLabScreenState extends State<CircuitLabScreen>
    with WidgetsBindingObserver {
  late final _draft = widget.studio.labFor(widget.courseId);
  late final CircuitModel _model;
  late CircuitResult _result;
  late final TextEditingController _code;
  final _camera = TransformationController();
  final List<Offset> _samples = [];
  String? _pending, _selected, _scriptError;
  String _probe = 'L2:A';
  Timer? _timer;
  List<GpioInstruction> _program = [];
  int _pc = 0, _wait = 0, _ticks = 0;
  bool _running = false, _viewReady = false;
  double _fitScale = 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    try {
      _model = _draft.circuit.isEmpty
          ? CircuitModel.example()
          : CircuitModel.fromJson(_draft.circuit);
    } catch (_) {
      _model = CircuitModel.example();
    }
    _model.board = _draft.board;
    _result = _model.solve();
    if (!_model.pins.contains(_probe)) _probe = 'board:D2';
    _code = TextEditingController(
      text: _draft.files['sequence.gpio'] ?? defaultGpioScript,
    );
  }

  void _save() {
    _draft.circuit = _model.toJson();
    _draft.board = _model.board;
    _draft.files['sequence.gpio'] = _code.text;
    _draft.reviewed = false;
    widget.studio.saveLab();
  }

  void _change(VoidCallback action) {
    _stop();
    setState(() {
      action();
      _result = _model.solve();
      _samples.clear();
      _ticks = 0;
    });
    _save();
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    if (mounted) setState(() => _running = false);
  }

  void _start() {
    try {
      _program = parseGpioScript(_code.text);
    } on FormatException catch (e) {
      setState(() => _scriptError = e.message);
      return;
    }
    _pc = 0;
    _wait = 0;
    _ticks = 0;
    _samples.clear();
    setState(() {
      _running = true;
      _scriptError = null;
    });
    _save();
    _advance();
    if (_running) {
      _timer = Timer.periodic(
        const Duration(milliseconds: 20),
        (_) => _advance(),
      );
    }
  }

  void _advance() {
    if (_wait <= 0) {
      // Parsing requires a WAIT, so every pass reaches a bounded yield point.
      for (var n = 0; n < _program.length; n++) {
        final instruction = _program[_pc];
        _pc = (_pc + 1) % _program.length;
        if (instruction.pin != null) {
          _model.outputs[instruction.pin!] = instruction.high;
        }
        if (instruction.waitMs > 0) {
          _wait = instruction.waitMs;
          break;
        }
      }
    }
    _result = _model.solve();
    if (_result.error != null) {
      _stop();
      return;
    }
    final voltage = _result.voltages[_probe];
    if (voltage != null) _samples.add(Offset(_ticks * .02, voltage));
    if (_samples.length > 500) _samples.removeAt(0);
    _wait -= 20;
    _ticks++;
    setState(() {});
  }

  void _pin(String pin) {
    _change(() {
      _probe = pin;
      if (_pending != null && _pending != pin) {
        _model.connect(_pending!, pin);
        _pending = null;
      } else {
        _pending = _pending == pin ? null : pin;
      }
    });
  }

  Future<void> _addComponent() async {
    _stop();
    final selection = await showDialog<ComponentSelection>(
      context: context,
      builder: (_) =>
          ComponentLibraryDialog(studio: widget.studio, describe: _description),
    );
    if (!mounted) return;
    setState(() {});
    if (selection == null) return;
    if (_model.parts.length >= 24) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'This circuit is full. Remove a component to place another.',
          ),
        ),
      );
      return;
    }
    try {
      _change(
        () => _selected = selection.definition != null
            ? _model.addCustom(selection.definition!).id
            : _model.add(selection.kind!).id,
      );
    } on StateError catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  String _description(CircuitPartKind kind) => switch (kind) {
    CircuitPartKind.resistor => '10 Ω–1 MΩ · adjustable resistance',
    CircuitPartKind.led => 'Anode A → cathode B · 2 V drop + 20 Ω',
    CircuitPartKind.switchContact => 'Toggle an open or closed contact',
    CircuitPartKind.pushButton => 'Momentary contact · hold to close',
    CircuitPartKind.potentiometer => 'Three terminals · adjustable W wiper',
    CircuitPartKind.diode => 'Anode A → cathode B · 0.7 V drop + 1 Ω',
    CircuitPartKind.photoresistor =>
      'Adjust light · 10 kΩ at 100 lux, exponent 0.7',
    CircuitPartKind.thermistor =>
      'Adjust temperature · 10 kΩ at 25 °C, B = 3950 K',
    CircuitPartKind.voltmeter => 'Measure A minus B · 1 TΩ input resistance',
    CircuitPartKind.ammeter => 'Insert in series · 0.01 Ω shunt',
    CircuitPartKind.custom => 'Your saved DC component definition',
  };

  String _readout(CircuitPart p, double current) => switch (p.kind) {
    CircuitPartKind.custom => '${p.pinNames.length} pins · DC network',
    CircuitPartKind.resistor => '${p.resistance.round()} Ω',
    CircuitPartKind.potentiometer => 'W ${(p.level * 100).round()}%',
    CircuitPartKind.photoresistor => '${p.level.round()} lux',
    CircuitPartKind.thermistor => '${p.level.toStringAsFixed(1)} °C',
    CircuitPartKind.switchContact ||
    CircuitPartKind.pushButton => p.closed ? 'Closed' : 'Open',
    CircuitPartKind.voltmeter =>
      _result.voltages.containsKey('${p.id}:A') &&
              _result.voltages.containsKey('${p.id}:B')
          ? '${(_result.voltages['${p.id}:A']! - _result.voltages['${p.id}:B']!).toStringAsFixed(3)} V'
          : 'Floating',
    _ => '${(current * 1000).toStringAsFixed(2)} mA',
  };

  void _press(CircuitPart part, bool pressed) {
    setState(() {
      part.closed = pressed;
      _result = _model.solve();
    });
    _save();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _code.dispose();
    _camera.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Learnable circuit lab')),
    body: AdventureBackdrop(
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, size) {
            final canvas = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: _addComponent,
                        icon: const Icon(Icons.add),
                        label: Text(
                          'Add component · ${CircuitPartKind.values.length - 1 + widget.studio.customComponents.length}',
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _camera.value =
                            Matrix4.diagonal3Values(_fitScale, _fitScale, 1),
                        icon: const Icon(Icons.center_focus_strong),
                        label: const Text('Reset view'),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    _pending == null
                        ? 'Tap two pins to wire them. Drag components to arrange your circuit; pinch to zoom.'
                        : 'Connecting $_pending · tap another pin, or tap it again to cancel.',
                    style: const TextStyle(color: AdventureColors.gold),
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: ClipRect(
                    child: LayoutBuilder(
                      builder: (context, viewport) {
                        _fitScale = math
                            .min(
                              viewport.maxWidth / 1000,
                              viewport.maxHeight / 650,
                            )
                            .clamp(.3, 1);
                        if (!_viewReady) {
                          _viewReady = true;
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted) {
                              _camera.value = Matrix4.diagonal3Values(
                                _fitScale,
                                _fitScale,
                                1,
                              );
                            }
                          });
                        }
                        return InteractiveViewer(
                          transformationController: _camera,
                          constrained: false,
                          minScale: .3,
                          maxScale: 2,
                          boundaryMargin: const EdgeInsets.all(100),
                          child: MediaQuery(
                            data: MediaQuery.of(context)
                                .copyWith(textScaler: TextScaler.noScaling),
                            child: SizedBox(
                              width: 1000,
                              height: 650,
                              child: Stack(
                                children: [
                                  Positioned.fill(
                                    child: CustomPaint(
                                      painter: _CircuitWires(_model, _result),
                                    ),
                                  ),
                                  Positioned(
                                    left: 40,
                                    top: 170,
                                    child: _board(),
                                  ),
                                  for (final p in _model.parts)
                                    Positioned(
                                      left: p.x,
                                      top: p.y,
                                      child: _component(p),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                if (_result.error != null)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      _result.error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            );
            final tools = Padding(
              padding: const EdgeInsets.all(16),
              child: _tools(),
            );
            if (size.maxWidth >= 1100 &&
                MediaQuery.textScalerOf(context).scale(1) < 1.5) {
              return Row(
                children: [
                  Expanded(child: canvas),
                  SizedBox(
                    width: 390,
                    child: SingleChildScrollView(child: tools),
                  ),
                ],
              );
            }
            return SingleChildScrollView(
              child: Column(
                children: [
                  SizedBox(height: 570, child: canvas),
                  tools,
                ],
              ),
            );
          },
        ),
      ),
    ),
  );

  Widget _board() => SizedBox(
    width: 180,
    height: 230,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          right: 16,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF254B51),
              border: Border.all(color: AdventureColors.success),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.memory,
                  size: 40,
                  color: AdventureColors.parchment,
                ),
                const SizedBox(height: 8),
                Text(
                  _model.board,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                Text(
                  '${_model.supply} V\nVirtual GPIO',
                  style: const TextStyle(
                    color: AdventureColors.success,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
        for (var i = 0; i < 4; i++)
          Positioned(
            right: 0,
            top: 35 + i * 45.0,
            child: _pinButton('board:${['VCC', 'GND', 'D2', 'D3'][i]}'),
          ),
      ],
    ),
  );

  Widget _pinButton(String id) => Tooltip(
    message:
        '$id · ${_result.voltages[id]?.toStringAsFixed(3) ?? "floating"} V',
    child: Semantics(
      label: 'Connect $id',
      button: true,
      child: InkWell(
        key: ValueKey('pin-$id'),
        onTap: () => _pin(id),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _pending == id
                ? AdventureColors.gold
                : AdventureColors.night,
            shape: BoxShape.circle,
            border: Border.all(color: AdventureColors.gold, width: 2),
          ),
          child: Text(
            id.split(':').last,
            style: TextStyle(
              fontSize: 10,
              color: _pending == id
                  ? AdventureColors.night
                  : AdventureColors.gold,
            ),
          ),
        ),
      ),
    ),
  );

  Widget _component(CircuitPart part) {
    final current = _result.currents[part.id] ?? 0;
    return SizedBox(
      width: 160,
      height: _partHeight(part),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            left: 20,
            right: 20,
            bottom: part.kind == CircuitPartKind.potentiometer ? 24 : 0,
            child: GestureDetector(
              onTap: () => setState(() => _selected = part.id),
              onPanUpdate: (d) {
                setState(() {
                  part.x = (part.x + d.delta.dx).clamp(220, 820);
                  part.y = (part.y + d.delta.dy).clamp(
                    20,
                    math.min(500, 630 - _partHeight(part)),
                  );
                });
              },
              onPanEnd: (_) => _save(),
              child: Container(
                key: ValueKey('component-${part.id}'),
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AdventureColors.panel,
                  border: Border.all(
                    color: _selected == part.id
                        ? AdventureColors.gold
                        : AdventureColors.line,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Text(
                      '${part.id} · ${part.label}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11),
                    ),
                    Expanded(
                      child: CustomPaint(
                        size: const Size(100, 50),
                        painter: _PartSymbol(part, current),
                      ),
                    ),
                    Text(
                      _readout(part, current),
                      style: const TextStyle(
                        color: AdventureColors.muted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (part.definition != null)
            for (var i = 0; i < part.pinNames.length; i++)
              Positioned(
                left: i < (part.pinNames.length + 1) ~/ 2 ? 0 : 120,
                top: 20 + (i % ((part.pinNames.length + 1) ~/ 2)) * 40.0,
                child: _pinButton('${part.id}:${part.pinNames[i]}'),
              )
          else ...[
            Positioned(left: 0, top: 38, child: _pinButton('${part.id}:A')),
            Positioned(right: 0, top: 38, child: _pinButton('${part.id}:B')),
            if (part.kind == CircuitPartKind.potentiometer)
              Positioned(
                left: 60,
                bottom: 0,
                child: _pinButton('${part.id}:W'),
              ),
          ],
        ],
      ),
    );
  }

  Widget _tools() {
    final part = _model.parts.where((p) => p.id == _selected).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Build. Wire. Observe.',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 12),
        const Text(
          'Choose a built-in component or create your own DC network in the component library. Wire it and inspect the result. Board choices set supply voltage; they do not emulate an MCU.',
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: _model.board,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Board'),
          items: [
            'Arduino Uno',
            'ESP32',
            'Raspberry Pi Pico',
          ].map((b) => DropdownMenuItem(value: b, child: Text(b))).toList(),
          onChanged: (v) {
            if (v != null) _change(() => _model.board = v);
          },
        ),
        for (final pin in _model.outputs.keys)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('$pin output'),
            subtitle: Text(
              _model.outputs[pin]! ? 'HIGH · ${_model.supply} V' : 'LOW · 0 V',
            ),
            value: _model.outputs[pin]!,
            onChanged: (v) => _change(() => _model.outputs[pin] = v),
          ),
        if (part != null) ...[
          const Divider(height: 28),
          Text(
            'Selected: ${part.id} · ${part.label}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(
            _description(part.kind),
            style: const TextStyle(color: AdventureColors.muted, fontSize: 12),
          ),
          if (part.kind == CircuitPartKind.potentiometer) ...[
            Text('Wiper A → B: ${(part.level * 100).round()}%'),
            Slider(
              key: const ValueKey('potentiometer-level'),
              value: part.level.clamp(0, 1),
              onChanged: (v) => _change(() => part.level = v),
            ),
          ],
          if (part.kind == CircuitPartKind.photoresistor) ...[
            Text(
              'Illumination: ${part.level.round()} lux · ${part.sensorResistance.round()} Ω',
            ),
            Slider(
              key: const ValueKey('light-level'),
              value: math.log(part.level.clamp(1, 10000)) / math.ln10,
              min: 0,
              max: 4,
              onChanged: (v) =>
                  _change(() => part.level = math.pow(10, v).toDouble()),
            ),
          ],
          if (part.kind == CircuitPartKind.thermistor) ...[
            Text(
              'Temperature: ${part.level.toStringAsFixed(1)} °C · ${part.sensorResistance.round()} Ω',
            ),
            Slider(
              key: const ValueKey('temperature-level'),
              value: part.level.clamp(-20, 100),
              min: -20,
              max: 100,
              onChanged: (v) => _change(() => part.level = v),
            ),
          ],
          if (part.kind == CircuitPartKind.pushButton)
            Semantics(
              button: true,
              label: 'Hold push button',
              child: GestureDetector(
                key: const ValueKey('hold-push-button'),
                onTapDown: (_) => _press(part, true),
                onTapUp: (_) => _press(part, false),
                onTapCancel: () => _press(part, false),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  margin: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: part.closed
                        ? AdventureColors.gold
                        : AdventureColors.raised,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    part.closed ? 'Pressed' : 'Hold to press',
                    style: TextStyle(
                      color: part.closed
                          ? AdventureColors.night
                          : AdventureColors.ink,
                    ),
                  ),
                ),
              ),
            ),
          if (part.kind == CircuitPartKind.resistor ||
              part.kind == CircuitPartKind.potentiometer) ...[
            Text('Resistance: ${part.resistance.round()} Ω'),
            Slider(
              key: const ValueKey('component-resistance'),
              value: math.log(part.resistance) / math.ln10,
              min: 1,
              max: 6,
              onChanged: (v) =>
                  _change(() => part.resistance = math.pow(10, v).toDouble()),
            ),
          ],
          if (part.kind == CircuitPartKind.switchContact)
            SwitchListTile(
              title: const Text('Contact closed'),
              value: part.closed,
              onChanged: (v) => _change(() => part.closed = v),
            ),
          if (part.definition == null)
            Text(
              'Current A → ${part.kind == CircuitPartKind.potentiometer ? "W" : "B"}: ${((_result.currents[part.id] ?? 0) * 1000).toStringAsFixed(3)} mA',
            ),
          if (part.definition != null) ...[
            const SizedBox(height: 12),
            SelectableText(
              part.definition!.source,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
            for (final pin in part.pinNames)
              Text(
                '$pin: ${_result.voltages['${part.id}:$pin']?.toStringAsFixed(3) ?? "floating"} V',
              ),
            for (var i = 0; i < part.definition!.branches.length; i++)
              Text(
                'Branch ${i + 1}: ${((_result.currents['${part.id}/${i + 1}'] ?? 0) * 1000).toStringAsFixed(3)} mA',
              ),
            const SizedBox(height: 8),
            const Text(
              'This placed copy keeps its definition. Edit the library definition to change future copies.',
              style: TextStyle(fontSize: 12, color: AdventureColors.muted),
            ),
          ],
          TextButton.icon(
            onPressed: () => _change(() {
              _model.remove(part.id);
              _selected = null;
              _pending = null;
              if (!_model.pins.contains(_probe)) _probe = 'board:D2';
            }),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Remove component'),
          ),
        ],
        if (_model.parts.any(
          (p) =>
              p.kind == CircuitPartKind.led &&
              (_result.currents[p.id] ?? 0) > .02,
        ))
          const Text(
            'LED current exceeds 20 mA. Increase series resistance. This ideal model does not simulate component damage.',
            style: TextStyle(color: AdventureColors.gold),
          ),
        if (_result.floating.isNotEmpty)
          const Text(
            'Some pins are floating. Connect a complete circuit to measure them.',
            style: TextStyle(color: AdventureColors.gold),
          ),
        const Divider(height: 28),
        Text('GPIO code', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        const Text(
          'Write a repeating sequence with SET D2 HIGH/LOW, SET D3 HIGH/LOW, and WAIT milliseconds. This Learnable teaching language controls the circuit locally. It is not C/C++ firmware.',
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('gpio-code'),
          controller: _code,
          minLines: 6,
          maxLines: 12,
          maxLength: 20000,
          autocorrect: false,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          decoration: InputDecoration(
            labelText: 'sequence.gpio',
            errorText: _scriptError,
            errorMaxLines: 4,
          ),
          onChanged: (_) {
            _stop();
            _save();
          },
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: _running ? _stop : _start,
              icon: Icon(_running ? Icons.stop : Icons.play_arrow),
              label: Text(_running ? 'Stop sequence' : 'Run GPIO code'),
            ),
            Text(
              '${(_ticks * .02).toStringAsFixed(2)} s · ${_running ? "Running" : "Stopped"}',
            ),
          ],
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          key: ValueKey(_probe),
          initialValue: _probe,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Voltage probe'),
          items: _model.pins
              .map((p) => DropdownMenuItem(value: p, child: Text(p)))
              .toList(),
          onChanged: (v) {
            if (v != null) {
              setState(() {
                _probe = v;
                _samples.clear();
              });
            }
          },
        ),
        const SizedBox(height: 10),
        Text(
          '$_probe: ${_result.voltages[_probe]?.toStringAsFixed(3) ?? "undefined"} V',
        ),
        const SizedBox(height: 10),
        SignalPlot(
          samples: List.of(_samples),
          xLabel: 'time (s)',
          yLabel: '$_probe (V)',
        ),
        const Divider(height: 28),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text('Wires · ${_model.wires.length}'),
          children: [
            for (final wire in List.of(_model.wires))
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '${wire.$1} → ${wire.$2}',
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: IconButton(
                  tooltip: 'Disconnect ${wire.$1} to ${wire.$2}',
                  onPressed: () => _change(() => _model.wires.remove(wire)),
                  icon: const Icon(Icons.link_off),
                ),
              ),
          ],
        ),
        if (widget.studio.notice != null) Text(widget.studio.notice!),
        const SizedBox(height: 16),
        const Text(
          'Circuit and code save locally. C++ firmware drafts remain in the lesson workspace. Full MCU execution and additional component models are not implemented yet.',
          style: TextStyle(color: AdventureColors.muted, fontSize: 12),
        ),
      ],
    );
  }
}

double _partHeight(CircuitPart part) => part.definition != null
    ? math.max(116, ((part.pinNames.length + 1) ~/ 2) * 40.0 + 44)
    : part.kind == CircuitPartKind.potentiometer
    ? 140
    : 116;

bool _pinOnRight(CircuitModel model, String pin) {
  if (pin.startsWith('board:')) return true;
  final split = pin.split(':');
  final part = model.parts.firstWhere((p) => p.id == split.first);
  return part.definition == null
      ? split.last == 'B'
      : part.pinNames.indexOf(split.last) >= (part.pinNames.length + 1) ~/ 2;
}

Offset _pinPosition(CircuitModel model, String pin) {
  final split = pin.split(':');
  if (split.first == 'board') {
    return Offset(
      200,
      225 + ['VCC', 'GND', 'D2', 'D3'].indexOf(split.last) * 45,
    );
  }
  final p = model.parts.firstWhere((p) => p.id == split.first);
  if (p.definition != null) {
    final index = p.pinNames.indexOf(split.last);
    final rows = (p.pinNames.length + 1) ~/ 2;
    return Offset(
      p.x + (index < rows ? 20 : 140),
      p.y + 40 + (index % rows) * 40,
    );
  }
  if (split.last == 'W') return Offset(p.x + 80, p.y + 120);
  return Offset(p.x + (split.last == 'A' ? 20 : 140), p.y + 58);
}

class _CircuitWires extends CustomPainter {
  _CircuitWires(this.model, this.result);
  final CircuitModel model;
  final CircuitResult result;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = AdventureColors.night);
    final dot = Paint()..color = AdventureColors.line.withValues(alpha: .5);
    for (var x = 0.0; x < size.width; x += 20) {
      for (var y = 0.0; y < size.height; y += 20) {
        canvas.drawCircle(Offset(x, y), 1, dot);
      }
    }
    for (final wire in model.wires) {
      final a = _pinPosition(model, wire.$1), b = _pinPosition(model, wire.$2);
      final path = Path()..moveTo(a.dx, a.dy);
      final rightA = _pinOnRight(model, wire.$1);
      final rightB = _pinOnRight(model, wire.$2);
      if (rightA && rightB) {
        final lane = math.max(a.dy, b.dy) + 85;
        path
          ..lineTo(a.dx + 60, a.dy)
          ..lineTo(a.dx + 60, lane)
          ..lineTo(b.dx + 60, lane)
          ..lineTo(b.dx + 60, b.dy)
          ..lineTo(b.dx, b.dy);
      } else {
        path.cubicTo(
          a.dx + (rightA ? 70 : -70),
          a.dy,
          b.dx + (rightB ? 70 : -70),
          b.dy,
          b.dx,
          b.dy,
        );
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = result.error != null
              ? const Color(0xFFFFB4AB)
              : (result.voltages[wire.$1] ?? 0) > .1
              ? AdventureColors.gold
              : AdventureColors.cyan,
      );
    }
  }

  @override
  bool shouldRepaint(_CircuitWires oldDelegate) => true;
}

class _PartSymbol extends CustomPainter {
  _PartSymbol(this.part, this.current);
  final CircuitPart part;
  final double current;
  @override
  void paint(Canvas c, Size size) {
    final y = size.height / 2, w = size.width;
    final p = Paint()
      ..color = AdventureColors.parchment
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    c.drawLine(Offset(0, y), Offset(w * .25, y), p);
    c.drawLine(Offset(w * .75, y), Offset(w, y), p);
    switch (part.kind) {
      case CircuitPartKind.resistor:
      case CircuitPartKind.potentiometer:
      case CircuitPartKind.photoresistor:
      case CircuitPartKind.thermistor:
        c.drawRect(Rect.fromLTWH(w * .25, y - 9, w * .5, 18), p);
        if (part.kind != CircuitPartKind.resistor) {
          c.drawLine(Offset(w * .3, y + 16), Offset(w * .7, y - 16), p);
        }
      case CircuitPartKind.led:
      case CircuitPartKind.diode:
        if (part.kind == CircuitPartKind.led && current > .0001) {
          c.drawCircle(
            Offset(w / 2, y),
            24,
            Paint()
              ..color = AdventureColors.gold.withValues(
                alpha: (current * 35).clamp(.08, .6),
              )
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
          );
        }
        final path = Path()
          ..moveTo(w * .3, y - 13)
          ..lineTo(w * .3, y + 13)
          ..lineTo(w * .65, y)
          ..close();
        c.drawPath(path, p);
        c.drawLine(Offset(w * .65, y - 13), Offset(w * .65, y + 13), p);
        c.drawLine(Offset(w * .65, y), Offset(w * .75, y), p);
      case CircuitPartKind.switchContact:
      case CircuitPartKind.pushButton:
        c.drawCircle(Offset(w * .25, y), 3, p);
        c.drawCircle(Offset(w * .75, y), 3, p);
        c.drawLine(
          Offset(w * .25, y),
          Offset(w * .75, part.closed ? y : y - 18),
          p,
        );
      case CircuitPartKind.custom:
      case CircuitPartKind.voltmeter:
      case CircuitPartKind.ammeter:
        c.drawCircle(Offset(w / 2, y), 18, p);
        final text = TextPainter(
          text: TextSpan(
            text: part.kind == CircuitPartKind.custom
                ? 'DC'
                : part.kind == CircuitPartKind.voltmeter
                ? 'V'
                : 'A',
            style: const TextStyle(
              color: AdventureColors.parchment,
              fontSize: 18,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        text.paint(c, Offset((w - text.width) / 2, y - text.height / 2));
    }
  }

  @override
  bool shouldRepaint(_PartSymbol oldDelegate) => true;
}
