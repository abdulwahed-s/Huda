import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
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
    final overlay = Overlay.of(context);
    final themes = InheritedTheme.capture(from: context, to: overlay.context);
    await precacheImage(const AssetImage(BrandedShareFrame.logoAsset), context);
    if (!context.mounted) {
      throw StateError('Share image context is no longer mounted');
    }

    final shareKey = GlobalKey();
    final entry = OverlayEntry(
      builder: (_) => Positioned(
        top: -100000,
        left: 0,
        child: OverflowBox(
          alignment: Alignment.topLeft,
          fit: OverflowBoxFit.deferToChild,
          minWidth: width,
          maxWidth: width,
          maxHeight: double.infinity,
          child: RepaintBoundary(
            key: shareKey,
            child: themes.wrap(MediaQuery.withNoTextScaling(child: card)),
          ),
        ),
      ),
    );

    try {
      overlay.insert(entry);
      await WidgetsBinding.instance.endOfFrame;

      final boundary = shareKey.currentContext?.findRenderObject();
      if (boundary is! RenderRepaintBoundary) {
        throw StateError('Share image could not be rendered');
      }

      final longestSide = math.max(boundary.size.width, boundary.size.height);
      final effectiveRatio = math.min(pixelRatio, _maxImageSide / longestSide);
      final image = await boundary.toImage(pixelRatio: effectiveRatio);
      try {
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        if (bytes == null) {
          throw StateError('Share image could not be encoded');
        }
        return bytes.buffer.asUint8List();
      } finally {
        image.dispose();
      }
    } finally {
      entry.remove();
      entry.dispose();
    }
  }

  /// Renders [page] at exactly [size] logical × [pixelRatio] and checks
  /// the output: a share format is a pixel contract (1080×1350 and so on),
  /// never "whatever the card came to".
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
    if (!context.mounted) {
      throw StateError('Share image context is no longer mounted');
    }
    final shareKey = GlobalKey();
    final entry = OverlayEntry(
      builder: (_) => Positioned(
        top: -100000,
        left: 0,
        width: size.width,
        height: size.height,
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: size.width,
          maxWidth: size.width,
          minHeight: size.height,
          maxHeight: size.height,
          child: RepaintBoundary(
            key: shareKey,
            child: themes.wrap(MediaQuery.withNoTextScaling(child: page)),
          ),
        ),
      ),
    );
    try {
      overlay.insert(entry);
      await WidgetsBinding.instance.endOfFrame;
      final boundary = shareKey.currentContext?.findRenderObject();
      if (boundary is! RenderRepaintBoundary) {
        throw StateError('Share image could not be rendered');
      }
      final image = await boundary.toImage(pixelRatio: pixelRatio);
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
    } finally {
      entry.remove();
      entry.dispose();
    }
  }

  /// Lays [child] out once off-screen, in the themes of [context], and
  /// returns after that frame. Used to measure a page's text room.
  static Future<void> layoutOffstage({
    required BuildContext context,
    required Widget child,
    required Size size,
  }) async {
    final overlay = Overlay.of(context);
    final themes = InheritedTheme.capture(from: context, to: overlay.context);
    final entry = OverlayEntry(
      builder: (_) => Positioned(
        top: -100000,
        left: 0,
        width: size.width,
        height: size.height,
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: size.width,
          maxWidth: size.width,
          minHeight: size.height,
          maxHeight: size.height,
          // Keep the exact constraints for layout probes without painting
          // a full background for a page that may never be requested.
          child: Offstage(
            child: themes.wrap(MediaQuery.withNoTextScaling(child: child)),
          ),
        ),
      ),
    );
    try {
      overlay.insert(entry);
      await WidgetsBinding.instance.endOfFrame;
    } finally {
      entry.remove();
      entry.dispose();
    }
  }

  /// Shares a series as several files in one share action.
  /// Shares [pngs]; false when the person dismissed the share sheet.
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

  /// Shares PNG files already on disk (a long series is written page by
  /// page, never held in memory at once).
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
