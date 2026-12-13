import 'package:flutter/material.dart';

import 'adventure_theme.dart';
import 'realm_art.dart';
export 'realm_art.dart' show AdventureRealm, RealmIllustration, RealmHeader;

class AdventurePage extends StatelessWidget {
  const AdventurePage({
    super.key,
    required this.title,
    required this.chapter,
    required this.heading,
    required this.children,
    this.actions,
    this.width = 1100,
    this.realm = AdventureRealm.workshop,
  });
  final String title;
  final String chapter;
  final String heading;
  final List<Widget> children;
  final List<Widget>? actions;
  final double width;
  final AdventureRealm realm;
  @override
  Widget build(BuildContext context) => Scaffold(
    extendBodyBehindAppBar: true,
    appBar: AppBar(
      title: Text(title),
      actions: actions,
      backgroundColor: AdventureColors.night.withValues(alpha: .64),
    ),
    body: LayoutBuilder(
      builder: (context, constraints) {
        // Reading pages are a floating panel beside their actual island. The
        // workspace keeps the full width available for source and telemetry.
        final scenic =
            constraints.maxWidth >= 1100 &&
            constraints.maxHeight >= 650 &&
            MediaQuery.textScalerOf(context).scale(1) < 1.5 &&
            width < 1200;
        final leftWidth = constraints.maxWidth * .46;
        final panel = SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            scenic ? 28 : 20,
            28,
            scenic ? 28 : 20,
            32,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RealmHeader(
                realm: realm,
                chapter: chapter,
                heading: heading,
                illustrated: !scenic,
              ),
              const SizedBox(height: 28),
              ...children,
            ],
          ),
        );
        return Stack(
          fit: StackFit.expand,
          children: [
            ExcludeSemantics(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: RealmScenePainter(
                    realm: scenic ? realm : null,
                    atmosphere: true,
                    landscape: true,
                  ),
                ),
              ),
            ),
            if (scenic) ...[
              Positioned(
                top: 106,
                left: 40,
                width: leftWidth - 70,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'THE AETHER ARCHIPELAGO',
                      style: TextStyle(
                        color: AdventureColors.gold,
                        fontSize: 11,
                        letterSpacing: 2.5,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      realm.place,
                      style: Theme.of(context).textTheme.headlineLarge
                          ?.copyWith(fontSize: 42),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      realm.description,
                      style: const TextStyle(
                        color: AdventureColors.muted,
                        height: 1.7,
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 40,
                bottom: 32,
                width: leftWidth - 70,
                child: const LumaNote(
                  message: 'You’re still in the archipelago. Use the back arrow to return to your journey.',
                ),
              ),
            ],
            SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  scenic ? leftWidth : 0,
                  scenic ? 20 : 0,
                  scenic ? 24 : 0,
                  scenic ? 24 : 0,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: width),
                    child: Container(
                      decoration: scenic
                          ? BoxDecoration(
                              color: AdventureColors.night.withValues(
                                alpha: .88,
                              ),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: AdventureColors.gold.withValues(
                                  alpha: .4,
                                ),
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x44080D1B),
                                  blurRadius: 30,
                                ),
                              ],
                            )
                          : null,
                      child: panel,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// A framed field card. Hover accents never imply that the card is a button.
class StudioPanel extends StatefulWidget {
  const StudioPanel({
    super.key,
    required this.child,
    this.accent = AdventureColors.gold,
  });
  final Widget child;
  final Color accent;
  @override
  State<StudioPanel> createState() => _StudioPanelState();
}

class _StudioPanelState extends State<StudioPanel> {
  bool _hovered = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _hovered = true),
    onExit: (_) => setState(() => _hovered = false),
    child: AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 220),
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            widget.accent.withValues(alpha: _hovered ? .12 : .065),
            AdventureColors.panel.withValues(alpha: .94),
          ],
        ),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(6),
          topRight: Radius.circular(26),
          bottomLeft: Radius.circular(26),
          bottomRight: Radius.circular(6),
        ),
        border: Border.all(
          color: _hovered
              ? widget.accent.withValues(alpha: .65)
              : AdventureColors.line,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: 12,
            right: 14,
            child: ExcludeSemantics(
              child: Icon(
                Icons.auto_awesome,
                size: 12,
                color: widget.accent.withValues(alpha: .55),
              ),
            ),
          ),
          Padding(padding: const EdgeInsets.all(24), child: widget.child),
        ],
      ),
    ),
  );
}

class PreviewBadge extends StatelessWidget {
  const PreviewBadge({super.key, this.text = 'LOCAL FRONTEND PREVIEW'});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: AdventureColors.raised,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      text,
      style: const TextStyle(
        color: AdventureColors.gold,
        fontSize: 11,
        letterSpacing: .8,
      ),
    ),
  );
}
