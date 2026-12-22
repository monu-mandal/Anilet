import 'dart:math';
import 'package:flutter/material.dart';
import 'model.dart';

Set<String> spriteAssets = {};

const colors = [
  Color(0xffe7829c),
  Color(0xff615383),
  Color(0xff58969c),
  Color(0xffdb8651),
];
const ink = Color(0xff473457);

class Sprite extends StatefulWidget {
  final int id;
  final String pose;
  final int? outfit, room;
  const Sprite(this.id, this.pose, {this.outfit, this.room, super.key});
  @override
  State<Sprite> createState() => _SpriteState();
}

class _SpriteState extends State<Sprite> with SingleTickerProviderStateMixin {
  late final clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();
  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final name = cast[w.id].$1.toLowerCase();
    final path = 'assets/sprites/${name}_${w.pose}.png';
    // Replacement sprites sit in front of the same animated background.
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: AnimatedBuilder(
        animation: clock,
        builder: (_, child) => CustomPaint(
          painter: Studio(w, clock.value, false),
          child: Transform.translate(
            offset: Offset(0, 3 * sin(clock.value * pi * 2)),
            child: !spriteAssets.contains(path)
                ? CustomPaint(
                    painter: Studio(w, clock.value, true),
                    child: const SizedBox.expand(),
                  )
                : Image.asset(
                    path,
                    fit: BoxFit.contain,
                    errorBuilder: (_, error, stack) => CustomPaint(
                      painter: Studio(w, clock.value, true),
                      child: const SizedBox.expand(),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class Studio extends CustomPainter {
  final Sprite w;
  final double t;
  final bool character;
  Studio(this.w, this.t, this.character);
  @override
  bool shouldRepaint(Studio old) => true;
  @override
  void paint(Canvas c, Size size) {
    final scale = min(size.width / 220, size.height / 210);
    final wave = sin(t * 2 * pi);
    final paint = Paint();
    void oval(double x, double y, double rx, double ry, Color color) {
      c.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2),
        paint
          ..color = color
          ..style = PaintingStyle.fill,
      );
    }

    void box(
      double x,
      double y,
      double width,
      double height,
      double r,
      Color color,
    ) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, width, height),
          Radius.circular(r),
        ),
        paint
          ..color = color
          ..style = PaintingStyle.fill,
      );
    }

    void path(Path p, Color color, {double stroke = 0}) {
      c.drawPath(
        p,
        paint
          ..color = color
          ..strokeCap = StrokeCap.round
          ..strokeWidth = stroke
          ..style = stroke == 0 ? PaintingStyle.fill : PaintingStyle.stroke,
      );
    }

    const white = Color(0xfffffafa),
        skin = Color(0xffffe1cf),
        gold = Color(0xffffd379);
    final id = w.id, hair = colors[id];
    final dark = Color.lerp(hair, ink, .4)!;
    if (!character) {
      final bg = switch (w.room) {
        3 => 0xffffd8c7,
        4 => 0xffc2e8d9,
        5 => 0xff8882bf,
        _ => 0xffe6ddff,
      };
      c.drawColor(Color(bg), BlendMode.src);
      c.translate(size.width / 2, size.height / 2);
      c.scale(scale);
      box(-149, -84, 129, 151, 21, white);
      box(-143, -78, 117, 138, 17, const Color(0xffbcdcfb));
      oval(-107, -43, 18, 18, gold);
      for (var i = 0; i < 4; i++) {
        oval(-137 + i * 32, -5 + 6 * wave, 26, 13, white);
      }
      box(-89, -80, 6, 142, 0, white);
      box(-148, -28, 120, 6, 0, white);
      box(72, 18, 90, 7, 3, dark);
      for (int i = 0; i < 4; i++) {
        box(
          83 + i * 12,
          -21 + i % 2 * 8,
          10,
          39 - i % 2 * 8,
          2,
          [white, hair, gold, ink][i],
        );
      }
      for (int i = 0; i < 5; i++) {
        final x = 60 + i * 26.0, y = -86 + sin(i * .7) * 18;
        box(x, -110, 1, y + 110, 1, white);
        oval(x, y, w.room == 5 ? 10 : 4, w.room == 5 ? 12 : 4, gold);
      }
      box(-500, 77, 1000, 40, 0, const Color(0xffefbeab));
      return;
    }
    c.translate(size.width / 2, size.height / 2);
    c.scale(scale);
    final happy = w.pose == 'happy',
        sleep = w.pose == 'sleep',
        sad = w.pose == 'sad',
        study = w.pose == 'study',
        eat = w.pose == 'eat';
    final shirt = switch (w.outfit) {
      0 => const Color(0xffe66688),
      1 => const Color(0xff73c6ac),
      2 => const Color(0xff433e7c),
      _ => const Color(0xfffff5e3),
    };
    c.translate(
      0,
      happy
          ? -wave.abs() * 8
          : sad
          ? 7
          : 0,
    );
    c.rotate(
      sleep
          ? 0.18
          : sad
          ? -.08
          : wave * .025,
    );
    oval(0, -14, 70, 74, dark);
    if (id == 0 || id == 3) {
      for (final s in [-1.0, 1.0]) {
        oval(s * 58, -38, 24, id == 0 ? 43 : 26, dark);
        oval(s * 58, -45, 21, id == 0 ? 34 : 22, hair);
      }
    }
    if (id == 2) box(-68, -29, 136, 110, 30, dark);
    box(-40, 32, 80, 66, 25, dark);
    box(-37, 34, 74, 63, 23, shirt);
    path(
      Path()
        ..moveTo(-27, 37)
        ..lineTo(0, 65)
        ..lineTo(27, 37),
      hair,
    );
    oval(0, 56, 7, 6, gold);
    oval(0, -13, 67, 68, hair);
    oval(0, 0, 57, 48, skin);
    for (final s in [-1.0, 1.0]) {
      c.save();
      c.scale(s, 1);
      oval(36, 19, 10, 5, const Color(0xffffb3af));
      if (sleep || happy || t > .96) {
        path(
          Path()
            ..moveTo(12, 5)
            ..quadraticBezierTo(23, happy ? -10 : 15, 33, 5),
          ink,
          stroke: 4,
        );
      } else {
        final y = study ? 9.0 : 4.0;
        oval(23, y, 9, 14, ink);
        oval(23, y + 4, 7, 8, dark);
        oval(20, y - 6, 3.7, 4, white);
        oval(26, y + 5, 2, 2, gold);
        if (sad)
          path(
            Path()
              ..moveTo(12, -17)
              ..lineTo(32, -10),
            ink,
            stroke: 3,
          );
      }
      oval(happy ? 55 : 39, happy ? 32 + wave * 6 : 76, 13, 14, shirt);
      oval(happy ? 59 : 39, happy ? 22 + wave * 6 : 70, 9, 10, skin);
      c.restore();
    }
    path(
      Path()
        ..moveTo(-6, 23)
        ..quadraticBezierTo(0, sad ? 15 : 30, 6, 23),
      ink,
      stroke: 2.4,
    );
    path(
      Path()
        ..moveTo(-59, 18)
        ..quadraticBezierTo(-81, -67, 0, -78)
        ..quadraticBezierTo(68, -72, 58, 21)
        ..quadraticBezierTo(48, -12, 27, -37)
        ..quadraticBezierTo(36, -16, 37, -11)
        ..quadraticBezierTo(7, -21, -3, -42)
        ..quadraticBezierTo(-1, -19, 7, -12)
        ..quadraticBezierTo(-15, -15, -26, -36)
        ..quadraticBezierTo(-50, -19, -59, 18),
      hair,
    );
    for (int i = 0; i < 3; i++) {
      oval(-36 + i * 10, -46 - i * 4, 4, 2, white.withAlpha(150));
    }
    for (int i = 0; i < 5; i++) {
      oval(48 + cos(i * pi * .4) * 8, -32 + sin(i * pi * .4) * 8, 5, 5, white);
    }
    oval(48, -32, 5, 5, gold);
    if (study) {
      for (final s in [-1.0, 1.0]) {
        c.save();
        c.scale(s, 1);
        path(
          Path()
            ..moveTo(0, 68)
            ..lineTo(47, 55)
            ..lineTo(47, 88)
            ..lineTo(0, 99),
          dark,
        );
        path(
          Path()
            ..moveTo(3, 65)
            ..lineTo(44, 54),
          white,
          stroke: 4,
        );
        c.restore();
      }
      oval(-28 + wave * 5, 68, 3, 11, gold);
    }
    if (eat) {
      oval(0, 41 + wave * 8, 23, 17, gold);
      oval(0, 38 + wave * 8, 19, 13, hair);
      oval(0, 38 + wave * 8, 6, 5, skin);
    }
    if (sleep || happy) {
      final tp = TextPainter(
        text: TextSpan(
          text: sleep ? 'Z z' : '♥',
          style: TextStyle(
            fontSize: 24,
            color: happy ? Colors.pink : white,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(c, Offset(69, -76 + wave * 7));
    }
  }
}
