import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:path_provider/path_provider.dart';

import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/quran/surah_data.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/core/services/widget_lantern_tokens.dart';
import 'package:huda/core/theme/app_colors.dart';
import 'package:huda/core/theme/huda_numerals.dart';
import 'package:path/path.dart' as p;

/// The artwork of Huda's media notifications and lock-screen players, drawn
/// on the phone: the palette's night, a gilt frame with four small rosettes,
/// and the surah's name (or the station's or book's title). Saved once per
/// surah, palette and numerals; no network.
class MediaArtwork {
  MediaArtwork._(this._dir, this._look);

  static const _size = 512.0;
  static const _version = 2;

  final Directory _dir;
  final _ArtLook _look;
  final Map<String, Future<void>> _pending = {};

  static Future<MediaArtwork>? _current;
  static String? _currentKey;

  /// The artwork painter for the saved palette and numerals.
  static Future<MediaArtwork> instance() {
    final look = _ArtLook.fromSettings();
    if (_current != null && _currentKey == look.key) return _current!;
    _currentKey = look.key;
    return _current = _open(look);
  }

  static Future<MediaArtwork> _open(_ArtLook look) async {
    final root = Directory(
      '${(await getApplicationSupportDirectory()).path}/media_art',
    );
    final dir = Directory('${root.path}/v${_version}_${look.key}');
    await dir.create(recursive: true);
    // Keep only the current look's cards.
    try {
      await for (final entry in root.list()) {
        // Windows lists with its own separators: compare names, not paths.
        if (p.basename(entry.path) != p.basename(dir.path)) {
          await entry.delete(recursive: true);
        }
      }
    } catch (_) {}
    return MediaArtwork._(dir, look);
  }

  /// Where [surah]'s card is (or will be) saved. Use [ensureSurah] before
  /// the item plays, and [prepareSurahs] for the rest of a playlist.
  Uri surahUri(int surah, String reciter) =>
      Uri.file('${_dir.path}/s${surah}_${_hash(reciter)}.png');

  /// Draws [surah]'s card if it isn't saved yet.
  Future<void> ensureSurah(int surah, String reciter) {
    final file = File.fromUri(surahUri(surah, reciter));
    return _once(file, () {
      final data = surahData(surah);
      return _paint(
        title: data.arabic,
        line: '${data.latin.toUpperCase()} · ${_look.digits.number(surah)}',
        reciter: reciter,
        titleSize: 0.2,
        titleFamily: 'Amiri',
      );
    });
  }

  /// Draws a playlist's cards one at a time, starting from [first], so the
  /// next surah's card is ready before it plays. Never throws.
  Future<void> prepareSurahs(
    List<int> surahs,
    String reciter, {
    int first = 0,
  }) async {
    if (surahs.isEmpty) return;
    final start = first.clamp(0, surahs.length - 1);
    final order = [...surahs.skip(start), ...surahs.take(start)];
    for (final surah in order) {
      await ensureSurah(surah, reciter);
    }
  }

  /// A card for anything that isn't a surah (a radio station, a book
  /// without a cover): its title, and an optional second line.
  Future<Uri?> titleCard(String title, {String? subtitle}) async {
    final file = File(
      '${_dir.path}/t_${_hash('$title\n${subtitle ?? ''}')}.png',
    );
    await _once(
      file,
      () => _paint(
        title: title,
        line: subtitle ?? '',
        reciter: '',
        titleSize: 0.11,
        titleFamily: 'Amiri',
      ),
    );
    return file.existsSync() ? file.uri : null;
  }

  Future<void> _once(File file, Future<Uint8List?> Function() paint) {
    if (file.existsSync()) return Future.value();
    return _pending[file.path] ??= () async {
      try {
        final bytes = await paint();
        if (bytes == null) return;
        final temp = File('${file.path}.tmp');
        await temp.writeAsBytes(bytes, flush: true);
        await temp.rename(file.path);
      } catch (error) {
        debugPrint('Could not draw media artwork: $error');
      } finally {
        _pending.remove(file.path);
      }
    }();
  }

