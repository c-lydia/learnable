import 'package:flutter/material.dart';

import '../design_system/adventure_page.dart';
import '../design_system/adventure_theme.dart';
import '../preview/studio.dart';
import '../robotics/robot_lab.dart';
import 'course_catalog.dart';
import '../labs/practice_workspace.dart';
import '../labs/lab_catalog.dart';

class CatalogBrowser extends StatefulWidget {
  const CatalogBrowser({super.key, required this.studio});
  final PreviewStudio studio;
  @override
  State<CatalogBrowser> createState() => _CatalogBrowserState();
}

class _CatalogBrowserState extends State<CatalogBrowser> {
  String _query = '', _category = 'All';
  @override
  Widget build(BuildContext context) {
    final categories = [
      'All',
      ...learnableCourses.map((c) => c.category).toSet(),
    ];
    final courses = learnableCourses
        .where(
          (c) =>
              (_category == 'All' || c.category == _category) &&
              '${c.title} ${c.summary} ${c.topics.join(' ')}'
                  .toLowerCase()
                  .contains(_query.toLowerCase()),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          key: const ValueKey('course-search'),
          decoration: const InputDecoration(
            labelText: 'Find a course',
            prefixIcon: Icon(Icons.search),
            hintText: 'Robotics, Python, electronics…',
          ),
          onChanged: (value) => setState(() => _query = value.trim()),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: categories
              .map(
                (category) => ChoiceChip(
                  label: Text(category),
                  selected: _category == category,
                  onSelected: (_) => setState(() => _category = category),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 20),
        Text(
          '${courses.length} of ${learnableCourses.length} subjects · One starter lesson per subject',
          style: const TextStyle(color: AdventureColors.muted),
        ),
        const SizedBox(height: 16),
        if (courses.isEmpty)
          const StudioPanel(
            child: Text(
              'No matching courses. Try another search or choose All.',
            ),
          ),
        for (final course in courses)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: StudioPanel(
              accent: course.robotLab
                  ? AdventureColors.cyan
                  : AdventureColors.violet,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course.category.toUpperCase(),
                    style: const TextStyle(
                      color: AdventureColors.gold,
                      fontSize: 10,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    course.title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(course.summary),
                  if (widget.studio.starterCompletions.contains(course.id))
                    const Padding(
                      padding: EdgeInsets.only(top: 10),
                      child: Text(
                        'Starter checkpoint completed',
                        style: TextStyle(color: AdventureColors.success),
                      ),
                    ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: ValueKey('course-${course.id}'),
                    onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => CourseDetailScreen(
                          course: course,
                          studio: widget.studio,
                        ),
                      ),
                    ),
                    icon: Icon(
                      course.robotLab
                          ? Icons.precision_manufacturing_outlined
                          : Icons.auto_stories_outlined,
                    ),
                    label: Text(
                      widget.studio.courseEnrollments.contains(course.id)
                          ? 'Continue course'
                          : 'View course',
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push<void>(
            MaterialPageRoute(
              builder: (_) => RobotLabScreen(studio: widget.studio),
            ),
          ),
          icon: const Icon(Icons.view_in_ar),
          label: const Text('Explore the robot lab'),
        ),
      ],
    );
  }
}

class CourseDetailScreen extends StatelessWidget {
  const CourseDetailScreen({
    super.key,
    required this.course,
    required this.studio,
  });
  final LearnableCourse course;
  final PreviewStudio studio;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: studio,
    builder: (context, _) {
      final enrolled = studio.courseEnrollments.contains(course.id);
      final complete = studio.starterCompletions.contains(course.id);
      return AdventurePage(
        title: course.title,
        chapter: 'THE ARCHIVE · ${course.category.toUpperCase()}',
        heading: course.summary,
        realm: AdventureRealm.library,
        width: 900,
        children: [
          Text('Suggested preparation: ${course.prerequisite}'),
          const SizedBox(height: 20),
          StudioPanel(
            accent: AdventureColors.violet,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your first lesson',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                const Text(
                  'Read the introduction, inspect the worked example, and answer a checkpoint. Progress is saved in your local preview profile.',
                ),
                const SizedBox(height: 12),
                Text(
                  complete ? 'Starter lesson complete' : 'Starter lesson ready',
                  style: const TextStyle(color: AdventureColors.success),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () {
                    if (!enrolled) studio.enrollCourse(course.id);
                    Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) =>
                            CatalogLessonScreen(course: course, studio: studio),
                      ),
                    );
                  },
                  icon: const Icon(Icons.arrow_forward),
                  label: Text(
                    complete
                        ? 'Review starter lesson'
                        : enrolled
                        ? 'Continue starter lesson'
                        : 'Enroll and start',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          StudioPanel(
            accent: AdventureColors.gold,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Lesson practice · ${practices[course.id]!.title}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                Text(practices[course.id]!.goal),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) =>
                          PracticeWorkspace(course: course, studio: studio),
                    ),
                  ),
                  icon: const Icon(Icons.science_outlined),
                  label: const Text('Open practice lab'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Course direction',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          const Text(
            'These are the planned areas for the full course. The introductory lesson is available now; the full curriculum is not yet authored.',
            style: TextStyle(color: AdventureColors.muted),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < course.topics.length; i++)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Text(
                '0${i + 1}',
                style: const TextStyle(color: AdventureColors.gold),
              ),
              title: Text(course.topics[i]),
            ),
          if (course.robotLab) ...[
            const SizedBox(height: 24),
            StudioPanel(
              accent: AdventureColors.cyan,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'A robot you can inspect',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Choose a wheeled robot or an arm. Orbit the camera, highlight links, inspect coordinate axes, and operate the robot’s controls. This lab uses local kinematics; ROS and Gazebo are not connected.',
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) =>
                            RobotLabScreen(studio: studio, courseId: course.id),
                      ),
                    ),
                    icon: const Icon(Icons.view_in_ar),
                    label: const Text('Open robot lab'),
                  ),
                ],
              ),
            ),
          ],
        ],
      );
    },
  );
}

