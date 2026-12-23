part of 'fuji.dart';

// Only the sky, distant town and wet pavement are painted here. The mountain,
// store, parked cars and reflected facade are actual SpatialView meshes.
class _Sky extends CustomPainter {
  const _Sky();
  @override
  void paint(Canvas c, Size s) {
    final rect = Offset.zero & s, w = s.width, h = s.height;
    c.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xff202e60),
            Color(0xff6377ae),
            Color(0xffe597a1),
            Color(0xffffc590),
            Color(0xff313556),
          ],
          stops: [0, .132, .235, .32, .54],
        ).createShader(rect),
    );
    _halo(
      c,
      Offset(w * .92, h * .27),
      w * .56,
      h * .29,
      const Color(0x95ffbc71),
    );
    final rng = math.Random(921);
    final paint = Paint();
    for (int i = 0; i < 90; i++) {
      c.drawCircle(
        Offset(w * rng.nextDouble(), h * rng.nextDouble() * .16),
        .2 + rng.nextDouble() * .6,
        paint..color = Colors.white.withValues(alpha: rng.nextDouble() * .65),
      );
    }
    // Broken, tapered cloud banks with warm lower edges.
    for (final (cx, cy, r) in [
      (.04, .163, .27),
      (.92, .126, .21),
      (1.02, .181, .36),
      (.02, .21, .31),
      (.22, .184, .14),
      (.82, .214, .16),
      (.1, .239, .18),
      (.66, .088, .092),
    ]) {
      c.save();
      c.translate(cx * w, cy * h);
      c.rotate(cx < .5 ? .12 : -.13);
      final bank = Path();
      for (int j = 0; j < 47; j++) {
        final t = -1 + 2 * rng.nextDouble();
        final depth = (1 - t * t) * r * w;
        final x = r * w * t, y = -rng.nextDouble() * depth * .085;
        bank.addOval(
          Rect.fromCenter(
            center: Offset(x, y),
            width: depth * (.09 + rng.nextDouble() * .56) + 2,
            height: depth * (.014 + rng.nextDouble() * .057) + 1,
          ),
        );
      }
      c.drawPath(
        bank.shift(const Offset(0, 1.5)),
        paint..color = const Color(0x94ffbd99),
      );
      c.drawPath(
        bank,
        paint
          ..color = cy < .18
              ? const Color(0xbb454573)
              : const Color(0xbc8a6886),
      );
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_Sky oldDelegate) => false;
}

void _halo(Canvas c, Offset p, double rx, double ry, Color tint) {
  c.save();
  c.translate(p.dx, p.dy);
  c.scale(rx, ry);
  const area = Rect.fromLTRB(-1, -1, 1, 1);
  c.drawCircle(
    Offset.zero,
    1,
    Paint()
      ..shader = RadialGradient(
        colors: [tint, tint.withValues(alpha: 0)],
      ).createShader(area),
  );
  c.restore();
}

class _Valley extends CustomPainter {
  const _Valley(this.top, this.camera);
  final double top;
  final _DuskCamera camera;
  double get ground => camera.ground;
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final rng = math.Random(23);
    final p = Paint();
    // Zoom around the horizon so the wires stay above the town
    // without sweeping across the summit as the camera moves in.
    final horizon = h * .34;
    void beginLayer(double depth) {
      c.save();
      c.translate(camera.center + camera.shiftAt(depth), horizon);
      c.scale(camera.zoomAt(depth));
      c.translate(-camera.center, -horizon);
    }

