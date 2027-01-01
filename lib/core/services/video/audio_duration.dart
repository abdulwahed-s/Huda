import 'dart:typed_data';

/// Measures recitation clips in Dart, without decoding: MP3 by walking every
/// frame header, M4A/MP4 by the movie header. The films pace the writing to
/// these lengths, so they must match what the native encoder plays.
///
/// Returns null when the bytes aren't a readable MP3 or M4A.
abstract final class AudioDuration {
  static double? of(Uint8List bytes) {
    if (bytes.length >= 12 &&
        bytes[4] == 0x66 && // f
        bytes[5] == 0x74 && // t
        bytes[6] == 0x79 && // y
        bytes[7] == 0x70) {
      return mp4(bytes);
    }
    return mp3(bytes);
  }

  // Bitrates in kbit/s by [version row][layer column][index].
  // Rows: MPEG-1, MPEG-2/2.5. Columns: Layer I, II, III.
  static const _bitrates = <List<List<int>>>[
    [
      [0, 32, 64, 96, 128, 160, 192, 224, 256, 288, 320, 352, 384, 416, 448],
      [0, 32, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 384],
      [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320],
    ],
    [
      [0, 32, 48, 56, 64, 80, 96, 112, 128, 144, 160, 176, 192, 224, 256],
      [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160],
      [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160],
    ],
  ];

  static const _sampleRates = <List<int>>[
    [11025, 12000, 8000], // MPEG-2.5
    [], // reserved
    [22050, 24000, 16000], // MPEG-2
    [44100, 48000, 32000], // MPEG-1
  ];

  /// A frame header at [i]: (length in bytes, samples, sample rate), or null.
  static (int, int, int)? _frame(Uint8List b, int i) {
    if (i + 4 > b.length) return null;
    if (b[i] != 0xFF || (b[i + 1] & 0xE0) != 0xE0) return null;
    final version = (b[i + 1] >> 3) & 3; // 0: 2.5, 1: reserved, 2: 2, 3: 1
    final layer = (b[i + 1] >> 1) & 3; // 1: III, 2: II, 3: I
    if (version == 1 || layer == 0) return null;
    final bitrateIndex = b[i + 2] >> 4;
    final rateIndex = (b[i + 2] >> 2) & 3;
    if (bitrateIndex == 0 || bitrateIndex == 15 || rateIndex == 3) return null;
    final padding = (b[i + 2] >> 1) & 1;
    final mpeg1 = version == 3;
    final column = 3 - layer; // I → 0, II → 1, III → 2
    final kbps = _bitrates[mpeg1 ? 0 : 1][column][bitrateIndex] * 1000;
    final rate = _sampleRates[version][rateIndex];
    final int samples, length;
    if (layer == 3) {
      samples = 384;
      length = (12 * kbps ~/ rate + padding) * 4;
    } else if (layer == 2 || mpeg1) {
      samples = 1152;
      length = 144 * kbps ~/ rate + padding;
    } else {
      samples = 576;
      length = 72 * kbps ~/ rate + padding;
    }
    if (length < 4) return null;
    return (length, samples, rate);
  }

  /// Where the first MPEG frame begins, or -1.
  static int _start(Uint8List b) {
    var i = 0;
    // ID3v2 tags (there may be more than one).
    while (i + 10 <= b.length &&
        b[i] == 0x49 &&
        b[i + 1] == 0x44 &&
        b[i + 2] == 0x33) {
      final size =
          (b[i + 6] & 0x7F) << 21 |
          (b[i + 7] & 0x7F) << 14 |
          (b[i + 8] & 0x7F) << 7 |
          (b[i + 9] & 0x7F);
      i += 10 + size + ((b[i + 5] & 0x10) != 0 ? 10 : 0);
    }
    // Find the first frame whose successor also parses (a false sync in
    // tag padding or junk otherwise passes).
    final searchEnd = b.length < i + 65536 ? b.length : i + 65536;
    for (var j = i; j < searchEnd; j++) {
      final f = _frame(b, j);
      if (f == null) continue;
      final next = j + f.$1;
      if (next == b.length || _frame(b, next) != null) return j;
    }
    return -1;
  }

