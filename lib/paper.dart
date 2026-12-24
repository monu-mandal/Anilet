part of 'main.dart';

// Draw the binding and pressed plants behind the content. The grain is seeded
// so turning a page or refreshing a timer never makes the paper shimmer.
class Stationery extends CustomPainter {
  final int paper;
  final bool cover;
  const Stationery(this.paper, {this.cover = false});
  static const shades = [
    0xfff8ebce,
    0xffffe7e5,
    0xffeee6f8,
    0xffffedbf,
    0xffe9eff5,
    0xffe3ebde,
  ];
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height, rand = Random(43);
    final p = Paint();
    void box(double x, double y, double a, double b, int color) {
      c.drawRect(Rect.fromLTWH(x, y, a, b), p..color = Color(color));
    }

    c.save();
    c.clipRRect(
      RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(9)),
    );
    box(0, 0, w, h, cover ? 0xffe3ddca : shades[paper]);
    if (cover) {
      box(w * .58, 0, w * .42, h, 0xff516957);
      box(0, h * .68, w, h * .32, 0xffb79c78);
      final tear = Path()
        ..moveTo(0, 0)
        ..lineTo(w * .81, 0);
      for (int i = 0; i <= 48; i++) {
        tear.lineTo(w * (.8 - i * .016) + rand.nextDouble() * 8, h * i / 65);
      }
      c.drawPath(tear..close(), p..color = const Color(0xfff4e9d6));
      for (int i = 0; i < 22; i++) {
        for (double x = 28; x < w * (.76 - i * .03); x += 10) {
          box(x, i * 10.0 + 6, rand.nextDouble() * 8, 1.6, 0x666e5036);
        }
      }
    } else {
      for (double y = 14; y < h - 12; y += 10) {
        box(w - 11, y, 1, 5, 0x66595549);
      }
      for (double x = 26; x < w - 12; x += 10) {
        box(x, 10, 5, 1, 0x66595549);
        box(x, h - 11, 5, 1, 0x66595549);
      }
    }
    for (int i = 0; i < min(9000, w * h / 34); i++) {
      box(
        rand.nextDouble() * w,
        rand.nextDouble() * h,
        rand.nextDouble() * 3,
        .75,
        i.isEven ? 0x21855734 : 0x55ffffff,
      );
    }
    box(10, 0, 10, h, 0x17624536);
    for (double y = 18; y < h - 6; y += 22) {
      c.drawCircle(Offset(15, y), 4, p..color = const Color(0xff493f35));
      box(0, y - 2, 16, 4, 0xff695e52);
      box(0, y - 1, 15, 1, 0xffeeeade);
    }
    void leaf(double x, double y, double angle, double length, int color) {
      c.save();
      c.translate(x, y);
      c.rotate(angle);
      final b = length * .32;
      final path = Path()
        ..quadraticBezierTo(-b, -length * .7, 0, -length)
        ..quadraticBezierTo(b, -length * .55, 0, 0);
      c.drawPath(path, p..color = Color(color));
      c.restore();
    }

    void sprig(double x, double y, double scale, double angle) {
      c.save();
      c.translate(x, y);
      c.rotate(angle);
      c.scale(scale);
      c.drawLine(
        Offset.zero,
        const Offset(0, -100),
        p
          ..color = const Color(0xff64684c)
          ..strokeWidth = 1.8,
      );
      for (int j = 1; j < 7; j++) {
        leaf(
          0,
          -j * 13.0,
          j.isEven ? .73 : -.85,
          36 - j * 1.6,
          j.isEven ? 0xff76815a : 0xff424f3b,
        );
      }
      for (int i = 0; i < 5; i++) {
        c.save();
        c.translate(0, -100);
        c.rotate(i * 2 * pi / 5);
        c.drawOval(
          const Rect.fromLTWH(-9, -24, 18, 27),
          p..color = Color(i.isEven ? 0xffb593af : 0xffdfc6d4),
        );
        c.restore();
      }
      c.drawCircle(
        const Offset(0, -100),
        5,
        p..color = const Color(0xffd49c42),
      );
      c.restore();
    }

    sprig(cover ? w * .46 : 74, h + 6, cover ? 1.18 : .56, -.76);
    if (cover) sprig(w - 12, h * .36, .92, -.4);
    c.save();
    c.translate(cover ? w * .55 : w - 38, cover ? h * .19 : 38);
    c.rotate(.22);
    c.scale(cover ? 1.05 : .52);
    for (final sign in [-1.0, 1.0]) {
      c.save();
      c.scale(sign, 1);
      for (final upper in [false, true]) {
        final wing = upper
            ? (Path()
                ..moveTo(0, 4)
                ..cubicTo(7, -24, 56, -46, 43, -14)
                ..quadraticBezierTo(39, 7, 0, 7))
            : (Path()
                ..quadraticBezierTo(48, -9, 29, 26)
                ..quadraticBezierTo(11, 42, 0, 0));
        c.drawPath(wing, p..color = const Color(0xff273530));
        c.save();
        c.scale(.84);
        c.drawPath(
          wing,
          p
            ..color = Color(
              cover ? (upper ? 0xff729580 : 0xffabb96c) : 0xff7494ba,
            ),
        );
        for (int i = 0; i < 4; i++) {
          leaf(
            1,
            2,
            upper ? .92 + i * .17 : 1.68 + i * .21,
            upper ? 34 : 26,
            0x7741524a,
          );
        }
        c.restore();
      }
      c.drawLine(
        Offset.zero,
        const Offset(9, -24),
        p
          ..strokeWidth = 1
          ..color = const Color(0xff293831),
      );
      c.restore();
    }
    c.drawOval(
      const Rect.fromLTWH(-3, -11, 6, 30),
      p..color = const Color(0xff273530),
    );
    c.restore();
    c.restore();
  }

  @override
  bool shouldRepaint(Stationery old) =>
      old.paper != paper || old.cover != cover;
}

Widget stationery(int paper, Widget child, {bool cover = false}) => Container(
  margin: const EdgeInsets.fromLTRB(4, 6, 8, 16),
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(9),
    boxShadow: const [
      BoxShadow(color: Color(0x39664432), blurRadius: 12, offset: Offset(3, 8)),
      BoxShadow(color: Color(0xffb7a68e), offset: Offset(5, 5)),
      BoxShadow(color: Color(0xfffbf5e9), offset: Offset(3, 3)),
    ],
  ),
  child: CustomPaint(
    painter: Stationery(paper, cover: cover),
    child: child,
  ),
);

Widget scrapLabel(String label) => Container(
  color: const Color(0xff344940),
  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
  child: Text(
    label,
    textAlign: TextAlign.center,
    style: const TextStyle(
      color: Colors.white,
      letterSpacing: 1.6,
      fontSize: 12,
    ),
  ),
);