    final fog = Rect.fromLTRB(0, h * .259, w, h * .48);
    c.drawRect(
      fog,
      p
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00f0a8a9), Color(0x444c517a), Color(0xff303455)],
        ).createShader(fog),
    );
    p.shader = null;
    for (int j = 0; j < 4; j++) {
      beginLayer(.15 + j * .04);
      final shape = Path()..moveTo(-w * .2, h);
      for (int i = -42; i <= 252; i++) {
        final t = i / 210;
        shape.lineTo(
          t * w,
          horizon +
              j * h * .046 +
              math.sin(11 * t + j * 4) * 9 +
              math.sin(21 * t + j) * 3 +
              rng.nextDouble() * 4,
        );
      }
      shape.lineTo(w * 1.2, h);
      c.drawPath(
        shape,
        p
          ..color = [
            const Color(0xff393856),
            const Color(0xff32304c),
            const Color(0xff26283f),
            const Color(0xff1e1e35),
          ][j],
      );
      c.restore();
    }
    beginLayer(.32);
    for (int j = 0; j < 65; j++) {
      final x = (rng.nextDouble() * 1.24 - .12) * w;
      final y = h * .464 + rng.nextDouble() * (ground - h * .5);
      c.drawRect(
        Rect.fromLTWH(x, y, 1 + rng.nextDouble() * 3, 1.2),
        p..color = const Color(0xa6ffb780),
      );
    }
    // A treeline and two receding rows of houses below the mountain.
    for (int i = 0; i < 75; i++) {
      final x = (rng.nextDouble() * 1.24 - .12) * w;
      final y = ground - h * (.17 + rng.nextDouble() * .127);
      final span = 7 + rng.nextDouble() * 16;
      p.color = const Color(0xff202039);
      c.drawRect(Rect.fromLTWH(x - 1, y, 2, ground - y), p);
      for (int k = 0; k < 5; k++) {
        c.drawCircle(
          Offset(
            x + span * (rng.nextDouble() - .5),
            y + span * rng.nextDouble(),
          ),
          span * .56,
          p,
        );
      }
    }
    for (int i = 0; i < 28; i++) {
      final x = (i % 14 - 2) * w / 10;
      final y = ground - h * (.2 + rng.nextDouble() * .073 - (i ~/ 14) * .07);
      final rw = w * (.105 + rng.nextDouble() * .083);
      final roof = 9 + rng.nextDouble() * 11;
      p.color = i < 14 ? const Color(0xff26243d) : const Color(0xff16172d);
      c.drawRect(Rect.fromLTWH(x, y, rw, ground - y), p);
      c.drawPath(
        Path()
          ..moveTo(x - 5, y)
          ..lineTo(x + rw * .21, y - roof)
          ..lineTo(x + rw * .74, y - roof)
          ..lineTo(x + rw + 6, y)
          ..close(),
        p..color = const Color(0xff1b1a31),
      );
      c.drawLine(
        Offset(x - 5, y),
        Offset(x + rw + 6, y),
        p
          ..color = const Color(0xff12132b)
          ..strokeWidth = 2,
      );
      if (i.isEven) {
        c.drawRect(Rect.fromLTWH(x + rw * .6, y - roof - 6, 4, 7), p);
      }
      for (int j = 0; j < 3; j++) {
        final a = x + rw * (.1 + j * .29);
        final y0 = y + 9 + rng.nextInt(2) * 18;
        final lit = rng.nextDouble() < .55;
        if (lit) {
          _halo(c, Offset(a + 4, y0 + 4), 15, 14, const Color(0x55fe9764));
        }
        c.drawRect(
          Rect.fromLTWH(a, y0, 10, 8),
          p..color = lit ? const Color(0xffefb179) : const Color(0xff363450),
        );
        c.drawRect(
          Rect.fromLTWH(a + 4, y0, 1.2, 8),
          p..color = const Color(0xff3c3042),
        );
      }
    }
    c.restore();

    beginLayer(.58);
    // Power lines align to the pole, leaving the snow cap unobstructed.
    final pole = w * .055;
    p
      ..color = const Color(0xff202039)
      ..style = PaintingStyle.fill;
    final y = math.max(top - 14, h * .31) - (h * .838 - ground) * .32;
    c.drawRect(Rect.fromLTWH(pole - 2, y - 32, 4, ground - y + 32), p);
    for (int k = 0; k < 2; k++) {
      final at = y + k * 16;
      c.drawRect(Rect.fromLTWH(pole - 21, at, 42, 2.6), p);
      for (int j = -1; j <= 1; j++) {
        final sx = pole + j * 15;
        c.drawRect(Rect.fromLTWH(sx - 1.6, at - 4, 3.2, 6), p);
        c.drawPath(
          Path()
            ..moveTo(sx, at - 4)
            ..quadraticBezierTo(
              w * .52,
              at + 39 + j * 5,
              w,
              at - 65 - k * 13 + j * 10,
            )
            ..lineTo(w * 1.32, at - 134 - k * 22 + j * 13),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = j == 1 ? 1.15 : .55
            ..color = const Color(0xbd191932),
        );
      }
    }
    c.drawRect(Rect.fromLTWH(pole + 3, y + 24, 11, 20), p);
    for (final d in [0.0, 9.0, 23.0]) {
      c.drawLine(
        Offset(pole, y + d),
        Offset(-w * .25, y + d - 360 - d * 3.3),
        p..strokeWidth = .95,
      );
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_Valley old) =>
      top != old.top ||
      ground != old.ground ||
      camera.center != old.camera.center ||
      camera.scale != old.camera.scale ||
      camera.pan != old.camera.pan ||
      camera.zoom != old.camera.zoom;
}

