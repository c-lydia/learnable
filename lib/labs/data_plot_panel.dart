import 'package:flutter/material.dart';

import '../design_system/adventure_page.dart';
import '../design_system/adventure_theme.dart';
import 'signal_plot.dart';

/// Two numeric CSV columns, optionally preceded by a header naming the axes.
/// Restrict input to finite, ordered observations so the line is meaningful.
class PlotData {
  const PlotData(this.samples, this.xLabel, this.yLabel);
  final List<Offset> samples;
  final String xLabel, yLabel;

  factory PlotData.parse(String source) {
    final samples = <Offset>[];
    var xLabel = 'x', yLabel = 'value';
    final lines = source.split('\n');
    var first = true;
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) continue;
      final cells = line.split(',').map((s) => s.trim()).toList();
      if (cells.length != 2) {
        throw FormatException('Line ${i + 1}: use exactly two columns.');
      }
      final x = double.tryParse(cells[0]), y = double.tryParse(cells[1]);
      if (first && x == null && y == null && cells.every((s) => s.isNotEmpty)) {
        xLabel = cells[0];
        yLabel = cells[1];
        first = false;
        continue;
      }
      first = false;
      if (x == null || y == null || !x.isFinite || !y.isFinite) {
        throw FormatException('Line ${i + 1}: enter two finite numbers.');
      }
      if (samples.isNotEmpty && x <= samples.last.dx) {
        throw FormatException(
          'Line ${i + 1}: x must increase for each sample.',
        );
      }
      samples.add(Offset(x, y));
      if (samples.length > 2000) {
        throw const FormatException('Use at most 2,000 samples per plot.');
      }
    }
    return PlotData(samples, xLabel, yLabel);
  }
}

class DataPlotPanel extends StatefulWidget {
  const DataPlotPanel({
    super.key,
    required this.initialCsv,
    required this.onChanged,
  });
  final String initialCsv;
  final ValueChanged<String> onChanged;

  @override
  State<DataPlotPanel> createState() => _DataPlotPanelState();
}

class _DataPlotPanelState extends State<DataPlotPanel> {
  late final _source = TextEditingController(text: widget.initialCsv);
  @override
  void dispose() {
    _source.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    PlotData? data;
    String? error;
    try {
      data = PlotData.parse(_source.text);
    } on FormatException catch (e) {
      error = e.message;
    }
    return StudioPanel(
      accent: AdventureColors.cyan,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Plot your measurements',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          const Text(
            'Paste two numeric CSV columns from your experiment, ordered by increasing x. An optional first row names the axes and units, such as time (s),voltage (V). These are your supplied measurements; this panel does not run code or verify them.',
          ),
          const SizedBox(height: 16),
          TextField(
            key: const ValueKey('measurement-csv'),
            controller: _source,
            minLines: 4,
            maxLines: 7,
            maxLength: 100000,
            autocorrect: false,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            decoration: InputDecoration(
              labelText: 'Experiment data · CSV',
              errorText: error,
              errorMaxLines: 3,
            ),
            onChanged: (value) {
              setState(() {});
              widget.onChanged(value);
            },
          ),
          const SizedBox(height: 12),
          if (data != null && data.samples.length >= 2)
            SignalPlot(
              samples: data.samples,
              xLabel: data.xLabel,
              yLabel: data.yLabel,
            )
          else if (error == null)
            const Text('Add at least two observations to draw a graph.'),
        ],
      ),
    );
  }
}
