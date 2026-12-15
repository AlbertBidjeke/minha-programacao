import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

enum Daylight { morning, afternoon, sunset, night }

Daylight lightAt(int hour) => switch (hour) {
  < 6 || >= 18 => Daylight.night,
  < 12 => Daylight.morning,
  < 16 => Daylight.afternoon,
  _ => Daylight.sunset,
};

/// Time of day is local. No location or network access is needed.
class DaySky extends StatelessWidget {
  final DateTime now;
  const DaySky({super.key, required this.now});
  @override
  Widget build(BuildContext context) {
    final m = now.hour * 60 + now.minute;
    return RepaintBoundary(
      child: TweenAnimationBuilder<double>(
        key: ValueKey(m),
        tween: Tween(begin: 0, end: 1),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 1800),
        curve: Curves.easeOutCubic,
        builder: (_, motion, _) =>
            CustomPaint(painter: SkyPainter(m, motion), size: Size.infinite),
      ),
    );
  }
}

class SkyPainter extends CustomPainter {
  final int minute;
  final double motion;
  const SkyPainter(this.minute, this.motion);
  Daylight get light => lightAt(minute ~/ 60);
  bool get night => light == Daylight.night;
  double get phase => ((minute - 360) % 720) / 720;
  Offset get center => Offset(
    122 + 76 * phase,
    55 - 26 * math.sin(math.pi * phase) + 7 * (1 - motion),
  );
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 240, size.height / 100);
    const rect = Rect.fromLTWH(0, 0, 240, 100);
    canvas.clipRect(rect);
    final p = Paint();
    void shape(Path a, int c) => canvas.drawPath(a, p..color = Color(c));
    void circle(double x, double y, double r, int c) =>
        canvas.drawCircle(Offset(x, y), r, p..color = Color(c));
    final (sky, orb, far, mid, near) = switch (light) {
      Daylight.morning => (
        0xffffdec7,
        0xffffb34c,
        0xffecb5ac,
        0xffb398c6,
        0xff90629f,
      ),
      Daylight.afternoon => (
        0xffcce8ff,
        0xffffca57,
        0xffadd5de,
        0xff8faec4,
        0xff74699f,
      ),
      Daylight.sunset => (
        0xffffc3a3,
        0xffff844c,
        0xffe6989c,
        0xffbc88ac,
        0xff874b85,
      ),
      Daylight.night => (
        0xff332955,
        0xffffedbd,
        0xff695583,
        0xff524374,
        0xff392e54,
      ),
    };
    canvas.drawRect(rect, p..color = Color(sky));
    final pos = center;
    if (night) {
      for (final (x, y) in [
        (57, 12),
        (92, 39),
        (119, 16),
        (153, 9),
        (167, 55),
        (216, 14),
        (229, 42),
      ]) {
        circle(
          x.toDouble(),
          y.toDouble(),
          1.3 + .4 * math.sin(x + motion * 6),
          orb,
        );
      }
      circle(pos.dx, pos.dy, 16, orb);
      circle(pos.dx + 7, pos.dy - 5, 15, sky);
    } else {
      canvas.drawCircle(
        pos,
        57,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0xffffee98), Color(0x00ffeda0)],
          ).createShader(Rect.fromCircle(center: pos, radius: 57)),
      );
      circle(pos.dx, pos.dy, 22, orb);
      final cloud = Paint()
        ..color = const Color(0xcffff8ee)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      for (final (x, y, w) in [
        (90, 41, 46),
        (103, 35, 15),
        (181, 21, 36),
        (194, 26, 15),
      ]) {
        final a = Offset(x + 4 * motion, y.toDouble());
        canvas.drawLine(a, a.translate(w.toDouble(), 0), cloud);
      }
      for (final (x, y) in [(75, 21), (93, 13)]) {
        canvas.drawPath(
          Path()
            ..moveTo(x.toDouble(), y.toDouble())
            ..relativeQuadraticBezierTo(4, -1, 7, 4)
            ..relativeQuadraticBezierTo(1, -5, 7, -6),
          Paint()
            ..color = const Color(0xff85506f)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
    }
    shape(
      Path()
        ..moveTo(20, 100)
        ..quadraticBezierTo(63, 54, 118, 63)
        ..quadraticBezierTo(173, 72, 240, 44)
        ..lineTo(240, 100),
      far,
    );
    shape(
      Path()
        ..moveTo(0, 100)
        ..quadraticBezierTo(46, 52, 121, 74)
        ..quadraticBezierTo(196, 96, 240, 65)
        ..lineTo(240, 100),
      mid,
    );
    shape(
      Path()
        ..moveTo(72, 100)
        ..quadraticBezierTo(156, 91, 193, 72)
        ..quadraticBezierTo(224, 56, 240, 63)
        ..lineTo(240, 100),
      near,
    );
    shape(
      Path()
        ..moveTo(183, 78)
        ..lineTo(183, 65)
        ..lineTo(191, 58)
        ..lineTo(204, 65)
        ..lineTo(204, 78),
      night ? 0xffa285aa : 0xfffff2d3,
    );
    shape(
      Path()
        ..moveTo(180, 65)
        ..lineTo(190, 56)
        ..lineTo(198, 56)
        ..lineTo(207, 65)
        ..lineTo(198, 65)
        ..lineTo(191, 59)
        ..lineTo(184, 65),
      0xff984965,
    );
    canvas.drawRect(
      const Rect.fromLTWH(189, 69, 4, 9),
      p..color = const Color(0xff794366),
    );
    canvas.drawRect(
      const Rect.fromLTWH(198, 68, 4, 4),
      p..color = Color(night ? 0xffffdb72 : 0xff794366),
    );
    shape(
      Path()
        ..moveTo(212, 75)
        ..quadraticBezierTo(204, 70, 211, 42)
        ..quadraticBezierTo(215, 34, 219, 58)
        ..quadraticBezierTo(223, 74, 212, 75)
        ..moveTo(226, 74)
        ..quadraticBezierTo(221, 57, 228, 50)
        ..quadraticBezierTo(232, 49, 234, 64)
        ..quadraticBezierTo(235, 72, 226, 74),
      night ? 0xff251f3c : 0xff664774,
    );
    shape(
      Path()
        ..moveTo(122, 100)
        ..quadraticBezierTo(174, 68, 240, 77)
        ..lineTo(240, 100),
      night ? 0xff282243 : 0xff704779,
    );
    shape(
      Path()
        ..moveTo(60, 100)
        ..quadraticBezierTo(146, 75, 222, 100),
      night ? 0xff473758 : 0xffb989af,
    );
    shape(
      Path()
        ..moveTo(191, 78)
        ..quadraticBezierTo(213, 83, 193, 87)
        ..quadraticBezierTo(173, 91, 209, 100)
        ..lineTo(195, 100)
        ..quadraticBezierTo(172, 92, 190, 86)
        ..quadraticBezierTo(207, 81, 191, 78),
      night ? 0xffad88a9 : 0xffffceb1,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(SkyPainter old) =>
      old.minute != minute || old.motion != motion;
}