  /// The MPEG frames of [b] that are over by [seconds], without tags: they
  /// would tell a decoder of the whole recording.
  static Uint8List until(Uint8List b, double seconds) {
    final first = _start(b);
    if (first < 0) return b;
    var from = first;
    var f = _frame(b, first);
    if (f != null && _isInfoFrame(b, first, f.$1)) from += f.$1;
    var at = .0, i = from;
    while ((f = _frame(b, i)) != null) {
      at += f!.$2 / f.$3;
      if (at > seconds) break;
      i += f.$1;
    }
    return Uint8List.sublistView(b, from, i < b.length ? i : b.length);
  }

  /// Seconds of MPEG audio, counting every frame. A leading Xing/Info/VBRI
  /// frame carries no audio and isn't counted.
  static double? mp3(Uint8List b) => _sound(b)?.seconds;

  /// [b] without a header that counts other frames than there are, or null
  /// where nothing is wrong. Some recordings were cut out of a longer one and
  /// still tell of that: Apple's reader fails at the end of those.
  static Uint8List? mended(Uint8List b) {
    final sound = _sound(b);
    final told = sound?.told;
    if (sound == null || told == null || (told - sound.frames).abs() <= 2) {
      return null;
    }
    return Uint8List.sublistView(b, sound.from);
  }

  /// The sound in an MP3: where it begins, its frames, how many of them the
  /// header tells of, and its length.
  static ({int from, int frames, int? told, double seconds})? _sound(
    Uint8List b,
  ) {
    final first = _start(b);
    if (first < 0) return null;

    var samples = 0, frames = 0, from = first;
    int? rate, told;
    var checkedInfo = false;
    // LAME's encoder delay + padding: decoders that honour the gapless tag
    // (AVFoundation, ffmpeg) play this many samples fewer.
    var trim = 0;
    var covered = 0;
    var j = first;
    final audioStart = first;
    while (j < b.length) {
      final f = _frame(b, j);
      if (f == null) {
        // ID3v1 / APE tags at the end, or a damaged frame: resync nearby.
        if (j + 3 <= b.length &&
            b[j] == 0x54 &&
            b[j + 1] == 0x41 &&
            b[j + 2] == 0x47) {
          break;
        }
        var found = false;
        final limit = j + 4096 < b.length ? j + 4096 : b.length;
        for (var k = j + 1; k < limit; k++) {
          final g = _frame(b, k);
          if (g != null &&
              (k + g.$1 >= b.length || _frame(b, k + g.$1) != null)) {
            j = k;
            found = true;
            break;
          }
        }
        if (!found) break;
        continue;
      }
      final info = !checkedInfo && _isInfoFrame(b, j, f.$1);
      if (info) {
        trim = _lameTrim(b, j, f.$1);
        told = _told(b, j);
        from = j + f.$1;
      }
      checkedInfo = true;
      if (!info) {
        frames++;
        // (The Xing/Info/VBRI frame is silent metadata and isn't counted.)
        rate ??= f.$3;
        if (f.$3 == rate) samples += f.$2;
      }
      covered += f.$1;
      j += f.$1;
    }
    if (rate == null || samples == 0) return null;
    // A file cut short or mostly junk isn't a clip we can trust.
    if (covered < (b.length - audioStart) * .8 &&
        b.length - audioStart > 8192) {
      return null;
    }
    return (
      from: from,
      frames: frames,
      told: told,
      seconds: (samples > trim ? samples - trim : samples) / rate,
    );
  }

