part of 'relay.dart';

class _Survey extends CustomPainter {
  const _Survey(this.center, this.side, this.site, this.night);
  final Offset center;
  final double side;
  final _Site site;
  final bool night;

  @override
  void paint(Canvas c, Size size) {
    final ink = night ? _paper : _ink;
    final p = Paint()
      ..color = ink.withAlpha(16)
      ..strokeWidth = .6
      ..style = PaintingStyle.stroke;
    for (double x = 0; x < size.width; x += 32) {
      c.drawLine(Offset(x, 0), Offset(x, size.height), p);
      for (double y = 0; y < size.height; y += 32) {
        if (x == 0) c.drawLine(Offset(0, y), Offset(size.width, y), p);
        if (x % 96 == 0 && y % 96 == 0) {
          c.drawLine(
            Offset(x - 3, y),
            Offset(x + 3, y),
            Paint()
              ..color = ink.withAlpha(75)
              ..strokeWidth = 1,
          );
          c.drawLine(
            Offset(x, y - 3),
            Offset(x, y + 3),
            Paint()
              ..color = ink.withAlpha(75)
              ..strokeWidth = 1,
          );
        }
      }
    }
    c.save();
    c.translate(center.dx, center.dy);
    c.scale(side / 400);
    // Survey lines follow the same irregular ridge at varying elevations.
    for (final d in [-1, 1]) {
      c.save();
      c.translate(d * 258, d * 130);
      c.rotate(site.index * .62);
      for (int i = 0; i < 25; i++) {
        final path = Path();
        for (int j = 0; j <= 180; j++) {
          final t = j * math.pi / 90;
          final r =
              55 +
              i * 6 +
              12 * math.sin(5 * t + i * .08) +
              6 * math.cos(9 * t) +
              2 * math.sin(19 * t);
          final x = r * math.cos(t) * 1.28, y = r * math.sin(t) * .89;
          if (j == 0) {
            path.moveTo(x, y);
          } else {
            path.lineTo(x, y);
          }
        }
        c.drawPath(
          path,
          p
            ..color = ink.withAlpha(i % 5 == 0 ? 34 : 18)
            ..strokeWidth = .65,
        );
      }
      c.restore();
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_Survey old) =>
      old.site != site ||
      old.side != side ||
      old.center != center ||
      old.night != night;
}

class _Orbit extends CustomPainter {
  const _Orbit(this.center, this.side, this.site, this.night);
  final Offset center;
  final double side;
  final _Site site;
  final bool night;
  @override
  void paint(Canvas c, Size size) {
    final ink = night ? _paper : _ink;
    final p = Paint()..style = PaintingStyle.stroke;
    c.save();
    c.translate(center.dx, center.dy);
    c.scale(side / 400);
    final sun = Offset(site == _Site.prism ? -83 : 84, -76);
    // A static silver highlight behind the silhouette, separate from the
    // model lights. No screen-wide blur or post-processing pass.
    final disc = night ? _silver : const Color(0xff8b95a2);
    if (night) {
      c.drawCircle(
        sun,
        122,
        Paint()
          ..shader = ui.Gradient.radial(
            sun,
            122,
            [
              _silver.withAlpha(95),
              _silver.withAlpha(64),
              _silver.withAlpha(0),
            ],
            const [0, .54, 1],
          ),
      );
    }
    c.drawCircle(
      sun,
      67,
      Paint()
        ..shader = ui.Gradient.linear(
          sun - const Offset(56, 40),
          sun + const Offset(44, 44),
          [disc, _paper, disc, const Color(0xff717c8b)],
          const [0, .28, .65, 1],
        ),
    );
    c.drawCircle(
      sun,
      67,
      p
        ..color = disc
        ..strokeWidth = .7,
    );
    c.save();
    c.clipPath(Path()..addOval(Rect.fromCircle(center: sun, radius: 67)));
    for (double i = 0; i < 67; i += 3) {
      c.drawLine(
        sun + Offset(-68, i),
        sun + Offset(68, i),
        p
          ..color = site.sky(night).withAlpha(170)
          ..strokeWidth = i / 35,
      );
    }
    c.restore();
    c.save();
    c.rotate(-.33);
    for (final radius in [212.0, 218.0]) {
      c.drawOval(
        Rect.fromCenter(center: Offset.zero, width: radius * 2, height: 110),
        p
          ..color = ink.withAlpha(115)
          ..strokeWidth = .65,
      );
    }
    for (int i = 0; i < 6; i++) {
      final t = math.pi * i / 3 + site.index * .5;
      c.drawCircle(
        Offset(212 * math.cos(t), 55 * math.sin(t)),
        i.isEven ? 3 : 2,
        Paint()
          ..color = i == 0
              ? _red
              : i.isEven
              ? disc
              : ink,
      );
    }
    c.restore();
    for (int i = -10; i <= 10; i++) {
      final y = i * 11.0;
      c.drawLine(
        Offset(-174, y),
        Offset(i % 5 == 0 ? -163 : -170, y),
        p
          ..color = ink.withAlpha(125)
          ..strokeWidth = .8,
      );
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_Orbit old) =>
      old.site != site ||
      old.side != side ||
      old.center != center ||
      old.night != night;
}

class _Wave extends CustomPainter {
  const _Wave(this.band, this.target);
  final int band, target;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..strokeWidth = 1.5;
    final lock = band == target;
    for (int i = 0; i <= 100; i++) {
      final x = i * size.width / 100;
      final d = (i - (target - 88) * 5) / 10;
      final a = 3 + math.exp(-d * d) * 26 * math.cos(i * 1.7).abs();
      p.color = i == (band - 88) * 5
          ? (lock ? _iceBlue : _red)
          : lock
          ? _silver
          : Colors.white54;
      final height = i == (band - 88) * 5 ? 31.0 : a;
      canvas.drawLine(Offset(x, 31 - height), Offset(x, 31 + height), p);
    }
  }

  @override
  bool shouldRepaint(_Wave old) => old.band != band || old.target != target;
}
