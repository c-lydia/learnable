import 'dart:math' as math;

import 'package:flutter/material.dart';

enum IslandKind { workshop, library, observatory, beacon }

/// Local coordinates describe the artwork. Translate and scale place each
/// island on the map, while the layer order gives the scenery its depth.
class WorldMapPainter extends CustomPainter {
  const WorldMapPainter({this.highlight});
  final IslandKind? highlight;

  static const _surfaceBounds = Rect.fromLTWH(-130, -60, 260, 125);
  static const _rockBounds = Rect.fromLTWH(-130, 0, 260, 150);

  // Share the drawing's coordinates with the interactive widget above it.
  static double mapScale(Size size) => size.shortestSide / 650;

  static Offset workshopCenter(Size size) => size.height < 500
      ? Offset(size.width * .17, size.height * .53)
      : Offset(size.width * .23, size.height * .48);

  static Offset libraryCenter(Size size) => size.height < 500
      ? Offset(size.width * .40, size.height * .52)
      : Offset(size.width * .48, size.height * .28);

  static Offset observatoryCenter(Size size) => size.height < 500
      ? Offset(size.width * .64, size.height * .51)
      : Offset(size.width * .77, size.height * .48);

  static Offset beaconCenter(Size size) => size.height < 500
      ? Offset(size.width * .85, size.height * .61)
      : Offset(size.width * .50, size.height * .73);

  static Rect workshopBounds(Size size) =>
      islandBounds(size, workshopCenter(size));

  static Rect islandBounds(Size size, Offset center) {
    final scale = mapScale(size);
    return Rect.fromLTWH(
      center.dx - 125 * scale,
      center.dy - 95 * scale,
      251 * scale,
      245 * scale,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = mapScale(size);
    drawAtmosphere(canvas, size);
    final places = [
      workshopCenter(size),
      libraryCenter(size),
      observatoryCenter(size),
      beaconCenter(size),
    ];
    final route = Path()..moveTo(places[0].dx, places[0].dy);
    for (var i = 1; i < places.length; i++) {
      final previous = places[i - 1];
      final next = places[i];
      route.quadraticBezierTo(
        (previous.dx + next.dx) / 2,
        math.min(previous.dy, next.dy) - size.height * .1,
        next.dx,
        next.dy,
      );
    }
    final routePaint = Paint()
      ..color = const Color(0x99BB9AF7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final metric in route.computeMetrics()) {
      for (double distance = 0; distance < metric.length; distance += 16) {
        canvas.drawPath(metric.extractPath(distance, distance + 5), routePaint);
      }
    }
    drawIsland(canvas, workshopCenter(size), scale, kind: IslandKind.workshop);
    drawIsland(
      canvas,
      libraryCenter(size),
      scale,
      surfaceColor: const Color(0xFFBAC3A1),
      kind: IslandKind.library,
    );
    drawIsland(
      canvas,
      observatoryCenter(size),
      scale,
      surfaceColor: const Color(0xFFAD9DCB),
      kind: IslandKind.observatory,
    );
    drawIsland(
      canvas,
      beaconCenter(size),
      scale,
      surfaceColor: const Color(0xFF91B8D3),
      kind: IslandKind.beacon,
    );
  }

  void drawIsland(
    Canvas canvas,
    Offset position,
    double scale, {
    Color surfaceColor = const Color(0xFF6DA6A0),
    IslandKind kind = IslandKind.workshop,
  }) {
    final showWorkshop = kind == IslandKind.workshop;
    canvas.save();
    canvas.translate(position.dx, position.dy);
    canvas.scale(scale);

    // Atmosphere and cliffs go behind the grass and buildings.
    const haloBounds = Rect.fromLTWH(-155, -15, 310, 210);
    canvas.drawOval(
      haloBounds,
      Paint()
        ..shader = RadialGradient(
          colors: [surfaceColor.withValues(alpha: .13), Colors.transparent],
        ).createShader(haloBounds),
    );
    _drawCliffs(canvas);
    _drawFloatingStone(canvas, const Offset(-139, 74), .7);
    _drawFloatingStone(canvas, const Offset(137, 55), .5);
    if (showWorkshop || kind == IslandKind.library) _drawWaterfall(canvas);

    final surface = _polygon(const [
      Offset(-125, 0),
      Offset(-108, -25),
      Offset(-84, -31),
      Offset(-60, -55),
      Offset(-22, -46),
      Offset(10, -59),
      Offset(43, -44),
      Offset(77, -39),
      Offset(98, -18),
      Offset(126, -5),
      Offset(117, 19),
      Offset(87, 26),
      Offset(61, 47),
      Offset(23, 39),
      Offset(-12, 58),
      Offset(-49, 43),
      Offset(-79, 47),
      Offset(-99, 26),
      Offset(-118, 21),
    ]);
    // A thin earth lip separates the grass from the stone.
    canvas.drawPath(
      surface.shift(const Offset(0, 5)),
      Paint()..color = Color.lerp(surfaceColor, const Color(0xFF263D4B), .55)!,
    );
    canvas.drawPath(
      surface,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(surfaceColor, const Color(0xFFE5ECD4), .28)!,
            surfaceColor,
            Color.lerp(surfaceColor, const Color(0xFF30495C), .35)!,
          ],
        ).createShader(_surfaceBounds),
    );

