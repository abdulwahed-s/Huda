import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/animation.dart';
import 'package:huda/presentation/widgets/design/ornament/ornament_geometry.dart';

import 'day_moment.dart';

typedef DayStar = ({ui.Offset at, double q, double d});

class DayPlates {
  static const module = 44.0;

  static double _part(double x, double a, double b) => DayMoment.part(x, a, b, Curves.easeInOut);
  static double grow(double q) => .36 + .14 * _part(q, .2, .6);

  ui.Image? _girih, _stars;
  Object? _girihOf, _starsOf;

  void dispose() {
    _girih?.dispose();
    _stars?.dispose();
    _girih = _stars = null;
  }

  static ui.Image _picture(ui.Size size, double ratio, void Function(ui.Canvas c) draw) {
    final r = ui.PictureRecorder();
    draw(ui.Canvas(r)..scale(ratio));
    final picture = r.endRecording();
    try {
      return picture.toImageSync((size.width * ratio).ceil(), (size.height * ratio).ceil());
    } finally {
      picture.dispose();
    }
  }

  static ui.Path _cross(ui.Offset at) => OrnamentGeometry.polygon(at, module * .16, sides: 4, rotation: 0);

  static ui.Paint _line(double width, ui.Color color) => ui.Paint()
    ..style = ui.PaintingStyle.stroke
    ..strokeWidth = width
    ..color = color;

