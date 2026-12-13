import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../design_system/adventure_page.dart';
import '../design_system/adventure_theme.dart';
import 'signal_plot.dart';

class CircuitExperiment extends StatefulWidget {
  const CircuitExperiment({super.key});
  @override
  State<CircuitExperiment> createState() => _CircuitExperimentState();
}

class _CircuitExperimentState extends State<CircuitExperiment> {
  double _voltage = 5, _resistance = 1000, _capacitance = 100;
  @override
  Widget build(BuildContext context) {
    final tau = _resistance * _capacitance / 1000000;
    final samples = List.generate(101, (i) {
      final time = tau * 5 * i / 100;
      return Offset(time, _voltage * (1 - math.exp(-time / tau)));
    });
    return StudioPanel(
      accent: AdventureColors.cyan,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Circuit bench · Ideal RC charging',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          const Text(
            'Explore an ideal resistor-capacitor charging circuit. This calculation is separate from your DC circuit workspace; change the values to compare responses.',
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 100,
            width: double.infinity,
            child: CustomPaint(painter: _CircuitPainter()),
          ),
          _slider(
            'Supply',
            _voltage,
            0,
            12,
            24,
            '${_voltage.toStringAsFixed(1)} V',
            (v) => _voltage = v,
          ),
          _slider(
            'Resistance',
            _resistance,
            100,
            10000,
            99,
            '${_resistance.round()} Ω',
            (v) => _resistance = v,
          ),
          _slider(
            'Capacitance',
            _capacitance,
            10,
            1000,
            99,
            '${_capacitance.round()} µF',
            (v) => _capacitance = v,
          ),
          Text(
            'Initial current: ${(_voltage / _resistance * 1000).toStringAsFixed(2)} mA · Time constant: ${tau.toStringAsFixed(3)} s',
          ),
          const SizedBox(height: 16),
          SignalPlot(
            samples: samples,
            xLabel: 'time (s)',
            yLabel: 'capacitor voltage (V)',
          ),
          const SizedBox(height: 10),
          const SelectableText(
            'Vc(t) = V × (1 − exp(−t / RC))\nInitial capacitor voltage = 0 V',
            style: TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _slider(
    String title,
    double value,
    double min,
    double max,
    int divisions,
    String label,
    ValueChanged<double> change,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('$title · $label'),
      Slider(
        key: ValueKey('circuit-$title'),
        value: value,
        min: min,
        max: max,
        divisions: divisions,
        label: label,
        onChanged: (v) => setState(() => change(v)),
      ),
    ],
  );
}

class _CircuitPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size size) {
    final p = Paint()
      ..color = AdventureColors.cyan
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final left = size.width * .12,
        right = size.width * .82,
        top = 20.0,
        bottom = 80.0;
    c.drawLine(Offset(left, top), Offset(left, bottom), p);
    c.drawLine(Offset(left, bottom), Offset(right, bottom), p);
    c.drawLine(Offset(left, top), Offset(size.width * .38, top), p);
    c.drawRect(Rect.fromLTWH(size.width * .38, 10, size.width * .2, 20), p);
    c.drawLine(Offset(size.width * .58, top), Offset(right, top), p);
    c.drawLine(Offset(right, top), Offset(right, 44), p);
    c.drawLine(Offset(right - 14, 44), Offset(right + 14, 44), p);
    c.drawLine(Offset(right - 14, 54), Offset(right + 14, 54), p);
    c.drawLine(Offset(right, 54), Offset(right, bottom), p);
    c.drawCircle(Offset(left, 50), 13, Paint()..color = AdventureColors.night);
    c.drawCircle(Offset(left, 50), 13, p);
    c.drawLine(Offset(left - 5, 46), Offset(left + 5, 46), p);
    c.drawLine(Offset(left, 41), Offset(left, 51), p);
    c.drawLine(Offset(left - 5, 56), Offset(left + 5, 56), p);
  }

  @override
  bool shouldRepaint(_CircuitPainter oldDelegate) => false;
}
