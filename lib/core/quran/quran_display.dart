/// The app's Hafs typeface.
const hafsFamily = 'uthmanic';

/// [text] as it must be handed to [family] for drawing.
///
/// The Quran text here writes the open tanween with older code points. The
/// Hafs typeface has those marks but cannot place them: they fall off their
/// word and float beside it. It places the same three marks only under the
/// names Unicode later gave them, U+08F0 to U+08F2. One letter for one, so
/// every offset into the text still holds. For drawing only: what is stored,
/// searched, compared or sent as text keeps its own letters.
String quranDisplay(String text, String? family) => family == hafsFamily
    ? text
          .replaceAll('\u0657', '\u08f0')
          .replaceAll('\u065e', '\u08f1')
          .replaceAll('\u0656', '\u08f2')
    : text;
