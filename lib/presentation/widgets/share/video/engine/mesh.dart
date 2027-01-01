import 'dart:typed_data';
import 'dart:ui';

/// A sheet of points with a colour each, drawn as one smooth surface. It holds
/// plain numbers, so it can be worked out on another isolate.
class Mesh {
  Mesh(this.cols, this.rows)
    : assert(cols * rows <= 65536),
      xy = Float32List(cols * rows * 2),
      uv = Float32List(cols * rows * 2),
      ink = Int32List(cols * rows);
  final int cols, rows;

  /// Two numbers for a point: its place, and its place in a texture.
  final Float32List xy, uv;
  final Int32List ink;

  void put(int col, int row, double x, double y, int argb) {
    final i = row * cols + col;
    xy[i * 2] = x;
    xy[i * 2 + 1] = y;
    ink[i] = argb;
  }

  static final _triangles = <(int, int), Uint16List>{};
  static Uint16List _of(int cols, int rows) =>
      _triangles[(cols, rows)] ??= Uint16List.fromList([
        for (int r = 0; r < rows - 1; r++)
          for (int c = 0; c < cols - 1; c++) ...[
            r * cols + c,
            r * cols + c + 1,
            r * cols + c + cols,
            r * cols + c + 1,
            r * cols + c + cols + 1,
            r * cols + c + cols,
          ],
      ]);

  /// Draws it, coloured by its points alone or as a tint over [texture].
  void draw(Canvas canvas, [Shader? texture]) {
    final v = Vertices.raw(
      VertexMode.triangles,
      xy,
      colors: ink,
      textureCoordinates: texture == null ? null : uv,
      indices: _of(cols, rows),
    );
    canvas.drawVertices(
      v,
      texture == null ? BlendMode.dst : BlendMode.modulate,
      Paint()..shader = texture,
    );
    v.dispose();
  }
}