class _Road extends CustomPainter {
  const _Road(this.camera);
  final _DuskCamera camera;
  double get y => camera.ground;
  double get x => camera.x;
  double get width => camera.side;
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height - y;
    final r = Rect.fromLTWH(0, y, w, h);
    c.drawRect(
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff4c4862), Color(0xff333450), Color(0xff11152e)],
        ).createShader(r),
    );
    _halo(
      c,
      Offset(x, y + h * .46),
      width * .46,
      h * .7,
      const Color(0x8c867fa2),
    );
    _halo(
      c,
      Offset(x + width * .47, y + h * .38),
      w * .23,
      h * .5,
      const Color(0xb3fa9667),
    );
    final rng = math.Random(312);
    final p = Paint();
    for (int i = 0; i < 520; i++) {
      final a = (rng.nextDouble() * w + camera.shiftAt(1)) % (w + 26) - 26;
      final b = y + rng.nextDouble() * h;
      c.drawLine(
        Offset(a, b),
        Offset(a + 1 + rng.nextDouble() * 26, b - .3),
        p
          ..strokeWidth = .3 + rng.nextDouble() * 1.4
          ..color = rng.nextBool()
              ? const Color(0x36a3aacf)
              : const Color(0x55222238),
      );
    }
    for (final a in [-.41, -.29, -.18, .16, .3, .4]) {
      c.drawLine(
        Offset(x + a * width, y + 5),
        Offset(x + a * width * 1.65, y + width * .124),
        p
          ..color = const Color(0x998a8ba3)
          ..strokeWidth = 2.3,
      );
    }
    for (final a in [.14, .15]) {
      c.drawLine(
        Offset(0, y + width * a),
        Offset(w, y + width * (a + .009)),
        p
          ..color = const Color(0xc0161727)
          ..strokeWidth = 1.7,
      );
    }
  }

  @override
  bool shouldRepaint(_Road old) =>
      old.y != y || old.x != x || old.width != width;
}

class _Glow extends _Road {
  const _Glow(super.camera);
  @override
  void paint(Canvas c, Size s) {
    // Project the light anchors from tool/fuji.py with the shop's lens.
    final yaw = camera.shop.yaw * math.pi / 180;
    final cos = math.cos(yaw), sin = math.sin(yaw);
    final focal = width * .5 / math.tan(camera.shop.fov * math.pi / 360);
    Offset light(double u, double v, double z) {
      final ratio = .0053 * focal / (7.7 - .0053 * (z * cos - u * sin));
      return Offset(
        x + (u * cos + z * sin) * ratio,
        y - .09 * width - (v - 90) * ratio,
      );
    }

    for (final u in [-356.0, -264.0]) {
      final lamp = light(u, 34, 216);
      _halo(c, lamp, width * .052, width * .045, const Color(0xe398caff));
      _halo(
        c,
        Offset(lamp.dx, y + .039 * width),
        width * .025,
        width * .112,
        const Color(0x969fc4ff),
      );
    }
    for (final u in [215.0, 289.0]) {
      final lamp = light(u, 36, 249);
      _halo(c, lamp, width * .023, width * .03, const Color(0xddff483f));
      _halo(
        c,
        Offset(lamp.dx, y + .03 * width),
        width * .015,
        width * .09,
        const Color(0x72ff3029),
      );
    }
    for (int i = 0; i < 10; i++) {
      final lamp = light(-394.5 + i * 82, 172.5, 53);
      _halo(c, lamp, width * .085, width * .055, const Color(0x82ffedc1));
      _halo(
        c,
        Offset(lamp.dx, y + .075 * width),
        width * .05,
        width * .155,
        const Color(0x4cffe7a0),
      );
    }
    _halo(
      c,
      light(-30, 214, 62),
      width * .4,
      width * .11,
      const Color(0x55e6eeff),
    );
    _halo(
      c,
      light(383, 320, 93),
      width * .064,
      width * .082,
      const Color(0x4eb1c5ff),
    );
  }
}

class _Puddles extends CustomClipper<Path> {
  const _Puddles();
  @override
  Path getClip(Size s) {
    final rng = math.Random(248);
    final p = Path();
    for (int i = 0; i < 115; i++) {
      final x = rng.nextDouble() * s.width;
      final y = rng.nextDouble() * s.height * .8;
      p.addOval(
        Rect.fromCenter(
          center: Offset(x, y),
          width: s.width * (.03 + rng.nextDouble() * .43),
          height: (.45 + rng.nextDouble() * 13) * (1 - y / s.height),
        ),
      );
    }
    return p;
  }

  @override
  bool shouldReclip(_Puddles oldClipper) => false;
}
