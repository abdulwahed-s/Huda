import 'dart:typed_data';

class TextUtils {
  static String removeDiacriticsAndNormalize(String input) {
    final units = Uint16List(input.length);
    var length = 0;
    var spaced = false;
    for (var i = 0; i < input.length; i++) {
      var unit = input.codeUnitAt(i);
      if (unit > 0x20 && unit < 0x7f) {
        spaced = false;
      } else if (_isMark(unit)) {
        continue;
      } else if (_isSpace(unit)) {
        if (spaced) continue;
        spaced = true;
        unit = 0x20;
      } else {
        spaced = false;
        unit = switch (unit) {
          0x0671 || 0x0623 || 0x0625 || 0x0622 => 0x0627,
          0x0624 => 0x0648,
          0x0626 || 0x0649 || 0x06cc => 0x064a,
          0x0629 => 0x0647,
          _ => unit,
        };
      }
      units[length++] = unit;
    }
    return String.fromCharCodes(units, 0, length).trim();
  }

  static bool _isMark(int unit) =>
      (unit >= 0x064b && unit <= 0x065f) ||
      (unit >= 0x06d6 && unit <= 0x06ed) ||
      (unit >= 0x0610 && unit <= 0x061a) ||
      unit == 0x0640 ||
      unit == 0x0670;

  static bool _isSpace(int unit) =>
      unit == 0x20 ||
      (unit >= 0x09 && unit <= 0x0d) ||
      unit == 0xa0 ||
      unit == 0x1680 ||
      (unit >= 0x2000 && unit <= 0x200a) ||
      unit == 0x2028 ||
      unit == 0x2029 ||
      unit == 0x202f ||
      unit == 0x205f ||
      unit == 0x3000 ||
      unit == 0xfeff;

  static List<(int, int)> normalizedMatchRanges(String text, String query) {
    final needle = removeDiacriticsAndNormalize(query.toLowerCase());
    if (needle.isEmpty) return const [];

    const folded = {
      'ٱ': 'ا',
      'أ': 'ا',
      'إ': 'ا',
      'آ': 'ا',
      'ؤ': 'و',
      'ئ': 'ي',
      'ى': 'ي',
      'ة': 'ه',
      'ی': 'ي',
    };
    final space = RegExp(r'\s');

    final normal = StringBuffer();
    final origin = <int>[];
    var lastWasSpace = true;
    final lower = text.toLowerCase();
    if (lower.length != text.length) return const [];
    for (var i = 0; i < lower.length; i++) {
      final unit = lower.codeUnitAt(i);
      if (_isMark(unit)) continue;
      final char = lower[i];
      if (space.hasMatch(char)) {
        if (lastWasSpace) continue;
        normal.write(' ');
        origin.add(i);
        lastWasSpace = true;
        continue;
      }
      normal.write(folded[char] ?? char);
      origin.add(i);
      lastWasSpace = false;
    }

    final haystack = normal.toString();
    final ranges = <(int, int)>[];
    var from = 0;
    while (true) {
      final at = haystack.indexOf(needle, from);
      if (at < 0) break;
      final start = origin[at];
      var end = origin[at + needle.length - 1] + 1;
      while (end < text.length && _isMark(text.codeUnitAt(end))) {
        end++;
      }
      ranges.add((start, end));
      from = at + needle.length;
    }
    return ranges;
  }

  static String searchFold(String text) {
    final folded = removeDiacriticsAndNormalize(text.toLowerCase());
    final units = Uint16List(folded.length);
    var length = 0;
    for (var i = 0; i < folded.length; i++) {
      final unit = folded.codeUnitAt(i);
      if (_isSpace(unit) || _searchSeparators.contains(unit)) continue;
      units[length++] = unit < 0x80 ? unit : _latinFold[unit] ?? unit;
    }
    return String.fromCharCodes(units, 0, length);
  }

  static bool searchMatches(String query, Iterable<String?> candidates) {
    final needle = searchFold(query);
    if (needle.isEmpty) return true;
    return candidates.any(
      (candidate) => candidate != null && searchFold(candidate).contains(needle),
    );
  }

  static const _latinAccents = {
    'a': 'àáâãäåāă',
    'e': 'èéêëēė',
    'i': 'ìíîïīı',
    'o': 'òóôõöōø',
    'u': 'ùúûüū',
    'c': 'çć',
    'n': 'ñń',
    's': 'şśšṣ',
    'g': 'ğ',
    'h': 'ḥḫ',
    't': 'ṭţ',
    'd': 'ḍ',
    'z': 'ẓž',
  };

  static final Map<int, int> _latinFold = {
    for (final MapEntry(:key, :value) in _latinAccents.entries)
      for (final unit in value.codeUnits) unit: key.codeUnitAt(0),
  };

  static final _searchSeparators = "-'’‘`ʿʾ.".codeUnits.toSet();

  static int getLevenshteinDistance(String s1, String s2) {
    if (s1 == s2) return 0;
    if (s1.isEmpty) return s2.length;
    if (s2.isEmpty) return s1.length;

    List<int> v0 = List<int>.filled(s2.length + 1, 0);
    List<int> v1 = List<int>.filled(s2.length + 1, 0);

    for (int i = 0; i < s2.length + 1; i++) {
      v0[i] = i;
    }

    for (int i = 0; i < s1.length; i++) {
      v1[0] = i + 1;

      for (int j = 0; j < s2.length; j++) {
        int cost = (s1[i] == s2[j]) ? 0 : 1;
        v1[j + 1] = [v1[j] + 1, v0[j + 1] + 1, v0[j] + cost]
            .reduce((a, b) => a < b ? a : b);
      }

      for (int j = 0; j < s2.length + 1; j++) {
        v0[j] = v1[j];
      }
    }

    return v1[s2.length];
  }
}
