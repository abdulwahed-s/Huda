import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:huda/presentation/widgets/share/share_backstage.dart';
import 'package:huda/presentation/widgets/share/share_image_frame.dart';
import 'package:share_plus/share_plus.dart';

class ShareImageCapture {
  ShareImageCapture._();

  static const double _maxPixelRatio = 3;
  static const double _maxImageSide = 8192;

  @visibleForTesting
  static Future<Uint8List> Function(Widget card)? debugCaptureOverride;

  static Future<Uint8List> capturePng({
    required BuildContext context,
    required Widget card,
    double width = BrandedShareFrame.width,
    double pixelRatio = _maxPixelRatio,
  }) async {
    final override = debugCaptureOverride;
    if (override != null) return override(card);
    final image = await _render(
      context,
      card,
      width,
      (size) => math.min(pixelRatio, _maxImageSide / size.longestSide),
    );
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) throw StateError('Share image could not be encoded');
      return bytes.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  static Future<ui.Image> captureThumbnail({
    required BuildContext context,
    required Widget card,
    required double width,
    required double height,
  }) async {
    final override = debugCaptureOverride;
    if (override != null) {
      await override(card);
      final recorder = ui.PictureRecorder();
      Canvas(recorder);
      final picture = recorder.endRecording();
      final blank = picture.toImageSync(1, 1);
      picture.dispose();
      return blank;
    }
    return _render(
      context,
      card,
      width,
      (size) => height / size.height,
    );
  }

  static Future<ui.Image> _render(
    BuildContext context,
    Widget card,
    double width,
    double Function(Size) ratio,
  ) async {
    final overlay = Overlay.of(context);
    final themes = InheritedTheme.capture(from: context, to: overlay.context);
    await precacheImage(const AssetImage(BrandedShareFrame.logoAsset), context);
    if (!context.mounted || !overlay.mounted) {
      throw StateError('Share image context is no longer mounted');
    }

    return backstage(
      overlay,
      room: BoxConstraints.tightFor(width: width),
      child: themes.wrap(MediaQuery.withNoTextScaling(child: card)),
      use: (area) => area.toImage(pixelRatio: ratio(area.size)),
    );
  }

  static Future<Uint8List> capturePage({
    required BuildContext context,
    required Widget page,
    required Size size,
    double pixelRatio = _maxPixelRatio,
  }) async {
    final override = debugCaptureOverride;
    if (override != null) return override(page);
    final overlay = Overlay.of(context);
    final themes = InheritedTheme.capture(from: context, to: overlay.context);
    await precacheImage(const AssetImage(BrandedShareFrame.logoAsset), context);
    if (!context.mounted || !overlay.mounted) {
      throw StateError('Share image context is no longer mounted');
    }
    final image = await backstage(
      overlay,
      room: BoxConstraints.tight(size),
      child: themes.wrap(MediaQuery.withNoTextScaling(child: page)),
      use: (area) => area.toImage(pixelRatio: pixelRatio),
    );
    try {
      final expected = Size(
        (size.width * pixelRatio).roundToDouble(),
        (size.height * pixelRatio).roundToDouble(),
      );
      if (image.width != expected.width || image.height != expected.height) {
        throw StateError(
          'Share image is ${image.width}×${image.height}, '
          'expected ${expected.width.round()}×${expected.height.round()}',
        );
      }
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) {
        throw StateError('Share image could not be encoded');
      }
      return bytes.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  static Future<void> layoutOffstage({
    required BuildContext context,
    required Widget child,
    required Size size,
  }) async {
    final overlay = Overlay.of(context);
    final themes = InheritedTheme.capture(from: context, to: overlay.context);
    await backstage(
      overlay,
      room: BoxConstraints.tight(size),
      child: themes.wrap(MediaQuery.withNoTextScaling(child: child)),
      paint: false,
      use: (_) async {},
    );
  }

  static Future<bool> sharePngs({
    required BuildContext context,
    required List<Uint8List> pngs,
    required List<String> fileNames,
    required String text,
    String? subject,
  }) async {
    final screenSize = MediaQuery.of(context).size;
    final result = await SharePlus.instance.share(
      ShareParams(
        files: [
          for (final png in pngs) XFile.fromData(png, mimeType: 'image/png'),
        ],
        fileNameOverrides: fileNames,
        text: text,
        subject: subject,
        sharePositionOrigin: Rect.fromCenter(
          center: Offset(screenSize.width / 2, screenSize.height / 2),
          width: 1,
          height: 1,
        ),
      ),
    );
    return result.status != ShareResultStatus.dismissed;
  }

  static Future<bool> shareFiles({
    required BuildContext context,
    required List<String> paths,
    required String text,
    String? subject,
  }) async {
    final screenSize = MediaQuery.of(context).size;
    final result = await SharePlus.instance.share(
      ShareParams(
        files: [for (final path in paths) XFile(path, mimeType: 'image/png')],
        text: text,
        subject: subject,
        sharePositionOrigin: Rect.fromCenter(
          center: Offset(screenSize.width / 2, screenSize.height / 2),
          width: 1,
          height: 1,
        ),
      ),
    );
    return result.status != ShareResultStatus.dismissed;
  }

  static Future<void> share({
    required BuildContext context,
    required Widget card,
    required String fileName,
    required String text,
    String? subject,
  }) async {
    final pngBytes = await capturePng(context: context, card: card);
    if (!context.mounted) return;
    await sharePng(
      context: context,
      pngBytes: pngBytes,
      fileName: fileName,
      text: text,
      subject: subject,
    );
  }

  static Future<void> sharePng({
    required BuildContext context,
    required Uint8List pngBytes,
    required String fileName,
    required String text,
    String? subject,
  }) async {
    final screenSize = MediaQuery.of(context).size;
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(pngBytes, mimeType: 'image/png')],
        fileNameOverrides: [fileName],
        text: text,
        subject: subject,
        sharePositionOrigin: Rect.fromCenter(
          center: Offset(screenSize.width / 2, screenSize.height / 2),
          width: 1,
          height: 1,
        ),
      ),
    );
  }
}
