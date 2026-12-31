import 'package:flutter/material.dart';

/// Decorative scenes accompany the section title. Answer choices stay neutral.
class HcqHeading extends StatelessWidget {
  const HcqHeading({
    super.key,
    required this.section,
    required this.title,
    required this.style,
  });
  final int section;
  final String title;
  final TextStyle style;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final compact =
          box.maxWidth < 350 || MediaQuery.textScalerOf(context).scale(16) > 21;
      final label = Semantics(header: true, child: Text(title, style: style));
      final picture = HcqArt(
        section: section,
        width: compact
            ? 88
            : box.maxWidth < 460
            ? 108
            : 146,
      );
      if (compact) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [picture, label],
        );
      }
      return Row(
        children: [
          Expanded(child: label),
          const SizedBox(width: 12),
          picture,
        ],
      );
    },
  );
}

class HcqArt extends StatelessWidget {
  const HcqArt({super.key, required this.section, this.width = 54});
  final int section;
  final double width;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size(width, width * 2 / 3),
        painter: _Scene(section),
      ),
    ),
  );
}

class _Scene extends CustomPainter {
  const _Scene(this.index);
  final int index;
  static const dark = Color(0xff183c36),
      pine = Color(0xff16695b),
      green = Color(0xff55a994),
      coral = Color(0xffe77650),
      gold = Color(0xffffc461),
      peach = Color(0xffffbe91),
      umber = Color(0xff98583d),
      violet = Color(0xff7764a9),
      white = Color(0xfffffdf7);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 150);
    final paint = Paint();
    void fill(Path path, Color c) => canvas.drawPath(path, paint..color = c);
    void box(double x, double y, double w, double h, Color c, [double r = 0]) =>
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h),
            Radius.circular(r),
          ),
          paint..color = c,
        );
    void dot(double x, double y, double r, Color c) =>
        canvas.drawCircle(Offset(x, y), r, paint..color = c);
    void line(
      double x,
      double y,
      double a,
      double b,
      Color c, [
      double w = 2,
    ]) => canvas.drawLine(
      Offset(x, y),
      Offset(a, b),
      Paint()
        ..strokeWidth = w
        ..strokeCap = StrokeCap.round
        ..color = c,
    );
    void leaf(double x, double y, Color color) {
      fill(
        Path()
          ..moveTo(x, y)
          ..relativeQuadraticBezierTo(-19, 0, -18, -17)
          ..relativeQuadraticBezierTo(16, 0, 18, 17),
        color,
      );
      fill(
        Path()
          ..moveTo(x, y)
          ..relativeQuadraticBezierTo(-1, -18, 14, -21)
          ..relativeQuadraticBezierTo(3, 16, -14, 21),
        green,
      );
    }

    void person(
      double x,
      double y,
      double scale,
      Color shirt,
      Color skin, {
      bool flip = false,
      bool curls = false,
    }) {
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(flip ? -scale : scale, scale);
      if (curls) {
        for (final p in const [
          Offset(-11, -6),
          Offset(-5, -12),
          Offset(4, -11),
          Offset(-13, 3),
          Offset(-9, 9),
        ]) {
          dot(p.dx, p.dy, 7, dark);
        }
      }
      fill(
        Path()
          ..moveTo(-25, 40)
          ..quadraticBezierTo(-24, 13, -4, 13)
          ..quadraticBezierTo(19, 13, 22, 40)
          ..close(),
        shirt,
      );
      box(-6, 4, 11, 17, skin, 5);
      box(-10, -13, 22, 27, skin, 10);
      fill(
        Path()
          ..moveTo(-11, 5)
          ..cubicTo(-24, -15, 6, -24, 14, -9)
          ..quadraticBezierTo(3, -11, -4, -1)
          ..close(),
        dark,
      );
      dot(-7, 1, 3, skin);
      dot(7, -2, 1.3, dark);
      line(7, 7, 10, 6, dark, 1.2);
      canvas.restore();
    }

    final tint = const [
      0xffd9eee2,
      0xffffead3,
      0xffeae5fb,
      0xffdaf0ea,
      0xffffeed2,
      0xffe9e3fa,
      0xffffead3,
    ][index];
    fill(
      Path()
        ..moveTo(13, 66)
        ..cubicTo(2, 31, 45, 2, 76, 8)
        ..cubicTo(108, 11, 145, 24, 139, 62)
        ..cubicTo(135, 99, 23, 105, 13, 66),
      Color(tint),
    );
    switch (index) {
      case 0:
        // A portrait card with a small sprig.
        canvas.save();
        canvas.translate(74, 49);
        canvas.rotate(-.08);
        box(-48, -32, 96, 65, pine, 9);
        box(-45, -29, 90, 59, white, 7);
        person(-21, -2, .72, violet, umber, curls: true);
        box(4, -14, 29, 5, pine, 3);
        box(4, -2, 23, 4, green, 2);
        box(4, 8, 31, 4, green, 2);
        canvas.restore();
        leaf(118, 81, pine);
        dot(123, 19, 6, gold);
      case 1:
        dot(107, 25, 14, gold);
        box(19, 42, 38, 38, green, 2);
        for (final x in [25.0, 39.0]) {
          box(x, 49, 8, 9, white);
          box(x, 64, 8, 9, white);
        }
        box(54, 41, 57, 40, white);
        fill(
          Path()
            ..moveTo(45, 45)
            ..lineTo(82, 14)
            ..lineTo(120, 45)
            ..close(),
          coral,
        );
        box(63, 54, 14, 27, pine, 2);
        dot(74, 69, 1, gold);
        box(87, 54, 15, 14, green);
        line(94, 54, 94, 68, white);
        line(87, 61, 102, 61, white);
        line(14, 81, 135, 81, dark);
        line(124, 52, 124, 80, pine, 3);
        dot(124, 49, 11, pine);
        leaf(124, 68, green);
      case 2:
        person(42, 52, .83, pine, peach);
        person(109, 52, .83, violet, umber, flip: true, curls: true);
        box(50, 12, 48, 25, white, 10);
        fill(
          Path()
            ..moveTo(59, 34)
            ..lineTo(55, 43)
            ..lineTo(74, 33),
          white,
        );
        for (final x in [63.0, 74.0, 85.0]) {
          dot(x, 24, 3, pine);
        }
        box(62, 47, 26, 17, green, 6);
        box(73, 50, 4, 11, white);
        box(70, 54, 10, 3, white);
      case 3:
        // A calendar and a protective shield.
        box(30, 22, 73, 60, white, 8);
        box(30, 22, 73, 18, coral, 6);
        for (final x in [46.0, 86.0]) {
          box(x, 15, 5, 14, dark, 3);
        }
        for (final x in [41.0, 56.0, 71.0, 86.0]) {
          for (final y in [46.0, 58.0, 70.0]) {
            box(x, y, 8, 5, green, 2);
          }
        }
        fill(
          Path()
            ..moveTo(104, 35)
            ..lineTo(126, 44)
            ..quadraticBezierTo(127, 75, 104, 86)
            ..quadraticBezierTo(81, 75, 82, 44)
            ..close(),
          pine,
        );
        leaf(105, 70, gold);
        line(105, 66, 105, 74, white);
      case 4:
        // Everyday schedules and food.
        dot(53, 45, 32, pine);
        dot(53, 45, 27, white);
        for (final p in const [
          Offset(53, 23),
          Offset(31, 45),
          Offset(75, 45),
          Offset(53, 67),
        ]) {
          dot(p.dx, p.dy, 2, green);
        }
        line(53, 45, 53, 30, dark, 3);
        line(53, 45, 65, 52, dark, 3);
        dot(53, 45, 3, coral);
        leaf(99, 47, pine);
        dot(91, 56, 14, coral);
        dot(108, 55, 14, gold);
        fill(
          Path()
            ..moveTo(68, 58)
            ..lineTo(131, 58)
            ..quadraticBezierTo(126, 84, 100, 84)
            ..quadraticBezierTo(73, 84, 68, 58),
          violet,
        );
        line(71, 62, 128, 62, white);
      case 6:
        // A pencil and three hand-drawn priorities.
        dot(53, 49, 28, green);
        dot(84, 36, 16, violet);
        dot(80, 68, 13, coral);
        canvas.save();
        canvas.translate(91, 77);
        canvas.rotate(.57);
        box(-6, -68, 12, 12, coral, 4);
        box(-6, -59, 12, 48, gold);
        line(-5, -57, 5, -57, white, 3);
        line(-3, -51, -3, -16, white);
        fill(
          Path()
            ..moveTo(-6, -11)
            ..lineTo(6, -11)
            ..lineTo(0, 0)
            ..close(),
          peach,
        );
        line(0, -3, 0, 0, dark, 3);
        canvas.restore();
      case 5:
        dot(105, 26, 13, gold);
        fill(
          Path()
            ..moveTo(14, 67)
            ..quadraticBezierTo(33, 32, 89, 70)
            ..lineTo(126, 77)
            ..quadraticBezierTo(58, 100, 14, 67),
          green,
        );
        fill(
          Path()
            ..moveTo(39, 81)
            ..quadraticBezierTo(102, 37, 137, 62)
            ..quadraticBezierTo(125, 94, 39, 81),
          pine,
        );
        person(59, 48, .84, coral, umber, curls: true);
        person(89, 52, .79, gold, peach, flip: true);
        leaf(120, 85, green);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Scene oldDelegate) => oldDelegate.index != index;
}
