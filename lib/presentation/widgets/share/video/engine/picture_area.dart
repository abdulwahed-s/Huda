import 'dart:ui' as ui;

Future<ui.Image> pictureArea(ui.Picture drawing, ui.Rect area) async {
  final builder = ui.SceneBuilder()
    ..pushOffset(-area.left, -area.top)
    ..addPicture(ui.Offset.zero, drawing)
    ..pop();
  final scene = builder.build();
  try {
    return await scene.toImage(area.width.round(), area.height.round());
  } finally {
    scene.dispose();
  }
}
