part of 'illustration.dart';

// Use the exact flowers from the welcome illustration at their resting pose.
// The ornaments have their own repaint boundaries, independent of the sky.
_Studio _borderStudio(Canvas canvas) => _Studio(
  canvas,
  _indigo,
  _jade,
  1,
  1,
  0,
  const OnboardingArt(),
  const OnboardingArt(),
  false,
);

/// The flower straddles the join. The side rules follow the sheet corners.
class PetalBorderPainter extends CustomPainter {
  const PetalBorderPainter({this.corners = true});

  final bool corners;

  @override
  void paint(Canvas canvas, Size size) {
    final s = _borderStudio(canvas);
    final half = size.width / 2;
    final scale = math.min(1.0, half / 105);
    s.at(half, 14, () {
      for (final sign in [-1.0, 1.0]) {
        s.at(0, 0, () {
          final end = half / scale;
          if (corners) {
            final corner = 24 / scale;
            final edge = _start(72, .6)
              ..lineTo(end - corner, .6)
              ..arcToPoint(
                Offset(end - .6, corner),
                radius: Radius.circular(corner - .6),
              );
            s.draw(edge, _tint(_brass, .85), 1);
            final inner = _start(83, 4)
              ..lineTo(end - corner, 4)
              ..arcToPoint(
                Offset(end - 4, corner),
                radius: Radius.circular(corner - 4),
              );
            s.draw(inner, _tint(_brass, .52), .85);
          } else {
            s.line(72, 0, end, 0, _tint(_brass, .6));
          }
          s.draw(
            _start(7, 2)
              ..cubicTo(22, -8, 33, 2, 51, 1)
              ..lineTo(73, 0),
            _brass,
          );
          s.draw(_start(17, 1)..quadraticBezierTo(50, 10, 60, 4), _brass, .85);
          s.draw(
            _start(64, 0)
              ..lineTo(69, -1.8)
              ..lineTo(76, 0)
              ..lineTo(69, 1.8)
              ..close(),
            _brass,
          );
          s.dot(81, 0, 1.4, _brass);
          s.leaf(8, 0, 45, .19, _vermilion);
          s.leaf(10, 1, 72, .22, _jade);
          s.leaf(23, 1, 98, .15, _sage);
          s.bloom(33, 0, .195, _lapis, heart: _indigo);
        }, sx: sign);
      }
      s.bloom(0, -1, .415, _vermilion, heart: _coral);
    }, scale: scale);
  }

  @override
  bool shouldRepaint(PetalBorderPainter oldDelegate) =>
      oldDelegate.corners != corners;
}

/// A fine gold keyline with a bouquet tucked into the leading corner.
/// [reach] is reserved in the button padding, including for wrapped labels.
class PetalButtonPainter extends CustomPainter {
  const PetalButtonPainter({required this.reach, required this.rtl});

  final double reach;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final s = _borderStudio(canvas);
    canvas.save();
    if (rtl) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    final bounds = Offset.zero & size;
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x42001e21), Color(0x00000000), Color(0x24041618)],
          stops: [0, .6, 1],
        ).createShader(bounds),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bounds.deflate(4), const Radius.circular(12)),
      s.stroke(_tint(_gold, .65), .9),
    );
    if (reach > 0) {
      s.at(0, size.height, () {
        s.draw(_start(1, -3)..quadraticBezierTo(29, -10, 48, -38), _gold, 1);
        s.draw(_start(6, -1)..quadraticBezierTo(44, -3, 55, -23), _brass, 1.1);
        s.leaf(14, -6, -9, .28, _sage);
        s.leaf(22, -8, 6, .29, _jade);
        s.leaf(29, -14, 25, .32, _vermilion);
        s.leaf(31, -12, 60, .25, _jade);
        s.leaf(30, -8, 83, .24, _sage);
        s.leaf(4, -6, -19, .19, _coral);
        s.bloom(25, -11, .30, _lapis, heart: _indigo);
        s.bloom(6, -3, .47, _vermilion, heart: _coral);
        s.bloom(45, -20, .14, _coral);
        s.glint(54, -25, .48);
      }, scale: reach / 62);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PetalButtonPainter oldDelegate) =>
      oldDelegate.rtl != rtl || oldDelegate.reach != reach;
}
