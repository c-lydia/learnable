import 'package:flutter/material.dart';

import 'design_system/adventure_theme.dart';
import 'design_system/adventure_page.dart';

import 'motor_demo.dart';
import 'lesson_checkpoint.dart';

Future<bool> showWorkshopQuest(
  BuildContext context, {
  bool completed = false,
  VoidCallback? onOpenProjects,
}) async {
  final action = await showDialog<String>(
    context: context,
    builder: (context) => WorkshopQuestDialog(
      completed: completed,
      showProjects: onOpenProjects != null,
    ),
  );
  if (action == 'projects' && context.mounted) {
    onOpenProjects?.call();
  }
  if (action == 'lesson' && context.mounted) {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (context) => const MotorBasicsLesson()),
    );
    return result == true;
  }
  return false;
}

class WorkshopQuestDialog extends StatelessWidget {
  const WorkshopQuestDialog({
    super.key,
    this.completed = false,
    this.showProjects = false,
  });

  final bool completed;
  final bool showProjects;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AdventureColors.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AdventureColors.gold),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(Icons.auto_awesome, color: AdventureColors.gold),
                  const SizedBox(width: 12),
                  const Expanded(child: Text('WORKSHOP QUEST')),
                  IconButton(
                    tooltip: 'Close quest',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                'Motor Control Basics',
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(color: AdventureColors.parchment),
              ),
              const SizedBox(height: 12),
              const Text('Learn how to control your first motor.'),
              if (completed) ...[
                const SizedBox(height: 16),
                const Text(
                  '✓ Lesson completed',
                  style: TextStyle(color: AdventureColors.success),
                ),
              ],
              const SizedBox(height: 24),
              const Text(
                'Luma’s field note',
                style: TextStyle(color: AdventureColors.cyan),
              ),
              const SizedBox(height: 8),
              const Text(
                'Every moving invention starts with a signal. '
                'Let’s discover how code becomes motion.',
                style: TextStyle(height: 1.5),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => Navigator.of(context).pop('lesson'),
                  icon: const Icon(Icons.arrow_forward),
                  label: Text(completed ? 'Review lesson' : 'Start lesson'),
                ),
              ),
              if (showProjects) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).pop('projects'),
                    icon: const Icon(Icons.construction),
                    label: const Text('Open projects'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class MotorBasicsLesson extends StatelessWidget {
  const MotorBasicsLesson({super.key, this.returnLabel = 'Return to map'});

  final String returnLabel;

  @override
  Widget build(BuildContext context) {
    return AdventurePage(
      title: 'Motor Control Basics',
      chapter: 'LESSON 01 · INTRODUCTION',
      heading: 'From code to motion',
      realm: AdventureRealm.library,
      width: 760,
      children: [
        const Text(
          'An electric motor converts electrical energy into '
          'movement. Your program tells a controller what you '
          'want the motor to do.',
          style: TextStyle(fontSize: 18, height: 1.6),
        ),
        const SizedBox(height: 24),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Text(
              'Program → Controller → Motor driver → Motor\n\n'
              'The controller sends a control signal. The motor '
              'driver uses that signal to regulate power to the motor.',
              style: TextStyle(height: 1.6),
            ),
          ),
        ),
        const SizedBox(height: 24),
        const LumaNote(
          message:
              'Think of a small fan. Your code requests a speed; '
              'the controller and driver turn that request into motion.',
        ),
        const SizedBox(height: 32),
        const MotorDemo(),
        const SizedBox(height: 32),
        LessonCheckpoint(onComplete: () => Navigator.of(context).pop(true)),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.map_outlined),
          label: Text(returnLabel),
        ),
      ],
    );
  }
}
