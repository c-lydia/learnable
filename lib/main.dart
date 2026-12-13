import 'package:flutter/material.dart';

import 'design_system/adventure_theme.dart';
import 'identity/app_session.dart';
import 'identity/learning_api.dart';
import 'identity/preview_api.dart';
import 'identity/welcome_screen.dart';
import 'learning_journey.dart';
import 'preview/portfolio_screen.dart';
import 'preview/profile_screens.dart';
import 'preview/workshop_screens.dart';
import 'robotics/robot_lab.dart';
import 'world_map_painter.dart';
import 'workshop_quest.dart';

void main() {
  runApp(const LearnableApp());
}

class LearnableApp extends StatefulWidget {
  const LearnableApp({super.key, this.api, this.preview = false});
  final LearningApi? api;
  final bool preview;

  @override
  State<LearnableApp> createState() => _LearnableAppState();
}

class _LearnableAppState extends State<LearnableApp> {
  late final AppSession _session;

  @override
  void initState() {
    super.initState();
    _session = AppSession(
      api: widget.api ?? PreviewLearningApi(),
      preview: widget.preview,
    );
    if (!widget.preview) _session.initialize();
  }

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _session,
      builder: (context, _) => ListenableBuilder(
        listenable: _session.studio,
        builder: (context, _) => MaterialApp(
          // Replace the navigation tree on account changes; old routes cannot leak progress.
          key: ValueKey(_session.navigationKey),
          debugShowCheckedModeBanner: false,
          title: 'Learnable',
          theme: buildAdventureTheme(),
          builder: (context, child) {
            final media = MediaQuery.of(context);
            return MediaQuery(
              data: media.copyWith(
                disableAnimations:
                    media.disableAnimations || _session.studio.reduceMotion,
                textScaler: TextScaler.linear(
                  media.textScaler.scale(1) *
                      (_session.studio.largeText ? 1.2 : 1),
                ),
              ),
              child: child!,
            );
          },
          home: _session.journey == null
              ? WelcomeScreen(session: _session)
              : WorldMapScreen(session: _session),
        ),
      ),
    );
  }
}

class WorldMapScreen extends StatefulWidget {
  const WorldMapScreen({super.key, required this.session});
  final AppSession session;

  @override
  State<WorldMapScreen> createState() => _WorldMapScreenState();
}

class _WorldMapScreenState extends State<WorldMapScreen> {
  LearningJourney get _journey => widget.session.journey!;
  final _mapTransform = TransformationController();
  IslandKind? _hoveredIsland;

  @override
  void dispose() {
    _mapTransform.dispose();
    super.dispose();
  }

  void _zoomMap(double factor, Size viewport) {
    final oldScale = _mapTransform.value.getMaxScaleOnAxis();
    final next = (oldScale * factor).clamp(1.0, 2.5);
    final center = Offset(viewport.width / 2, viewport.height / 2);
    final sceneCenter = _mapTransform.toScene(center);
    _mapTransform.value = Matrix4.diagonal3Values(next, next, 1)
      ..setTranslationRaw(
        center.dx - sceneCenter.dx * next,
        center.dy - sceneCenter.dy * next,
        0,
      );
    if (next == 1) _mapTransform.value = Matrix4.identity();
  }