    canvas.save();
    canvas.clipPath(surface);
    _drawGroundDetails(
      canvas,
      surfaceColor,
      showWorkshop || kind == IslandKind.library,
    );
    canvas.restore();
    canvas.drawPath(
      surface,
      Paint()
        ..color = const Color(0x88D7E2CC)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    if (showWorkshop) {
      _drawPine(canvas, const Offset(-93, -13), .68);
      _drawPine(canvas, const Offset(91, -14), .76);
      _drawPine(canvas, const Offset(106, 9), .49);
      _drawWorkshop(canvas);
      _drawPine(canvas, const Offset(-96, 25), .46);
      _drawLantern(canvas, const Offset(-52, 35));
      _drawLantern(canvas, const Offset(19, 35));
    } else {
      _drawPine(canvas, const Offset(-93, -13), .72);
      _drawPine(canvas, const Offset(97, 5), .58);
      _drawPine(canvas, const Offset(-78, 30), .44);
      switch (kind) {
        case IslandKind.library:
          _drawArchive(canvas);
        case IslandKind.observatory:
          _drawObservatory(canvas);
        case IslandKind.beacon:
          _drawBeacon(canvas);
        case IslandKind.workshop:
          break;
      }
      _drawLantern(canvas, const Offset(-45, 34));
      _drawLantern(canvas, const Offset(42, 26));
    }
    if (highlight == kind) {
      canvas.drawOval(
        const Rect.fromLTWH(-130, -65, 260, 130),
        Paint()
          ..color = const Color(0xAAFFE0A0)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    // Steps, luminous plants and mineral seams tie every region together.
    for (var i = 0; i < 4; i++) {
      canvas.drawLine(
        Offset(-13 - i * 2, 34 + i * 4),
        Offset(12 + i * 2, 30 + i * 4),
        Paint()
          ..color = const Color(0x99EBDFBB)
          ..strokeWidth = 2,
      );
    }
    for (final point in const [
      Offset(67, 19),
      Offset(-60, 30),
      Offset(80, -18),
    ]) {
      _fill(canvas, [
        point.translate(-3, 0),
        point.translate(0, -13),
        point.translate(5, -3),
        point.translate(1, 4),
      ], const Color(0xFFB7EADD));
      canvas.drawCircle(
        point.translate(0, -8),
        9,
        Paint()
          ..shader =
              const RadialGradient(
                colors: [Color(0x447DCFFF), Color(0x007DCFFF)],
              ).createShader(
                Rect.fromCircle(center: point.translate(0, -8), radius: 9),
              ),
      );
    }
    canvas.restore();
  }

  void _drawCliffs(Canvas canvas) {
    final rock = _polygon(const [
      Offset(-125, 0),
      Offset(126, -5),
      Offset(108, 58),
      Offset(76, 78),
      Offset(54, 111),
      Offset(22, 108),
      Offset(-5, 146),
      Offset(-36, 118),
      Offset(-64, 105),
      Offset(-91, 72),
      Offset(-113, 50),
    ]);
    canvas.drawPath(
      rock,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF68758F), Color(0xFF303A58), Color(0xFF232D49)],
        ).createShader(_rockBounds),
    );
    // Separate facets catch different amounts of light.
    _fill(canvas, const [
      Offset(-118, 21),
      Offset(-79, 47),
      Offset(-64, 105),
      Offset(-91, 72),
    ], const Color(0xFF5D6C85));
    _fill(canvas, const [
      Offset(-79, 47),
      Offset(-49, 43),
      Offset(-36, 118),
      Offset(-64, 105),
    ], const Color(0xFF45516E));
    _fill(canvas, const [
      Offset(-49, 43),
      Offset(-12, 58),
      Offset(-5, 146),
      Offset(-36, 118),
    ], const Color(0xFF35405B));
    _fill(canvas, const [
      Offset(-12, 58),
      Offset(23, 39),
      Offset(22, 108),
      Offset(-5, 146),
    ], const Color(0xFF28344F));
    _fill(canvas, const [
      Offset(23, 39),
      Offset(61, 47),
      Offset(54, 111),
      Offset(22, 108),
    ], const Color(0xFF54617C));
    _fill(canvas, const [
      Offset(61, 47),
      Offset(87, 26),
      Offset(76, 78),
      Offset(54, 111),
    ], const Color(0xFF394760));
    _fill(canvas, const [
      Offset(87, 26),
      Offset(117, 19),
      Offset(108, 58),
      Offset(76, 78),
    ], const Color(0xFF626F88));
  }

  void _drawGroundDetails(Canvas canvas, Color color, bool hasWorkshop) {
    final patch = Path()
      ..moveTo(-135, 6)
      ..quadraticBezierTo(-85, -19, -43, 2)
      ..quadraticBezierTo(-10, 19, 21, 2)
      ..lineTo(50, 65)
      ..lineTo(-135, 65)
      ..close();
    canvas.drawPath(
      patch,
      Paint()..color = Color.lerp(color, const Color(0xFF304A58), .20)!,
    );
    final path = Path()
      ..moveTo(-112, 16)
      ..quadraticBezierTo(-61, 1, -13, 24)
      ..quadraticBezierTo(31, 44, 102, 11);
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0x70E7DFBF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = hasWorkshop ? 11 : 6
        ..strokeCap = StrokeCap.round,
    );
    // Fixed details keep the scenery stable across repaints.
    for (final point in const [
      Offset(-71, -19),
      Offset(-63, -15),
      Offset(-83, 27),
      Offset(79, -13),
      Offset(88, 23),
      Offset(-23, 35),
      Offset(31, -29),
    ]) {
      canvas.drawOval(
        Rect.fromCenter(center: point, width: 5, height: 2),
        Paint()..color = const Color(0x77D6E5C2),
      );
    }
    if (!hasWorkshop) return;
    final river = Path()
      ..moveTo(73, -48)
      ..quadraticBezierTo(35, -18, 60, 1)
      ..quadraticBezierTo(78, 19, 48, 46);
    canvas.drawPath(
      river,
      Paint()
        ..color = const Color(0xFF345F73)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 17,
    );
    canvas.drawPath(
      river,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF7DB7C5), Color(0xFFC3EDE1)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(_surfaceBounds)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12,
    );
    canvas.drawPath(
      river.shift(const Offset(-2, 0)),
      Paint()
        ..color = const Color(0x88D2F6EE)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
  }

  void _drawWaterfall(Canvas canvas) {
    final waterfall = Path()
      ..moveTo(41, 40)
      ..cubicTo(46, 74, 40, 108, 46, 151)
      ..lineTo(57, 151)
      ..cubicTo(52, 111, 59, 74, 54, 40)
      ..close();
    canvas.drawPath(
      waterfall,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xBBCAF7EB), Color(0x667DCFDA), Color(0x007DCFDA)],
        ).createShader(const Rect.fromLTWH(37, 40, 26, 116)),
    );
    canvas.drawPath(
      Path()
        ..moveTo(46, 45)
        ..quadraticBezierTo(52, 75, 46, 112),
      Paint()
        ..color = const Color(0x77DBFFF4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  void _drawWorkshop(Canvas canvas) {
    canvas.drawOval(
      const Rect.fromLTWH(-61, -9, 127, 53),
      Paint()..color = const Color(0x44304450),
    );
    _fill(canvas, const [
      Offset(-45, -24),
      Offset(5, -10),
      Offset(5, 32),
      Offset(-45, 16),
    ], const Color(0xFFD0C5AC));
    _fill(canvas, const [
      Offset(5, -10),
      Offset(48, -27),
      Offset(48, 15),
      Offset(5, 32),
    ], const Color(0xFF8FA1A7));
    // Chimney, two roof slopes, and a narrow illuminated eave.
    _fill(canvas, const [
      Offset(22, -43),
      Offset(22, -82),
      Offset(35, -78),
      Offset(35, -38),
    ], const Color(0xFF9CAEB0));
    canvas.drawOval(
      const Rect.fromLTWH(19, -86, 19, 8),
      Paint()..color = const Color(0xFFCDD8CA),
    );
    _fill(canvas, const [
      Offset(-53, -25),
      Offset(-17, -65),
      Offset(45, -48),
      Offset(5, -8),
    ], const Color(0xFF477D90));
    _fill(canvas, const [
      Offset(45, -48),
      Offset(57, -27),
      Offset(5, -8),
    ], const Color(0xFF31556F));
    canvas.drawPath(
      Path()
        ..moveTo(-53, -25)
        ..lineTo(5, -8)
        ..lineTo(57, -27),
      Paint()
        ..color = const Color(0xFFB5D9D5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
    for (var i = 1; i < 5; i++) {
      final t = i / 5;
      final a = Offset.lerp(const Offset(-53, -25), const Offset(5, -8), t)!;
      final b = Offset.lerp(const Offset(-17, -65), const Offset(45, -48), t)!;
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = const Color(0x4453B9C3)
          ..strokeWidth = 1,
      );
    }
    _fill(canvas, const [
      Offset(-16, 25),
      Offset(-16, -1),
      Offset(-3, 3),
      Offset(-3, 29),
    ], const Color(0xFF35485B));
    _fill(canvas, const [
      Offset(-38, -12),
      Offset(-23, -8),
      Offset(-23, 7),
      Offset(-38, 3),
    ], const Color(0xFFFFE4AD));
    _fill(canvas, const [
      Offset(18, -5),
      Offset(35, -12),
      Offset(35, 4),
      Offset(18, 11),
    ], const Color(0xFFB9F1E2));
    canvas.drawLine(
      const Offset(26, -8),
      const Offset(26, 7),
      Paint()
        ..color = const Color(0xFF627C87)
        ..strokeWidth = 1.5,
    );

    // A perspective-compressed wheel makes the building a mechanical workshop.
    canvas.save();
    canvas.translate(-46, 2);
    canvas.scale(.8, 1);
    canvas.drawCircle(
      Offset.zero,
      23,
      Paint()..color = const Color(0xFF293E52),
    );
    canvas.drawCircle(
      Offset.zero,
      22,
      Paint()
        ..color = const Color(0xFFD7C99F)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    canvas.drawCircle(
      Offset.zero,
      16,
      Paint()
        ..color = const Color(0xFF91D8D4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
    for (var i = 0; i < 8; i++) {
      final direction = Offset(
        math.cos(i * math.pi / 4),
        math.sin(i * math.pi / 4),
      );
      canvas.drawLine(
        direction * 5,
        direction * 20,
        Paint()
          ..color = const Color(0xFFCFCAA7)
          ..strokeWidth = 1.6,
      );
    }
    canvas.drawCircle(Offset.zero, 4, Paint()..color = const Color(0xFFFFE7AE));
    canvas.restore();
  }

  void _drawPine(Canvas canvas, Offset position, double scale) {
    canvas.save();
    canvas.translate(position.dx, position.dy);
    canvas.scale(scale);
    canvas.drawOval(
      const Rect.fromLTWH(-19, -4, 43, 13),
      Paint()..color = const Color(0x22304A52),
    );
    canvas.drawLine(
      Offset.zero,
      const Offset(0, -33),
      Paint()
        ..color = const Color(0xFF364C59)
        ..strokeWidth = 3,
    );
    _fill(canvas, const [
      Offset(0, -64),
      Offset(-18, -23),
      Offset(18, -23),
    ], const Color(0xFF407D77));
    _fill(canvas, const [
      Offset(0, -64),
      Offset(0, -23),
      Offset(18, -23),
    ], const Color(0xFF2F5F60));
    _fill(canvas, const [
      Offset(0, -44),
      Offset(-23, -8),
      Offset(23, -8),
    ], const Color(0xFF508B7C));
    _fill(canvas, const [
      Offset(0, -44),
      Offset(0, -8),
      Offset(23, -8),
    ], const Color(0xFF34655F));
    canvas.restore();
  }

  void _drawLantern(Canvas canvas, Offset position) {
    final glow = Rect.fromCircle(
      center: position.translate(0, -16),
      radius: 13,
    );
    canvas.drawOval(
      glow,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x55FFE4A2), Color(0x00FFE4A2)],
        ).createShader(glow),
    );
    canvas.drawLine(
      position,
      position.translate(0, -15),
      Paint()
        ..color = const Color(0xFF455064)
        ..strokeWidth = 2,
    );
    canvas.drawRect(
      Rect.fromLTWH(position.dx - 3, position.dy - 21, 6, 9),
      Paint()..color = const Color(0xFFFFE3A0),
    );
    _fill(canvas, [
      position.translate(-5, -21),
      position.translate(0, -26),
      position.translate(5, -21),
    ], const Color(0xFF556077));
  }

  void _drawFloatingStone(Canvas canvas, Offset position, double scale) {
    canvas.save();
    canvas.translate(position.dx, position.dy);
    canvas.scale(scale);
    _fill(canvas, const [
      Offset(-11, 0),
      Offset(0, -6),
      Offset(13, 0),
      Offset(2, 8),
    ], const Color(0xFF6B819A));
    _fill(canvas, const [
      Offset(-11, 0),
      Offset(2, 8),
      Offset(0, 27),
      Offset(-8, 17),
    ], const Color(0xFF35435D));
    _fill(canvas, const [
      Offset(2, 8),
      Offset(13, 0),
      Offset(9, 17),
      Offset(0, 27),
    ], const Color(0xFF485772));
    canvas.restore();
  }

  /// Shared atmosphere used by the overview and destination scenes.
  void drawAtmosphere(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final glow = Rect.fromLTWH(0, 0, w, h);
    canvas.drawRect(
      glow,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(.3, -.4),
          radius: 1.1,
          colors: [Color(0xFF35465D), Color(0xFF1D2A40), Color(0xFF111B2C)],
        ).createShader(glow),
    );
    for (var i = 0; i < 65; i++) {
      final point = Offset((i * 137.17 + 31) % w, (i * 83.71 + 27) % h);
      canvas.drawCircle(
        point,
        i % 7 == 0 ? 1.5 : .65,
        Paint()..color = const Color(0x66E8E1C7),
      );
    }
    // Distant mountain shelves and drifting cloud banks provide scale.
    for (var i = 0; i < 7; i++) {
      final x = w * (i / 6), y = h * (.38 + (i % 3) * .18);
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(.22 + (i % 3) * .1);
      _fill(canvas, const [
        Offset(-100, 0),
        Offset(100, -10),
        Offset(70, 45),
        Offset(0, 100),
        Offset(-65, 60),
      ], const Color(0x33435870));
      canvas.restore();
    }
    for (var i = 0; i < 6; i++) {
      final rect = Rect.fromCenter(
        center: Offset(w * (i / 5), h * (.3 + (i % 3) * .25)),
        width: w * .6,
        height: h * .16,
      );
      canvas.drawOval(
        rect,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0x186DBBC7), Color(0x006DBBC7)],
          ).createShader(rect),
      );
    }
  }

  void _window(
    Canvas c,
    double x,
    double y, {
    Color color = const Color(0xFFF8DFA4),
  }) {
    final rect = Rect.fromLTWH(x - 6, y - 11, 12, 22);
    c.drawRRect(
      RRect.fromRectAndCorners(
        rect,
        topLeft: const Radius.circular(6),
        topRight: const Radius.circular(6),
      ),
      Paint()..color = color,
    );
    c.drawLine(
      Offset(x, y - 9),
      Offset(x, y + 11),
      Paint()
        ..color = const Color(0xFF59717D)
        ..strokeWidth = 1.5,
    );
    c.drawLine(
      Offset(x - 6, y + 1),
      Offset(x + 6, y + 1),
      Paint()
        ..color = const Color(0xFF59717D)
        ..strokeWidth = 1.5,
    );
  }

  void _drawArchive(Canvas c) {
    c.drawOval(
      const Rect.fromLTWH(-61, -7, 128, 47),
      Paint()..color = const Color(0x44304450),
    );
    _fill(c, const [
      Offset(-52, -36),
      Offset(4, -22),
      Offset(4, 28),
      Offset(-52, 13),
    ], const Color(0xFFD5CCB7));
    _fill(c, const [
      Offset(4, -22),
      Offset(53, -40),
      Offset(53, 12),
      Offset(4, 28),
    ], const Color(0xFF95A5A7));
    _fill(c, const [
      Offset(-61, -38),
      Offset(-21, -70),
      Offset(39, -58),
      Offset(4, -20),
    ], const Color(0xFF74799B));
    _fill(c, const [
      Offset(39, -58),
      Offset(61, -41),
      Offset(4, -20),
    ], const Color(0xFF4F5D81));
    for (var i = 0; i < 4; i++) {
      c.drawLine(
        Offset(-50 + i * 13, -39 + i * 3),
        Offset(-20 + i * 13, -66 + i * 3),
        Paint()..color = const Color(0x668AD3D0),
      );
    }
    // Tall archive tower and illuminated reading windows.
    c.drawRect(
      const Rect.fromLTWH(23, -80, 25, 51),
      Paint()..color = const Color(0xFFC4C6B8),
    );
    _fill(c, const [
      Offset(20, -81),
      Offset(35, -111),
      Offset(52, -81),
    ], const Color(0xFF69789A));
    c.drawLine(
      const Offset(35, -111),
      const Offset(35, -122),
      Paint()
        ..color = const Color(0xFFE5D5AC)
        ..strokeWidth = 2,
    );
    _window(c, 35, -60);
    _window(c, -36, -9);
    _window(c, -15, -3);
    _window(c, 21, 0, color: const Color(0xFFB9E8D9));
    c.drawRect(
      const Rect.fromLTWH(-1, 4, 13, 23),
      Paint()..color = const Color(0xFF3C5266),
    );
    // An open book on a small stone lectern.
    c.drawRect(
      const Rect.fromLTWH(-61, 8, 7, 19),
      Paint()..color = const Color(0xFF93A8B4),
    );
    _fill(c, const [
      Offset(-73, 7),
      Offset(-60, 2),
      Offset(-57, 7),
      Offset(-43, 3),
      Offset(-43, 14),
      Offset(-57, 18),
      Offset(-73, 14),
    ], const Color(0xFFF1E5C7));
  }

  void _drawObservatory(Canvas c) {
    c.drawOval(
      const Rect.fromLTWH(-57, -3, 115, 42),
      Paint()..color = const Color(0xFF7887A0),
    );
    c.drawRect(
      const Rect.fromLTWH(-45, -40, 90, 55),
      Paint()..color = const Color(0xFFA8B6BF),
    );
    c.drawOval(
      const Rect.fromLTWH(-45, -5, 90, 38),
      Paint()..color = const Color(0xFFA8B6BF),
    );
    final dome = Path()
      ..moveTo(-50, -40)
      ..cubicTo(-49, -107, 49, -107, 50, -40)
      ..close();
    c.drawPath(
      dome,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF8CB9C9), Color(0xFF4A688B), Color(0xFF304565)],
        ).createShader(const Rect.fromLTWH(-50, -95, 100, 60)),
    );
    for (final x in [-28.0, 0.0, 28.0]) {
      c.drawPath(
        Path()
          ..moveTo(0, -90)
          ..quadraticBezierTo(x, -76, x * 1.5, -40),
        Paint()
          ..color = const Color(0x88E1D6AF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
    c.drawLine(
      const Offset(-50, -40),
      const Offset(50, -40),
      Paint()
        ..color = const Color(0xFFE0D3AA)
        ..strokeWidth = 4,
    );
    for (final x in [-28.0, 0.0, 28.0]) {
      _window(c, x, -9, color: const Color(0xFFC3EEE7));
    }
    c.save();
    c.translate(21, -69);
    c.rotate(-.5);
    c.drawRect(
      const Rect.fromLTWH(-4, -7, 55, 14),
      Paint()..color = const Color(0xFFD4C9AB),
    );
    c.drawRect(
      const Rect.fromLTWH(45, -10, 8, 20),
      Paint()..color = const Color(0xFF718EAA),
    );
    c.drawOval(
      const Rect.fromLTWH(49, -9, 7, 18),
      Paint()..color = const Color(0xFFC2F7EC),
    );
    c.restore();
    c.drawCircle(
      const Offset(-65, -31),
      15,
      Paint()
        ..color = const Color(0xFFDFCD9F)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    c.drawLine(
      const Offset(-65, -17),
      const Offset(-65, 16),
      Paint()
        ..color = const Color(0xFFB7B8B2)
        ..strokeWidth = 4,
    );
  }

  void _drawBeacon(Canvas c) {
    _fill(c, const [
      Offset(-28, 20),
      Offset(-16, -70),
      Offset(17, -70),
      Offset(30, 20),
      Offset(0, 32),
    ], const Color(0xFFB8C9CB));
    _fill(c, const [
      Offset(0, -70),
      Offset(17, -70),
      Offset(30, 20),
      Offset(0, 32),
    ], const Color(0xFF708EA6));
    for (var i = 0; i < 4; i++) {
      c.drawLine(
        Offset(-19 - i * 2, -52 + i * 19),
        Offset(21 + i * 2, -52 + i * 19),
        Paint()
          ..color = const Color(0x6692A8B6)
          ..strokeWidth = 2,
      );
    }
    c.drawRect(
      const Rect.fromLTWH(-24, -103, 48, 34),
      Paint()..color = const Color(0xFF37546B),
    );
    for (final x in [-23.0, 23.0]) {
      c.drawLine(
        Offset(x, -103),
        Offset(x, -69),
        Paint()
          ..color = const Color(0xFFE4D8B5)
          ..strokeWidth = 3,
      );
    }
    _fill(c, const [
      Offset(-32, -103),
      Offset(0, -127),
      Offset(32, -103),
    ], const Color(0xFF7C9BAC));
    c.drawLine(
      const Offset(-30, -68),
      const Offset(30, -68),
      Paint()
        ..color = const Color(0xFFE4D8B5)
        ..strokeWidth = 4,
    );
    final glow = Rect.fromCircle(center: const Offset(0, -85), radius: 65);
    c.drawCircle(
      const Offset(0, -85),
      65,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x77BFF5E8), Color(0x00BFF5E8)],
        ).createShader(glow),
    );
    _fill(c, const [
      Offset(0, -102),
      Offset(9, -85),
      Offset(0, -72),
      Offset(-9, -85),
    ], const Color(0xFFE1FFF2));
    _fill(c, const [
      Offset(-5, -85),
      Offset(-130, -110),
      Offset(-130, -68),
    ], const Color(0x22BFF5E8));
    _fill(c, const [
      Offset(5, -85),
      Offset(130, -110),
      Offset(130, -68),
    ], const Color(0x22BFF5E8));
    _window(c, 0, -32);
    // Low garden walls and a pennant mark the landing.
    c.drawLine(
      const Offset(56, -18),
      const Offset(56, 21),
      Paint()
        ..color = const Color(0xFFE1D5AF)
        ..strokeWidth = 2,
    );
    _fill(c, const [
      Offset(56, -18),
      Offset(77, -11),
      Offset(56, -5),
    ], const Color(0xFF85C9BA));
  }

  Path _polygon(List<Offset> points) => Path()..addPolygon(points, true);

  void _fill(Canvas canvas, List<Offset> points, Color color) {
    canvas.drawPath(_polygon(points), Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant WorldMapPainter oldDelegate) =>
      oldDelegate.highlight != highlight;
}