  static final _flat = Float64List.fromList([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);

  void girih(ui.Canvas canvas, ui.Size size, {
    required double open,
    required double alpha,
    required ui.Color gilt,
    required double width,
    required bool rtl,
    required double ratio,
  }) {
    final of = (size, gilt, width, rtl, ratio);
    if (of != _girihOf) {
      _girih?.dispose();
      _girihOf = of;
      _girih = _picture(size, ratio, (c) {
        final p = _line(width, gilt.withValues(alpha: .5));
        for (double y = 0; y <= size.height + module; y += module) {
          for (double x = 0; x <= size.width + module; x += module) {
            c.drawPath(OrnamentGeometry.khatam(ui.Offset(x, y), module * .36), p);
            c.drawPath(_cross(ui.Offset(x + module / 2, y + module / 2)), p);
          }
        }
        const clear = ui.Color(0x00FFFFFF), full = ui.Color(0xFFFFFFFF);
        c.drawRect(
          ui.Offset.zero & size,
          ui.Paint()
            ..blendMode = ui.BlendMode.dstIn
            ..shader = ui.Gradient.linear(ui.Offset(rtl ? size.width : 0, 0), ui.Offset(rtl ? 0 : size.width, 0), const [clear, full]),
        );
      });
    }
    int white(double a) => ((a * alpha * 255).round() << 24 | 0xffffff).toSigned(32);
    final w = size.width, rows = [(0.0, 1.0), (.1, 1.0), (1 - .15 * open, 1 - open), (1.0, 1 - open)];
    final at = Float32List(rows.length * 4), ink = Int32List(rows.length * 2), corners = Uint16List((rows.length - 1) * 6);
    for (final (i, (y, a)) in rows.indexed) {
      at.setAll(i * 4, [0, y * size.height, w, y * size.height]);
      ink.fillRange(i * 2, i * 2 + 2, white(a));
      if (i > 0 && a <= 0 && rows[i - 1].$2 <= 0) continue;
      if (i > 0) corners.setAll((i - 1) * 6, [i * 2 - 2, i * 2 - 1, i * 2, i * 2 - 1, i * 2 + 1, i * 2]);
    }
    final sheet = ui.Vertices.raw(
      ui.VertexMode.triangles,
      at,
      textureCoordinates: Float32List.fromList([for (final v in at) v * ratio]),
      colors: ink,
      indices: corners,
    );
    canvas.drawVertices(
      sheet,
      ui.BlendMode.modulate,
      ui.Paint()
        ..shader = ui.ImageShader(_girih!, ui.TileMode.clamp, ui.TileMode.clamp, _flat, filterQuality: ui.FilterQuality.low),
    );
    sheet.dispose();
  }

  static const _cell = module + 4, _across = 6, _steps = 8;
  static const _whole = 0, _lit = 1, _wide = _lit + _steps + 1, _edge = _wide + _steps + 1, _small = _edge + _steps + 1;
  static double _reach(int step) => module * (.36 + .14 * step / _steps);

  ui.Image _sheet(ui.Color light, ui.Color gilt, double ratio) {
    final of = (light, gilt, ratio);
    if (of == _starsOf) return _stars!;
    _stars?.dispose();
    _starsOf = of;
    return _stars = _picture(const ui.Size(_cell * _across, _cell * ((_small ~/ _across) + 1)), ratio, (c) {
      const white = ui.Color(0xFFFFFFFF);
      void cell(int i, void Function(ui.Offset o) draw) => draw(ui.Offset((i % _across + .5) * _cell, (i ~/ _across + .5) * _cell));
      void fill(int i, double radius, double first) => cell(i, (o) => c.drawPath(
        OrnamentGeometry.khatam(o, radius),
        ui.Paint()
          ..shader = ui.Gradient.radial(o, module * .4, [
            light.withValues(alpha: .18 + .74 * first),
            gilt.withValues(alpha: .05 + .62 * first),
          ]),
      ));
      cell(_whole, (o) => c.drawPath(OrnamentGeometry.khatam(o, module * .5), ui.Paint()..color = white));
      for (var i = 0; i <= _steps; i++) {
        fill(_lit + i, _reach(0), i / _steps);
        fill(_wide + i, _reach(i), 1);
        cell(_edge + i, (o) => c.drawPath(OrnamentGeometry.khatam(o, _reach(i)), _line(1.1, white)));
      }
      cell(_small, (o) => c.drawPath(_cross(o), _line(1.1, white)));
    });
  }

  void screen(ui.Canvas canvas, ui.Rect full, List<DayStar> stars, {
    required double glow,
    required bool opening,
    required ui.Paint ground,
    required ui.Color light,
    required ui.Color gilt,
    required double ratio,
  }) {
    final sheet = _sheet(light, gilt, ratio);
    if (opening) {
      canvas.saveLayer(full, ui.Paint());
      canvas.drawRect(full, ground);
      final cut = _Few(ratio), at = <double>[], ink = <int>[];
      for (final (at: p, :q, d: _) in stars) {
        if (q <= .16) continue;
        final cross = _part(q, .56, .96);
        if (cross > 0) {
          const h = module / 2;
          at.addAll([p.dx - h, p.dy - h, p.dx + h, p.dy - h, p.dx + h, p.dy + h, p.dx - h, p.dy - h, p.dx + h, p.dy + h, p.dx - h, p.dy + h]);
          ink.addAll(List.filled(6, ((cross * 255).round() << 24).toSigned(32)));
        }
        if (cross < 1) cut.add(_whole, p, grow(q) / .5, const ui.Color(0xFFFFFFFF));
      }
      if (at.isNotEmpty) {
        final squares = ui.Vertices.raw(ui.VertexMode.triangles, Float32List.fromList(at), colors: Int32List.fromList(ink));
        canvas.drawVertices(squares, ui.BlendMode.dst, ui.Paint()..blendMode = ui.BlendMode.dstOut);
        squares.dispose();
      }
      cut.draw(canvas, sheet, ui.BlendMode.dstOut);
      canvas.restore();
    }
    final few = _Few(ratio);
    for (final (at: p, :q, :d) in stars) {
      final lit = _part(glow * 2 - d, 0, 1);
      if (lit <= 0 || q > 1.25) continue;
      final held = lit * (1 - _part(q, .22, .62)), first = _part(q, 0, .2);
      final reach = module * grow(q), step = ((grow(q) - .36) / .14 * _steps).round();
      if (held > 0) {
        if (first < 1) {
          few.add(_lit + (first * _steps).round(), p, reach / _reach(0), ui.Color.fromRGBO(255, 255, 255, held));
        } else {
          few.add(_wide + step, p, reach / _reach(step), ui.Color.fromRGBO(255, 255, 255, held));
        }
      }
      final edge = lit * (1 - _part(q, .78, 1.24));
      if (edge <= 0) continue;
      few.add(_edge + step, p, reach / _reach(step), light.withValues(alpha: (.35 + .5 * _part(q, 0, .3)) * edge));
      few.add(_small, p + const ui.Offset(module / 2, module / 2), 1, gilt.withValues(alpha: .3 * lit * (1 - _part(q, .5, .8))));
    }
    few.draw(canvas, sheet, ui.BlendMode.srcOver);
  }
}

class _Few {
  _Few(this.ratio);
  final double ratio;
  final _places = <double>[], _cells = <double>[], _inks = <int>[];

  void add(int cell, ui.Offset at, double scale, ui.Color ink) {
    const size = DayPlates._cell;
    final k = scale / ratio, half = size * scale / 2;
    final x = cell % DayPlates._across * size * ratio, y = cell ~/ DayPlates._across * size * ratio;
    _places.addAll([k, 0, at.dx - half, at.dy - half]);
    _cells.addAll([x, y, x + size * ratio, y + size * ratio]);
    _inks.add(ink.toARGB32().toSigned(32));
  }

  void draw(ui.Canvas canvas, ui.Image sheet, ui.BlendMode mode) {
    if (_inks.isEmpty) return;
    canvas.drawRawAtlas(
      sheet,
      Float32List.fromList(_places),
      Float32List.fromList(_cells),
      Int32List.fromList(_inks),
      ui.BlendMode.modulate,
      null,
      ui.Paint()
        ..filterQuality = ui.FilterQuality.low
        ..blendMode = mode,
    );
  }
}
