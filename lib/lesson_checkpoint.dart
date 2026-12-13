import 'package:flutter/material.dart';

import 'design_system/adventure_theme.dart';

class LessonCheckpoint extends StatefulWidget {
  const LessonCheckpoint({super.key, required this.onComplete});

  final VoidCallback onComplete;

  @override
  State<LessonCheckpoint> createState() => _LessonCheckpointState();
}

class _LessonCheckpointState extends State<LessonCheckpoint> {
  int? _answer;

  static const _answers = ['The program', 'The controller', 'The motor driver'];
  static const _feedback = [
    'The program describes what you want the motor to do. '
        'Which part regulates the power? Try again.',
    'The controller sends a control signal. '
        'Which part uses that signal to regulate power? Try again.',
    'Correct! The motor driver uses the control signal to regulate '
        'power to the motor.',
  ];

  @override
  Widget build(BuildContext context) {
    final correct = _answer == 2;
    return Card(
      color: AdventureColors.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AdventureColors.line),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'LUMA’S CHECKPOINT',
              style: TextStyle(color: AdventureColors.gold),
            ),
            const SizedBox(height: 12),
            Text(
              'Which part regulates power to the motor?',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            const Text('Choose an answer. You can try again if you need to.'),
            const SizedBox(height: 20),
            for (var index = 0; index < _answers.length; index++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: SizedBox(
                  width: double.infinity,
                  child: Semantics(
                    selected: _answer == index,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.all(16),
                        backgroundColor: _answer == index
                            ? AdventureColors.raised
                            : null,
                      ),
                      onPressed: () => setState(() => _answer = index),
                      icon: Icon(
                        _answer == index
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                      ),
                      label: Text(_answers[index]),
                    ),
                  ),
                ),
              ),
            if (_answer != null) ...[
              Semantics(
                liveRegion: true,
                child: Text(
                  _feedback[_answer!],
                  style: TextStyle(
                    color: correct
                        ? AdventureColors.success
                        : AdventureColors.gold,
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: correct ? widget.onComplete : null,
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Complete lesson'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
