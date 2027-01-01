part of 'm9.dart';

extension M9World on M9Stage {
  void moon(double x, double y, double r, double k, bool left) {
    place(x, y, left ? -r : r, 0, () {
      final disk = Path()..addOval(box(-1, -1, 2, 2));
      path(disk, 0x071731, 0, k < .25 ? .13 : .49);
      final limb = Path()
        ..moveTo(0, -1)
        ..arcToPoint(p(0, 1), radius: const Radius.circular(1))
        ..cubicTo((1 - 2 * k) * 1.333, .99, (1 - 2 * k) * 1.333, -.99, 0, -1)
        ..close();
      path(limb, grad(0, -1, 0, 1, [0xfffffd, light, 0xfff4cd]));
      if (r > 25) {
        mask(limb, () {
          final g = Random(62);
          for (int i = 0; i < 160; i++) {
            double a = rand(g, -1, 1), b = rand(g, -1, 1);
            dot(
              a,
              b,
              rand(g, .01, .17),
              i % 2 == 0 ? 0xb77255 : 0xfffce4,
              rand(g, .04, .16),
            );
          }
        });
      }
    }, r);
  }
}
