import 'package:huda/core/theme/huda_format.dart';
import 'styles/kit.dart' show arDigits;

/// Only for known Quran passages. A card excerpt may have outer quotation
/// marks for the image, or already carry ayah-end digits (Al-Fajr 1–2).
String sharedAyah(String text, {int? number}) {
  var verse = text.trim();
  if ((verse.startsWith('«') && verse.endsWith('»')) ||
      (verse.startsWith('﴿') && verse.endsWith('﴾'))) {
    verse = verse.substring(1, verse.length - 1);
  }
  if (number != null) return '﴿$verse﴾\u00a0${arDigits(number)}';
  if (RegExp(r'\s[٠-٩]+$').hasMatch(verse)) {
    return RegExp(
      r'(.+?)\s+([٠-٩]+)(?:\s+|$)',
      dotAll: true,
    ).allMatches(verse).map((m) => '﴿${m[1]}﴾\u00a0${m[2]}').join('\n');
  }
  return '﴿$verse﴾';
}

/// Keep numeric ranges together in source lines, including chapter:verse.
String sharedReference(HudaFormat format, String source) => format.localize(
  source.replaceAllMapped(
    RegExp(r'(?:\p{Nd}+:)?\p{Nd}+[-–]\p{Nd}+', unicode: true),
    (m) => '\u2066${m[0]}\u2069',
  ),
);