  /// Where the Xing/Info header in the frame at [i] begins, or null.
  static int? _xing(Uint8List b, int i) {
    final mpeg1 = ((b[i + 1] >> 3) & 3) == 3;
    final mono = (b[i + 3] >> 6) == 3;
    final xing = i + 4 + (mpeg1 ? (mono ? 17 : 32) : (mono ? 9 : 17));
    if (xing + 8 > b.length) return null;
    final tag = String.fromCharCodes(b.sublist(xing, xing + 4));
    return tag == 'Xing' || tag == 'Info' ? xing : null;
  }

  /// How many frames of sound a Xing/Info header tells of.
  static int? _told(Uint8List b, int i) {
    final xing = _xing(b, i);
    if (xing == null || b[xing + 7] & 1 == 0 || xing + 12 > b.length) {
      return null;
    }
    return ByteData.sublistView(b).getUint32(xing + 8);
  }

  /// Delay + padding from the LAME tag after a Xing/Info header, or 0.
  static int _lameTrim(Uint8List b, int i, int length) {
    final xing = _xing(b, i);
    if (xing == null) return 0;
    final flags = b[xing + 7];
    var o = xing + 8;
    if (flags & 1 != 0) o += 4; // frames
    if (flags & 2 != 0) o += 4; // bytes
    if (flags & 4 != 0) o += 100; // TOC
    if (flags & 8 != 0) o += 4; // quality
    // The LAME extension: 9 bytes of encoder name, then 12 more bytes, then
    // 12 bits of delay and 12 bits of padding.
    if (o + 24 > b.length || o + 24 > i + length) return 0;
    final name = String.fromCharCodes(b.sublist(o, o + 4));
    if (name != 'LAME' && name != 'Lavf' && name != 'Lavc') return 0;
    final delay = (b[o + 21] << 4) | (b[o + 22] >> 4);
    final padding = ((b[o + 22] & 0x0F) << 8) | b[o + 23];
    return delay + padding;
  }

  static bool _isInfoFrame(Uint8List b, int i, int length) {
    bool tag(int at, String s) {
      if (at + 4 > b.length || at + 4 > i + length) return false;
      for (var k = 0; k < 4; k++) {
        if (b[at + k] != s.codeUnitAt(k)) return false;
      }
      return true;
    }

    final mpeg1 = ((b[i + 1] >> 3) & 3) == 3;
    final mono = (b[i + 3] >> 6) == 3;
    final side = mpeg1 ? (mono ? 17 : 32) : (mono ? 9 : 17);
    final at = i + 4 + side;
    return tag(at, 'Xing') || tag(at, 'Info') || tag(i + 36, 'VBRI');
  }

  /// Seconds of an MP4/M4A from `moov/mvhd` (timescale and duration).
  static double? mp4(Uint8List b) {
    final data = ByteData.sublistView(b);
    double? walk(int start, int end) {
      var i = start;
      while (i + 8 <= end) {
        var size = data.getUint32(i);
        final type = String.fromCharCodes(b.sublist(i + 4, i + 8));
        var header = 8;
        if (size == 1) {
          if (i + 16 > end) return null;
          size = data.getUint32(i + 8) * 0x100000000 + data.getUint32(i + 12);
          header = 16;
        } else if (size == 0) {
          size = end - i;
        }
        if (size < header || i + size > end) return null;
        if (type == 'moov') return walk(i + header, i + size);
        if (type == 'mvhd') {
          final v = b[i + header];
          final p = i + header + 4;
          if (v == 1) {
            if (p + 28 > end) return null;
            final scale = data.getUint32(p + 16);
            final duration =
                data.getUint32(p + 20) * 0x100000000 + data.getUint32(p + 24);
            return scale == 0 ? null : duration / scale;
          }
          if (p + 16 > end) return null;
          final scale = data.getUint32(p + 8);
          final duration = data.getUint32(p + 12);
          return scale == 0 ? null : duration / scale;
        }
        i += size;
      }
      return null;
    }

    final seconds = walk(0, b.length);
    return seconds != null && seconds > 0 && seconds.isFinite ? seconds : null;
  }
}
