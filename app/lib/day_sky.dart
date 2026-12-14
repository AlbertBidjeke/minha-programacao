import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// O relógio local define um ciclo ilustrativo, sem consultar a localização.
class DaySky extends StatelessWidget {
  final DateTime now;
  const DaySky({super.key, required this.now});
  @override
  Widget build(BuildContext context) {
    final minute = now.hour * 60 + now.minute;
    final still = MediaQuery.disableAnimationsOf(context);
    return RepaintBoundary(
      child: TweenAnimationBuilder<double>(
        key: ValueKey(minute),
        tween: Tween(begin: still ? 1.0 : 0.0, end: 1.0),
        duration: still ? Duration.zero : const Duration(milliseconds: 2600),
        builder: (_, motion, child) => CustomPaint(
          size: const Size(58, 50),
          painter: SkyPainter(minute, motion),
        ),
      ),
    );
  }
}

class SkyPainter extends CustomPainter {
  final int minute;
  final double motion;
  const SkyPainter(this.minute, this.motion);
  bool get night => minute < 360 || minute >= 1080;
  double get phase => ((minute - 360) % 720) / 720;
  Offset get center =>
      Offset(18 + 32 * phase, 35 - 16 * math.sin(math.pi * phase));
  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 68, size.height / 58);
    c.clipRect(const Rect.fromLTWH(0, 0, 68, 58));
    final p = Paint()..strokeCap = StrokeCap.round;
    final wave = math.sin(motion * math.pi);
    final sky = night
        ? const Color(0xff443667)
        : Color.lerp(
            const Color(0xffffba83),
            const Color(0xffafdfff),
            math.sin(math.pi * phase),
          )!;
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(1, 3, 66, 51),
        const Radius.circular(21),
      ),
      p..color = sky.withValues(alpha: night ? 1 : .38),
    );
    final pos = center.translate(
      -3 * (1 - motion),
      8 * math.pow(1 - motion, 3).toDouble() - 1.3 * wave,
    );
    if (night) {
      for (final (x, y) in [
        (12.0, 16.0),
        (30.0, 9.0),
        (51.0, 16.0),
        (56.0, 31.0),
        (18.0, 33.0),
      ]) {
        final pt = Offset(x, y);
        if ((pos - pt).distance < 15) continue;
        final r = 2.3 + 1.2 * math.sin(2 * math.pi * motion + x);
        p
          ..color = const Color(0xffffdf93)
          ..strokeWidth = 1.6;
        c.drawLine(pt.translate(-r, 0), pt.translate(r, 0), p);
        c.drawLine(pt.translate(0, -r), pt.translate(0, r), p);
      }
      final moon = Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: pos, radius: 12)),
        Path()..addOval(
          Rect.fromCircle(center: pos.translate(6, -4), radius: 10.5),
        ),
      );
      c.drawPath(moon, p..color = const Color(0xfffff3c2));
    } else {
      final sun = Color.lerp(
        const Color(0xffff803b),
        const Color(0xffffbc29),
        math.sin(math.pi * phase),
      )!;
      c.drawCircle(pos, 11, p..color = sun);
      c.save();
      c.translate(pos.dx, pos.dy);
      c.rotate(motion * math.pi / 6);
      p.strokeWidth = 2.7;
      for (var i = 0; i < 12; i++) {
        c.drawLine(const Offset(14, 0), Offset(17 + wave * 1.5, 0), p);
        c.rotate(math.pi / 6);
      }
      c.restore();
    }
    c.drawPath(
      Path()
        ..moveTo(1, 39)
        ..quadraticBezierTo(17, 31, 52, 54)
        ..lineTo(20, 54)
        ..quadraticBezierTo(5, 54, 1, 39)
        ..close(),
      p..color = night ? const Color(0xff8d76c1) : const Color(0xffaed475),
    );
    c.drawPath(
      Path()
        ..moveTo(19, 54)
        ..quadraticBezierTo(46, 32, 67, 39)
        ..quadraticBezierTo(64, 54, 48, 54)
        ..close(),
      p..color = night ? const Color(0xff6856a0) : const Color(0xff66ae82),
    );
  }

  @override
  bool shouldRepaint(SkyPainter old) =>
      minute != old.minute || motion != old.motion;
}
