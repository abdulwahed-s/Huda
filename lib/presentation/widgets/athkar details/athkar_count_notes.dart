typedef AthkarImageTexts = ({List<String> texts, bool showRepeat});

abstract final class AthkarCountNotes {
  static final _harakat = RegExp('[\u064B-\u065F\u0670\u0640]');

  static const _arNumbers = {
    'واحدة': 1,
    'ثلاث': 3,
    'أربع': 4,
    'اربع': 4,
    'خمس': 5,
    'ست': 6,
    'سبع': 7,
    'ثمان': 8,
    'ثماني': 8,
    'تسع': 9,
    'عشر': 10,
    'إحدى عشرة': 11,
    'ثلاث وثلاثين': 33,
    'أربع وثلاثين': 34,
    'اربع وثلاثين': 34,
    'مائة': 100,
    'مئة': 100,
    'مائه': 100,
  };

  static const _arAccusative = {
    'ثلاثا': 3,
    'أربعا': 4,
    'اربعا': 4,
    'سبعا': 7,
    'عشرا': 10,
    'ثلاثا وثلاثين': 33,
    'أربعا وثلاثين': 34,
    'اربعا وثلاثين': 34,
  };

  static const _arTimes = {'مرة', 'مره', 'مرات'};

  static const _enNumbers = {
    'one': 1,
    'two': 2,
    'three': 3,
    'four': 4,
    'five': 5,
    'six': 6,
    'seven': 7,
    'eight': 8,
    'nine': 9,
    'ten': 10,
    'eleven': 11,
    'thirty-three': 33,
    'thirty three': 33,
    'thirty-four': 34,
    'thirty four': 34,
    'one hundred': 100,
    'a hundred': 100,
    'hundred': 100,
  };

  static final _enCount = RegExp(
    r'^(?:(?:recite|say|repeat)\s+(?:it\s+)?)?'
    r'(\d+|[a-z]+(?:[- ][a-z]+)?)\s*times?$',
  );

  static String _bare(String note) => note
      .replaceAll(_harakat, '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .replaceFirst(RegExp(r'\s*[.،,]$'), '')
      .trim();

  static int? countOf(String note) {
    final bare = _bare(note);
    if (bare.isEmpty) return null;
    if (RegExp('[\u0600-\u06FF]').hasMatch(bare)) {
      if (_arAccusative[bare] case final n?) return n;
      if (bare == 'مرة' || bare == 'مرة واحدة' || bare == 'مره واحدة') {
        return 1;
      }
      if (bare == 'مرتين' || bare == 'مرتان') return 2;
      final space = bare.lastIndexOf(' ');
      if (space < 0) return null;
      final times = bare.substring(space + 1);
      if (!_arTimes.contains(times)) return null;
      return _arNumbers[bare.substring(0, space)];
    }
    final lower = bare.toLowerCase();
    switch (lower) {
      case 'once':
        return 1;
      case 'twice':
        return 2;
      case 'thrice':
        return 3;
    }
    final m = _enCount.firstMatch(lower);
    if (m == null) return null;
    final number = m.group(1)!;
    return int.tryParse(number) ?? _enNumbers[number];
  }

  static bool isCount(String note) => countOf(note) != null;

  static bool _mentionsCount(String note) {
    final bare = _bare(note);
    if (countOf(bare) != null) return true;
    return _inlineCount.hasMatch(bare) ||
        RegExp(r'\btimes\b', caseSensitive: false).hasMatch(bare);
  }

  static final _inlineCount = RegExp(
    r'(?:^|\s)(?:مرة|مره|مرات|مرتين|مرتان|مرار|مائة تسبيحة|'
    r'ثلاثا|أربعا|اربعا|سبعا|عشرا)(?=[\s.،,؛:!?؟]|$)|'
    r'\b(?:\d+|one|two|three|four|five|six|seven|eight|nine|ten|eleven|hundred)'
    r'\s*times?\b|\b(?:once|twice|thrice)\b',
    caseSensitive: false,
  );

  static final _bracket = RegExp(r'\(([^()\[\]]*)\)|\[([^()\[\]]*)\]');

  static const _closing = r'[)\]﴾»”’\p{Po}]';
  static final _trailing = RegExp('^(?:\\s|$_closing)*\$', unicode: true);
  static const _connector = r'\s*[،,]?\s*(?:أَوْ|أو|او|or)\s*';
  static final _betweenCounts = RegExp('^$_connector\$');

  static List<String> forImage(List<String> texts, {required int repeat}) =>
      decide(texts, repeat: repeat).texts;

  static AthkarImageTexts decide(List<String> texts, {required int repeat}) {
    if (repeat <= 1) return (texts: texts, showRepeat: false);
    final keepNotes = (texts: texts, showRepeat: false);
    var found = false;
    for (final text in texts) {
      if (_inlineCount.hasMatch(
        text.replaceAll(_bracket, ' ').replaceAll(_harakat, ''),
      )) {
        return keepNotes;
      }
      final counts = <RegExpMatch>[];
      for (final m in _bracket.allMatches(text)) {
        final note = m.group(1) ?? m.group(2) ?? '';
        if (!_mentionsCount(note)) continue;
        if (countOf(note) != repeat) return keepNotes;
        counts.add(m);
      }
      if (counts.isEmpty) continue;
      if (!_trailing.hasMatch(text.substring(counts.last.end))) {
        return keepNotes;
      }
      if (counts.length > 1) {
        if (counts.length != 2) return keepNotes;
        final gap = text.substring(counts.first.end, counts.last.start);
        if (!_betweenCounts.hasMatch(gap)) return keepNotes;
      }
      found = true;
    }
    return (
      texts: found ? [for (final text in texts) strip(text)] : texts,
      showRepeat: true,
    );
  }

  static String strip(String text) {
    var out = text.replaceAllMapped(_bracket, (m) {
      final note = m.group(1) ?? m.group(2) ?? '';
      return isCount(note) ? '\u0000' : m.group(0)!;
    });
    if (!out.contains('\u0000')) return text;
    out = out.replaceAll(RegExp('\u0000$_connector\u0000'), '\u0000');
    return out
        .replaceAll(RegExp('\\s*\u0000\\s*(?=$_closing)', unicode: true), '')
        .replaceAll(RegExp('\\s*\u0000\\s*'), ' ')
        .replaceAllMapped(RegExp(r'([.،,؛;])\s*\1'), (m) => m.group(1)!)
        .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
        .replaceAll(RegExp(r'[ \t]+\n'), '\n')
        .trim();
  }
}
