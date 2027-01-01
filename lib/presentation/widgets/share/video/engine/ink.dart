import 'dart:ui' as ui;
import 'dart:ui' show Color, FontStyle, FontWeight;

/// Type faces used by the films. The codes are the short names the approved
/// mocks used; [FilmFonts] maps them to the app's bundled families.
abstract final class FilmFonts {
  /// Amiri regular, italic and bold, and the KFGQPC Hafs face.
  static const regular = 'Am', italic = 'Ai', bold = 'Ab', hafs = 'uthmanic';

  /// The app bundles both families (pubspec `fonts:`), so the engine never
  /// downloads a face. Tests register the same files with [FontLoader].
  static const amiriFamily = 'Amiri', hafsFamily = 'uthmanic';

  static ui.TextStyle style(String face, double size, Color color) =>
      ui.TextStyle(
        fontFamily: face == hafs ? hafsFamily : amiriFamily,
        fontSize: size,
        color: color,
        fontStyle: face == italic ? FontStyle.italic : FontStyle.normal,
        fontWeight: face == bold ? FontWeight.w700 : FontWeight.w400,
      );

  /// The bundled Uthmani text uses older open tanwin code points. In the Hafs
  /// face only U+08F0..U+08F2 carry the anchors, so map them for display. The
  /// source strings stay untouched.
  static String display(String text, String face) => face == hafs
      ? text
            .replaceAll('\u0657', '\u08f0')
            .replaceAll('\u065e', '\u08f1')
            .replaceAll('\u0656', '\u08f2')
      : text;
}

/// Text in Arabic script (Arabic, Urdu) is written right to left and set
/// upright.
bool arabicScript(String s) => RegExp(r'[\u0600-\u06ff]').hasMatch(s);

/// Arabic-Indic digits for ayah marks.
String arabicNumber(int n) =>
    String.fromCharCodes(n.toString().codeUnits.map((x) => x + 0x660 - 48));

/// An ayah with its end mark, as printed: the mark never starts a line.
String markedAyah(String text, int number) => '$text ﴿${arabicNumber(number)}﴾';