  void _openProjects() => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => ProjectsScreen(studio: widget.session.studio),
    ),
  );
  void _openRobotLab() => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => RobotLabScreen(studio: widget.session.studio),
    ),
  );
  void _openPortfolio() => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => PortfolioScreen(studio: widget.session.studio),
    ),
  );
  void _openProfile() => Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => TravelerScreen(session: widget.session)),
  );
  void _openSettings() => Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => SettingsScreen(session: widget.session)),
  );

  void _openAccount() {
    if (widget.session.account == null) {
      widget.session.leavePreview();
    } else {
      showDialog<void>(
        context: context,
        builder: (context) => AccountDialog(session: widget.session),
      );
    }
  }

  Future<void> _openLesson() async {
    final completed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) =>
            const MotorBasicsLesson(returnLabel: 'Back to your journey'),
      ),
    );
    if (completed == true && mounted) _journey.completeIntro();
  }

  void _openLibrary() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => LibraryScreen(
          journey: _journey,
          onOpenLesson: _openLesson,
          studio: widget.session.studio,
          onOpenProjects: _openProjects,
        ),
      ),
    );
  }

  void _openJournal() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => QuestJournalScreen(
          journey: _journey,
          onOpenLesson: _openLesson,
          studio: widget.session.studio,
          onOpenProjects: _openProjects,
          onOpenPortfolio: _openPortfolio,
        ),
      ),
    );
  }

  Future<void> _openWorkshop() async {
    final completed = await showWorkshopQuest(
      context,
      completed: _journey.introCompleted,
      onOpenProjects: _openProjects,
    );
    if (completed && mounted) {
      _journey.completeIntro();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _journey,
      builder: (context, _) => Scaffold(
        body: AdventureBackdrop(
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final workshopBounds = WorldMapPainter.workshopBounds(
                  constraints.biggest,
                );
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    InteractiveViewer(
                      transformationController: _mapTransform,
                      minScale: 1,
                      maxScale: 2.5,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Positioned.fill(
                            child: CustomPaint(
                              painter: WorldMapPainter(
                                highlight: _hoveredIsland,
                              ),
                            ),
                          ),
                          _MapDestination(
                            bounds: workshopBounds,
                            targetKey: const ValueKey('workshop-target'),
                            onHighlight: (active) => setState(
                              () => _hoveredIsland = active
                                  ? IslandKind.workshop
                                  : null,
                            ),
                            label: _journey.introCompleted
                                ? 'Workshop ✓'
                                : 'Workshop',
                            tooltip: 'Open workshop quest',
                            onTap: _openWorkshop,
                          ),
                          _MapDestination(
                            bounds: WorldMapPainter.islandBounds(
                              constraints.biggest,
                              WorldMapPainter.libraryCenter(
                                constraints.biggest,
                              ),
                            ),
                            targetKey: const ValueKey('library-target'),
                            onHighlight: (active) => setState(
                              () => _hoveredIsland = active
                                  ? IslandKind.library
                                  : null,
                            ),
                            label: 'Library',
                            tooltip: 'Browse courses and lessons',
                            icon: Icons.auto_stories_outlined,
                            onTap: _openLibrary,
                          ),
                          _MapDestination(
                            bounds: WorldMapPainter.islandBounds(
                              constraints.biggest,
                              WorldMapPainter.observatoryCenter(
                                constraints.biggest,
                              ),
                            ),
                            targetKey: const ValueKey('journal-target'),
                            onHighlight: (active) => setState(
                              () => _hoveredIsland = active
                                  ? IslandKind.observatory
                                  : null,
                            ),
                            label: 'Observatory',
                            tooltip: 'Open quest journal',
                            icon: Icons.explore_outlined,
                            onTap: _openJournal,
                          ),
                          _MapDestination(
                            bounds: WorldMapPainter.islandBounds(
                              constraints.biggest,
                              WorldMapPainter.beaconCenter(constraints.biggest),
                            ),
                            targetKey: const ValueKey('portfolio-target'),
                            onHighlight: (active) => setState(
                              () => _hoveredIsland = active
                                  ? IslandKind.beacon
                                  : null,
                            ),
                            label: 'Portfolio beacon',
                            tooltip: 'Open portfolio',
                            icon: Icons.flare,
                            onTap: _openPortfolio,
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      right: 16,
                      bottom: constraints.maxHeight < 500 ? 16 : 170,
                      child: Material(
                        color: AdventureColors.night.withValues(alpha: .93),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                          side: const BorderSide(color: AdventureColors.line),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Zoom in',
                              onPressed: () =>
                                  _zoomMap(1.25, constraints.biggest),
                              icon: const Icon(Icons.add),
                            ),
                            IconButton(
                              tooltip: 'Zoom out',
                              onPressed: () =>
                                  _zoomMap(.8, constraints.biggest),
                              icon: const Icon(Icons.remove),
                            ),
                            IconButton(
                              tooltip: 'Reset map view',
                              onPressed: () =>
                                  _mapTransform.value = Matrix4.identity(),
                              icon: const Icon(Icons.explore_outlined),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 88,
                      left: 24,
                      right: 24,
                      child: IgnorePointer(
                        child: Text(
                          'The Aether Archipelago',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                      ),
                    ),
                    Positioned(
                      top: 16,
                      left: 16,
                      right: 16,
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: Material(
                          color: AdventureColors.night.withValues(alpha: .94),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                            side: const BorderSide(color: AdventureColors.line),
                          ),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 12),
                                  child: Text(
                                    'World map',
                                    style: TextStyle(
                                      color: AdventureColors.gold,
                                    ),
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: _openLibrary,
                                  icon: const Icon(Icons.auto_stories_outlined),
                                  label: const Text('Library'),
                                ),
                                TextButton.icon(
                                  onPressed: _openJournal,
                                  icon: const Icon(Icons.explore_outlined),
                                  label: const Text('Quest journal'),
                                ),
                                TextButton.icon(
                                  onPressed: _openProjects,
                                  icon: const Icon(Icons.construction),
                                  label: const Text('Workshop'),
                                ),
                                TextButton.icon(
                                  onPressed: _openPortfolio,
                                  icon: const Icon(Icons.flare),
                                  label: const Text('Portfolio'),
                                ),
                                TextButton.icon(
                                  onPressed: _openRobotLab,
                                  icon: const Icon(Icons.view_in_ar),
                                  label: const Text('Robot lab'),
                                ),
                                PopupMenuButton<String>(
                                  tooltip: 'Traveler menu',
                                  icon: const Icon(Icons.menu),
                                  onSelected: (value) {
                                    if (value == 'profile') {
                                      _openProfile();
                                    } else {
                                      _openSettings();
                                    }
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                      value: 'profile',
                                      child: Text('Traveler profile'),
                                    ),
                                    PopupMenuItem(
                                      value: 'settings',
                                      child: Text('Preferences'),
                                    ),
                                  ],
                                ),
                                IconButton(
                                  tooltip: widget.session.api.isPreview
                                      ? 'Preview profile'
                                      : widget.session.account == null
                                      ? 'Sign in to save progress'
                                      : 'Account',
                                  onPressed: _openAccount,
                                  icon: Icon(
                                    widget.session.account == null
                                        ? Icons.login
                                        : Icons.account_circle_outlined,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (constraints.maxHeight >= 500)
                      Positioned(
                        bottom: 24,
                        left: 24,
                        right: 24,
                        child: Align(
                          alignment: Alignment.bottomLeft,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: 440,
                              maxHeight: constraints.maxHeight * .2,
                            ),
                            child: SingleChildScrollView(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (_journey.hasAccount &&
                                      _journey.introCompleted)
                                    Card(
                                      child: Padding(
                                        padding: const EdgeInsets.all(12),
                                        child: Wrap(
                                          spacing: 12,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            Text(_journey.completionLabel),
                                            if (_journey.saveState ==
                                                ProgressSaveState.failed)
                                              TextButton(
                                                onPressed: _journey.retrySave,
                                                child: const Text(
                                                  'Retry saving',
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  LumaNote(
                                    message: _journey.introCompleted
                                        ? 'First lesson complete! Open the Workshop to create your controller, then visit the Observatory to see your journey.'
                                        : 'Tap the workshop to begin, or explore the Library and Quest Journal.',
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _MapDestination extends StatelessWidget {
  const _MapDestination({
    required this.bounds,
    required this.label,
    required this.tooltip,
    required this.onTap,
    required this.targetKey,
    this.icon,
    this.onHighlight,
  });
  final ValueChanged<bool>? onHighlight;
  final Rect bounds;
  final String label;
  final String tooltip;
  final VoidCallback onTap;
  final Key targetKey;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Positioned.fromRect(
      rect: bounds,
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: targetKey,
            onTap: onTap,
            onHover: onHighlight,
            onFocusChange: onHighlight,
            child: Stack(
              children: [
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    margin: const EdgeInsets.all(4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AdventureColors.night.withValues(alpha: .86),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AdventureColors.gold.withValues(alpha: .4),
                      ),
                    ),
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AdventureColors.parchment),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
