import 'dart:ui' as ui;
import 'dart:ui' show Color, FontStyle, FontWeight;

abstract final class FilmFonts {
  static const regular = 'Am', italic = 'Ai', bold = 'Ab', hafs = 'uthmanic';

  static const amiriFamily = 'Amiri', hafsFamily = 'uthmanic';

  static ui.TextStyle style(String face, double size, Color color) =>
      ui.TextStyle(
        fontFamily: face == hafs ? hafsFamily : amiriFamily,
        fontSize: size,
        color: color,
        fontStyle: face == italic ? FontStyle.italic : FontStyle.normal,
        fontWeight: face == bold ? FontWeight.w700 : FontWeight.w400,
      );

  static String display(String text, String face) => face == hafs
      ? text
            .replaceAll('\u0657', '\u08f0')
            .replaceAll('\u065e', '\u08f1')
            .replaceAll('\u0656', '\u08f2')
      : text;
}

bool arabicScript(String s) => RegExp(r'[\u0600-\u06ff]').hasMatch(s);

String arabicNumber(int n) =>
    String.fromCharCodes(n.toString().codeUnits.map((x) => x + 0x660 - 48));

String markedAyah(String text, int number) => '$text ﴿${arabicNumber(number)}﴾';
