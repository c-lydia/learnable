import 'package:flutter/material.dart';

/// Shared visual language from design/learnable-adventure.html.
abstract final class AdventureColors {
  static const night = Color(0xFF14151F);
  static const sky = Color(0xFF182238);
  static const panel = Color(0xFF202236);
  static const raised = Color(0xFF30364D);
  static const line = Color(0xFF48516B);
  static const ink = Color(0xFFE2E6FF);
  static const muted = Color(0xFFABB5D6);
  static const parchment = Color(0xFFEFE6D3);
  static const cyan = Color(0xFF7DCFFF);
  static const violet = Color(0xFFBB9AF7);
  static const gold = Color(0xFFFFD78D);
  static const success = Color(0xFFB0E8E1);
}

ThemeData buildAdventureTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: const ColorScheme.dark(
      primary: AdventureColors.cyan,
      onPrimary: AdventureColors.night,
      secondary: AdventureColors.violet,
      onSecondary: AdventureColors.night,
      tertiary: AdventureColors.gold,
      onTertiary: AdventureColors.night,
      surface: AdventureColors.panel,
      onSurface: AdventureColors.ink,
      onSurfaceVariant: AdventureColors.muted,
      outline: AdventureColors.line,
      error: Color(0xFFFFB4AB),
    ),
    scaffoldBackgroundColor: AdventureColors.sky,
  );
  final text = base.textTheme.apply(
    bodyColor: AdventureColors.ink,
    displayColor: AdventureColors.parchment,
  );
  return base.copyWith(
    textTheme: text.copyWith(
      headlineLarge: text.headlineLarge?.copyWith(
        fontFamily: 'serif',
        fontWeight: FontWeight.w500,
      ),
      headlineMedium: text.headlineMedium?.copyWith(
        fontFamily: 'serif',
        fontWeight: FontWeight.w500,
      ),
      bodyMedium: text.bodyMedium?.copyWith(height: 1.5),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AdventureColors.night,
      foregroundColor: AdventureColors.parchment,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    cardTheme: CardThemeData(
      color: AdventureColors.panel,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AdventureColors.line),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AdventureColors.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AdventureColors.gold),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AdventureColors.parchment,
        foregroundColor: AdventureColors.sky,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AdventureColors.parchment,
        minimumSize: const Size(48, 48),
        side: const BorderSide(color: AdventureColors.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AdventureColors.parchment,
        minimumSize: const Size(48, 48),
      ),
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: AdventureColors.cyan,
      thumbColor: AdventureColors.parchment,
      inactiveTrackColor: AdventureColors.line,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AdventureColors.night,
      labelStyle: const TextStyle(color: AdventureColors.muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AdventureColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AdventureColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AdventureColors.cyan, width: 2),
      ),
    ),
  );
}

class AdventureBackdrop extends StatelessWidget {
  const AdventureBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment.topRight,
          radius: 1.5,
          colors: [
            Color(0xFF30304D),
            AdventureColors.sky,
            AdventureColors.night,
          ],
        ),
      ),
      child: CustomPaint(painter: const _ConstellationPainter(), child: child),
    );
  }
}

class _ConstellationPainter extends CustomPainter {
  const _ConstellationPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = AdventureColors.cyan.withValues(alpha: .13);
    for (var i = 0; i < 42; i++) {
      final point = Offset(
        (i * 173.3 + 17) % size.width,
        (i * 97.7 + 43) % size.height,
      );
      canvas.drawCircle(point, i % 5 == 0 ? 1.7 : .7, paint);
      if (i % 7 == 0) {
        canvas.drawLine(
          point,
          point + const Offset(24, -18),
          paint..strokeWidth = .6,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_ConstellationPainter oldDelegate) => false;
}

class LumaNote extends StatelessWidget {
  const LumaNote({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AdventureColors.night.withValues(alpha: .94),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AdventureColors.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(
                colors: [
                  AdventureColors.parchment,
                  AdventureColors.gold,
                  Color(0xFF9A7075),
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: AdventureColors.gold.withValues(alpha: .2),
                  blurRadius: 18,
                ),
              ],
            ),
            child: const Icon(
              Icons.auto_awesome,
              color: AdventureColors.sky,
              size: 23,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'LUMA · YOUR GUIDE',
                  style: TextStyle(color: AdventureColors.gold, fontSize: 11),
                ),
                const SizedBox(height: 4),
                Text(message),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