class CatalogLessonScreen extends StatefulWidget {
  const CatalogLessonScreen({
    super.key,
    required this.course,
    required this.studio,
  });
  final LearnableCourse course;
  final PreviewStudio studio;
  @override
  State<CatalogLessonScreen> createState() => _CatalogLessonScreenState();
}

class _CatalogLessonScreenState extends State<CatalogLessonScreen> {
  int? _answer;
  bool _saved = false;
  @override
  Widget build(BuildContext context) {
    final c = widget.course;
    final correct = _answer == c.correct;
    return AdventurePage(
      title: c.title,
      chapter: 'STARTER LESSON · ${c.category.toUpperCase()}',
      heading: 'A first step into ${c.title}.',
      realm: AdventureRealm.library,
      width: 760,
      children: [
        Text(c.reading, style: const TextStyle(fontSize: 16, height: 1.8)),
        const SizedBox(height: 24),
        StudioPanel(
          accent: AdventureColors.cyan,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Worked example',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              SelectableText(
                c.example,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 13,
                  height: 1.8,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Reading example · No code is executed on this page',
                style: TextStyle(color: AdventureColors.muted, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        StudioPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'LUMA’S CHECKPOINT',
                style: TextStyle(
                  color: AdventureColors.gold,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 12),
              Text(c.question, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 16),
              for (var i = 0; i < c.answers.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => setState(() {
                        _answer = i;
                        _saved = false;
                      }),
                      icon: Icon(
                        _answer == i
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                      ),
                      label: Text(c.answers[i]),
                    ),
                  ),
                ),
              if (_answer != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    correct
                        ? 'Correct. ${c.explanation}'
                        : 'Try again. ${c.explanation}',
                    style: TextStyle(
                      color: correct
                          ? AdventureColors.success
                          : AdventureColors.gold,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: correct
                    ? () {
                        widget.studio.completeStarter(c.id);
                        setState(() => _saved = true);
                      }
                    : null,
                icon: const Icon(Icons.check),
                label: const Text('Save checkpoint'),
              ),
              if (_saved)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text(
                    'Starter checkpoint saved locally',
                    style: TextStyle(color: AdventureColors.success),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        if (c.robotLab)
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (_) =>
                    RobotLabScreen(studio: widget.studio, courseId: c.id),
              ),
            ),
            icon: const Icon(Icons.view_in_ar),
            label: const Text('Open robot lab'),
          ),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).push<void>(
            MaterialPageRoute(
              builder: (_) =>
                  PracticeWorkspace(course: c, studio: widget.studio),
            ),
          ),
          icon: const Icon(Icons.science_outlined),
          label: const Text('Practice this lesson'),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Back to course'),
        ),
      ],
    );
  }
}
