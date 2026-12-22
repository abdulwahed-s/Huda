part of 'm8.dart';

extension M8Ornament on QuranStage {
  void jewel(double r) {
    outline(star(r, 8, .75), gilt(-r, -r, r, r), gold, .6);
    outline(star(.79 * r, 8, .72), enamel, gleam, .5);
    path(star(.59 * r, 8, .5), gold, .7);
    dot(0, 0, .23 * r, gleam);
    dot(0, 0, .125 * r, accent);
  }

  void paper() {
    rect(0, 0, 540, 960, radial(270, 600, 549, sheet));
    rule(11, 8, 518, 940, gilt(0, 50, 480, 800), 2);
    rule(15, 13, 510, 931, gold, .75);
    mirror(() {
      place(14, 945, 1, 0, () {
        const shape =
            'M 0 0 L 0 -83 Q 3 -46 17 -40 Q 32 -36 34 -24 Q 39 -9 80 0 Z';
        outline(shape, enamel, gold, 1.3);
        path(
          'M 5 -56 Q 9 -38 20 -36 Q 30 -33 31 -21 Q 36 -8 58 -4',
          gleam,
          .84,
        );
        place(16, -16, 1, 0, () {
          jewel(14);
        });
      });
    });
    place(270, 929, 1, 0, () {
      jewel(11);
    });
    mirror(() {
      path(
        'M 252 929 C 228 924 224 936 201 929 Q 220 933 227 926 Q 232 920 252 929',
        gold,
      );
      line(102, 929, 193, 929, gold, .6);
      dot(196, 929, 1.5, gold);
    });
  }
}
