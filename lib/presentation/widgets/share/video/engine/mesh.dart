import 'dart:typed_data';
import 'dart:ui';

class Mesh {
  Mesh(this.cols, this.rows)
    : assert(cols * rows <= 65536),
      xy = Float32List(cols * rows * 2),
      ink = Int32List(cols * rows);
  final int cols, rows;

  final Float32List xy;

  late final uv = Float32List(cols * rows * 2);
  final Int32List ink;

  void put(int col, int row, double x, double y, int argb) {
    final i = row * cols + col;
    xy[i * 2] = x;
    xy[i * 2 + 1] = y;
    ink[i] = argb;
  }

  static final _triangles = <(int, int), Uint16List>{};
  static Uint16List _of(int cols, int rows) =>
      _triangles[(cols, rows)] ??= trianglesOf(cols, rows);

  static Uint16List trianglesOf(int cols, int rows) {
    final out = Uint16List((rows - 1) * (cols - 1) * 6);
    int o = 0;
    for (int r = 0; r < rows - 1; r++) {
      for (int c = 0; c < cols - 1; c++, o += 6) {
        final a = r * cols + c, b = a + cols;
        out[o] = a;
        out[o + 1] = out[o + 3] = a + 1;
        out[o + 2] = out[o + 5] = b;
        out[o + 4] = b + 1;
      }
    }
    return out;
  }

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
