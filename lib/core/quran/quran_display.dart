const hafsFamily = 'uthmanic';

String quranDisplay(String text, String? family) => family == hafsFamily
    ? text
          .replaceAll('\u0657', '\u08f0')
          .replaceAll('\u065e', '\u08f1')
          .replaceAll('\u0656', '\u08f2')
    : text;
