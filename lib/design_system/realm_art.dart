import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../world_map_painter.dart';
import 'adventure_theme.dart';

enum AdventureRealm { library, observatory, workshop, beacon, traveler }

extension RealmPalette on AdventureRealm {
  IslandKind get island => switch (this) {
    AdventureRealm.library => IslandKind.library,
    AdventureRealm.observatory => IslandKind.observatory,
    AdventureRealm.workshop => IslandKind.workshop,
    AdventureRealm.beacon || AdventureRealm.traveler => IslandKind.beacon,
  };
  Color get terrain => switch (this) {
    AdventureRealm.library => const Color(0xFFBAC3A1),
    AdventureRealm.observatory => const Color(0xFFAD9DCB),
    AdventureRealm.workshop => const Color(0xFF6DA6A0),
    AdventureRealm.beacon || AdventureRealm.traveler => const Color(0xFF91B8D3),
  };
  Color get accent => switch (this) {
    AdventureRealm.library => AdventureColors.violet,
    AdventureRealm.observatory => AdventureColors.cyan,
    AdventureRealm.workshop => AdventureColors.gold,
    AdventureRealm.beacon => AdventureColors.success,
    AdventureRealm.traveler => const Color(0xFFF0B9CC),
  };
  String get place => switch (this) {
    AdventureRealm.library => 'The Archive',
    AdventureRealm.observatory => 'The Observatory',
    AdventureRealm.workshop => 'The Workshop',
    AdventureRealm.beacon => 'The Beacon',
    AdventureRealm.traveler => 'Traveler’s Rest',
  };
  String get description => switch (this) {
    AdventureRealm.library => 'Between old pages and new possibilities.',
    AdventureRealm.observatory =>
      'Chart the little discoveries that make you a maker.',
    AdventureRealm.workshop =>
      'Warm windows. Turning wheels. Your next invention.',
    AdventureRealm.beacon => 'Send a little of your light into the world.',
    AdventureRealm.traveler =>
      'A quiet place to prepare for the next adventure.',
  };
}

/// This is the SAME island renderer used by the interactive world map.
class RealmIllustration extends StatelessWidget {
  const RealmIllustration({super.key, required this.realm, this.height = 270});
  final AdventureRealm realm;
  final double height;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 1100),
      curve: Curves.easeOutCubic,
      builder: (_, value, _) => SizedBox(
        width: double.infinity,
        height: height,
        child: RepaintBoundary(
          child: CustomPaint(
            painter: RealmScenePainter(realm: realm, arrival: value),
          ),
        ),
      ),
    ),
  );
}

class RealmScenePainter extends CustomPainter {
  const RealmScenePainter({
    this.realm,
    this.landscape = false,
    this.atmosphere = false,
    this.arrival = 1,
  });
  final AdventureRealm? realm;
  final bool landscape;
  final bool atmosphere;
  final double arrival;
  @override
  void paint(Canvas canvas, Size size) {
    const world = WorldMapPainter();
    if (atmosphere) world.drawAtmosphere(canvas, size);
    if (realm == null) return;
    final scale = landscape
        ? math.min(size.width * .0016, size.height / 470)
        : math.min(size.width / 320, size.height / 290);
    final center = landscape
        ? Offset(size.width * .23, size.height * .54)
        : Offset(size.width * .5, size.height * .45);
    world.drawIsland(
      canvas,
      center.translate(0, (1 - arrival) * 20),
      scale,
      kind: realm!.island,
      surfaceColor: realm!.terrain,
    );
  }

  @override
  bool shouldRepaint(RealmScenePainter oldDelegate) =>
      oldDelegate.realm != realm ||
      oldDelegate.arrival != arrival ||
      oldDelegate.landscape != landscape ||
      oldDelegate.atmosphere != atmosphere;
}

class RealmHeader extends StatelessWidget {
  const RealmHeader({
    super.key,
    required this.realm,
    required this.chapter,
    required this.heading,
    this.illustrated = true,
  });
  final AdventureRealm realm;
  final String chapter;
  final String heading;
  final bool illustrated;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = constraints.maxWidth < 620;
      final words = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            chapter,
            style: TextStyle(
              color: realm.accent,
              fontSize: 11,
              letterSpacing: 1.6,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            heading,
            style: Theme.of(context).textTheme.headlineLarge
                ?.copyWith(fontSize: compact ? 30 : 38, height: 1.15),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              const Icon(
                Icons.auto_awesome,
                size: 12,
                color: AdventureColors.gold,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  height: 1,
                  color: AdventureColors.gold.withValues(alpha: .35),
                ),
              ),
            ],
          ),
        ],
      );
      if (!illustrated) return words;
      return compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RealmIllustration(realm: realm, height: 230),
                words,
              ],
            )
          : Row(
              children: [
                Expanded(flex: 6, child: words),
                Expanded(flex: 4, child: RealmIllustration(realm: realm)),
              ],
            );
    },
  );
}