  Future<Uint8List?> _paint({
    required String title,
    required String line,
    required String reciter,
    required double titleSize,
    required String titleFamily,
  }) async {
    const r = _size;
    final look = _look;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, r, r));
    final whole = const Rect.fromLTWH(0, 0, r, r);

    canvas.drawRect(
      whole,
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, const Offset(0, r), [
          look.top,
          look.bottom,
        ]),
    );
    canvas.drawRect(
      whole,
      Paint()
        ..shader = ui.Gradient.radial(const Offset(r * .5, r * .42), r * .55, [
          look.glow.withValues(alpha: .28),
          look.glow.withValues(alpha: 0),
        ]),
    );

    const frame = RRect.fromLTRBXY(
      r * .07,
      r * .07,
      r * .93,
      r * .93,
      r * .04,
      r * .04,
    );
    canvas.drawRRect(
      frame,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * .006
        ..color = look.gilt.withValues(alpha: .55),
    );
    for (final corner in [
      const Offset(r * .07, r * .07),
      const Offset(r * .93, r * .07),
      const Offset(r * .07, r * .93),
      const Offset(r * .93, r * .93),
    ]) {
      _rosette(canvas, corner, r * .035, look.gilt, .8);
    }

    // The title, fitted by measuring: at most two lines inside the frame.
    const maxWidth = r * .74;
    var size = r * titleSize;
    late TextPainter titlePainter;
    for (var i = 0; i < 12; i++) {
      titlePainter = _text(
        title,
        TextStyle(
          fontFamily: titleFamily,
          fontFamilyFallback: const ['HudaBengaliDigits'],
          fontWeight: FontWeight.w700,
          fontSize: size,
          height: 1.1,
          color: look.gilt,
        ),
        maxWidth,
        maxLines: 2,
      );
      if (!titlePainter.didExceedMaxLines &&
          titlePainter.width <= maxWidth &&
          titlePainter.height <= r * .4) {
        break;
      }
      size *= .88;
    }
    final titleBottom = r * .55;
    titlePainter.paint(
      canvas,
      Offset((r - titlePainter.width) / 2, titleBottom - titlePainter.height),
    );

    void centred(String text, double fontSize, double alpha, double top) {
      if (text.isEmpty) return;
      final painter = _text(
        text,
        TextStyle(
          fontFamily: 'Amiri',
          fontFamilyFallback: const ['HudaBengaliDigits'],
          fontSize: fontSize,
          // Tracking suits Latin capitals; it would break Arabic joins.
          letterSpacing: _isRtl(text) ? 0 : fontSize * .12,
          color: look.ink.withValues(alpha: alpha),
        ),
        maxWidth,
        maxLines: 1,
      );
      painter.paint(canvas, Offset((r - painter.width) / 2, top));
    }

    centred(line, r * .062, .8, r * .62);
    centred(reciter, r * .052, .6, r * .74);

    final picture = recorder.endRecording();
    final image = await picture.toImage(r.toInt(), r.toInt());
    picture.dispose();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data?.buffer.asUint8List();
  }

  static TextPainter _text(
    String text,
    TextStyle style,
    double maxWidth, {
    required int maxLines,
  }) {
    final rtl = _isRtl(text);
    return TextPainter(
      text: TextSpan(text: text, style: style),
      textAlign: TextAlign.center,
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      maxLines: maxLines,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);
  }

  /// Right-to-left when the text has Hebrew or Arabic letters; Arabic-Indic
  /// digits alone ("AL-KAHF · ١٨") don't make a line right-to-left.
  static bool _isRtl(String text) =>
      RegExp(r'[\u0590-\u065F\u066A-\u06EF\u06FA-\u08FF]').hasMatch(text);

  /// The soft five-petal rosette of Huda's widgets and countdown.
  static void _rosette(
    Canvas canvas,
    Offset c,
    double r,
    Color color,
    double alpha,
  ) {
    final petal = Paint()..color = color.withValues(alpha: alpha * .85);
    for (var i = 0; i < 5; i++) {
      final a = (-90 + i * 72) * math.pi / 180;
      canvas.drawCircle(
        c + Offset(math.cos(a), math.sin(a)) * (r * .5),
        r * .42,
        petal,
      );
    }
    canvas.drawCircle(
      c,
      r * .26,
      Paint()..color = color.withValues(alpha: math.min(1, alpha + .15)),
    );
  }

  /// A short stable name for [text] (FNV-1a), for file names.
  static String _hash(String text) {
    var h = 0x811c9dc5;
    for (final unit in text.codeUnits) {
      h = ((h ^ unit) * 0x01000193) & 0xFFFFFFFF;
    }
    return h.toRadixString(16);
  }

  /// [surah]'s Arabic name and its transliteration.
  @visibleForTesting
  static ({String arabic, String latin}) surahData(int number) {
    final row = number >= 1 && number <= surah.length
        ? surah[number - 1] as Map<dynamic, dynamic>
        : null;
    return (
      arabic: row?['arabic']?.toString() ?? '',
      latin: row?['transliteration']?.toString() ?? '',
    );
  }
}

/// The saved palette's night and the Numerals setting.
class _ArtLook {
  _ArtLook({
    required this.top,
    required this.bottom,
    required this.glow,
    required this.gilt,
    required this.ink,
    required this.digits,
    required this.key,
  });

  final Color top;
  final Color bottom;
  final Color glow;
  final Color gilt;
  final Color ink;
  final DigitSystem digits;
  final String key;

  factory _ArtLook.fromSettings() {
    final cache = getIt.isRegistered<CacheHelper>()
        ? getIt<CacheHelper>()
        : null;
    final paletteName = cache?.getDataString(key: 'color_theme');
    final palette = AppColors.fromStorage(paletteName);
    final language =
        (cache?.getDataString(key: 'app_locale') ??
                cache?.getDataString(key: 'locale') ??
                'en')
            .split(RegExp('[_-]'))
            .first;
    final digits = HudaNumerals.fromStorage(
      cache?.getDataString(key: HudaNumerals.storageKey),
      legacyWidget: cache?.getDataString(key: HudaNumerals.legacyWidgetKey),
    ).resolve(language);
    final t = WidgetLanternTokens.of(
      palette,
      Brightness.dark,
      HudaDetails.fromStorage(
        cache?.getDataString(key: HudaDetails.storageKey),
      ),
    );
    return _ArtLook(
      top: Color.lerp(t.chrome, const Color(0xFF000000), .45)!,
      bottom: Color.lerp(t.chromeEnd, const Color(0xFF000000), .35)!,
      glow: Color.lerp(t.gilt, t.lit, .25)!,
      gilt: t.gilt,
      ink: t.onChrome,
      digits: digits,
      key:
          '${WidgetLanternTokens.hex(t.chrome).substring(1)}_'
          '${WidgetLanternTokens.hex(t.gilt).substring(1)}_${digits.name}',
    );
  }
}
