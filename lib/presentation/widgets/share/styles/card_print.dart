import 'package:material_ui/material_ui.dart';
import '../share_style.dart';
import '../share_pagination.dart';
import 'art.dart';
import 'fit.dart';
import 'kit.dart';
import 'palette.dart';

Widget signature(
  Design d,
  Palette m,
  String sender, {
  String family = 'Amiri',
  CustomPainter? knot,
}) {
  Widget detail() => ClipRect(
    child: CustomPaint(
      size: const Size.square(12),
      painter: knot ?? Detail(d, m, divider: true),
    ),
  );
  Widget rule(double width) =>
      Container(width: width, height: .75, color: m.gold);
  Widget row(List<Widget> children) =>
      Row(mainAxisSize: MainAxisSize.min, children: children);
  final name = Text(
    sender,
    style: font(family, size: 18, color: m.ink, inherit: false, height: 1.4),
  );
  const space = SizedBox(width: 9);
  final signature = switch (d) {
    Design.sprigs => row([rule(26), space, name, space, detail()]),
    Design.garland => row([detail(), space, name, space, detail()]),
    Design.tiles => row([
      rule(34),
      detail(),
      space,
      name,
      space,
      detail(),
      rule(34),
    ]),
    Design.plaster => Container(
      padding: const EdgeInsets.symmetric(horizontal: 21),
      decoration: BoxDecoration(
        border: Border.symmetric(horizontal: BorderSide(color: m.gold)),
      ),
      child: name,
    ),
    Design.ebru => row([rule(28), space, name]),
    Design.iznik => row([detail(), detail(), space, name]),
    Design.dome => Column(
      mainAxisSize: MainAxisSize.min,
      children: [detail(), name],
    ),
    Design.mashrabiya || Design.sadu => row([name, space, rule(24), space, rule(5)]),
    Design.letter => row([name, space, detail()]),
    Design.paper || Design.asiri => row([detail(), space, name, space, detail()]),
    Design.khayamiya => row([rule(20), space, name, space, rule(20)]),
  };

  return SizedBox(
    height: 42,
    child: Align(
      alignment: d.craft?.start ?? false
          ? AlignmentDirectional.centerStart
          : d == Design.ebru
          ? AlignmentDirectional.centerEnd
          : Alignment.center,
      child: FittedBox(fit: BoxFit.scaleDown, child: signature),
    ),
  );
}

const _fallback = ['Amiri', 'HudaBengaliDigits', 'Kohinoor Bangla', 'Noto Sans Bengali'];

/// [slim]: the spaces between the parts give a little to the picture.
ShareBlock cardBlock(CardShareContent card, int index, Palette m, bool signed, {bool slim = false}) {
  final t = card.texts[index];
  final pair = card.paired;
  final q = t.kind == ShareTextKind.ayah;
  final source = t.kind == ShareTextKind.label;
  final sacred = q || t.kind == ShareTextKind.hadith;
  final n = card.texts.first.text.length;
  final rtl = t.direction == TextDirection.rtl;
  final max = pair
      ? 20.0
      : signed
      ? 22.0
      : n > 135
      ? 21.0
      : n > 90
      ? 23.0
      : n > 55
      ? 26.0
      : 30.0;
  // Give short closing phrases room on their own line. Symmetric insets
  // leave the original spaces, marks and word boundaries intact.
  final inset = switch ((t.kind, card.wordingId)) {
    (ShareTextKind.hadith, '06') => 43.0,
    (ShareTextKind.hadith, '01' || '10' || '17') => 26.0,
    (ShareTextKind.hadith, '03') when card.texts.length == 2 => 25.0,
    (ShareTextKind.translation, '18' || '21' || '17') when !rtl => 17.0,
    (ShareTextKind.label, '02' || '09' || '11' || '12' || '19') when !rtl =>
      26.0,
    _ => 0.0,
  };
  return ShareBlock(
    role: shareRoleOf(t),
    text: t.text,
    insetStart: inset,
    insetEnd: inset,
    direction: t.direction,
    gapBefore: source
        ? (pair
              ? 7
              : signed
              ? 9
              : slim
              ? 13
              : 16)
        : pair
        ? (sacred ? 24 : 7)
        : signed
        ? 22
        : slim
        ? 28
        : 34,
    textAlign: TextAlign.center,
    keepWithNext: t.keepWithNext,
    range: sacred
        ? SizeRange(20, max)
        : source
        ? SizeRange.fixed(rtl ? 14 : 13)
        : rtl
        ? SizeRange.fixed(pair ? 15 : 17)
        : SizeRange(
            14,
            pair
                ? 14
                : n > 135
                ? 15
                : 16.5,
          ),
    style: (size) => font(
      q ? 'uthmanic' : 'Amiri',
      size: size,
      color: source
          ? m.brass
          : sacred
          ? m.ink
          : m.quiet,
      weight: source ? 700 : 400,
      inherit: false,
      height: sacred
          ? (q
                ? (pair ? 1.83 : 1.96)
                : pair
                ? 1.7
                : 1.81)
          : rtl
          ? (pair ? 1.45 : 1.55)
          : 1.34,
    ).copyWith(fontFamilyFallback: _fallback),
  );
}

Widget cardPage(
  BuildContext context,
  SharePageSpec spec,
  CardShareContent card,
  Widget text,
  Design d,
  Palette m,
  LatticePattern pattern,
  bool ruqaa,
  String? sender,
  String? recipient, [
  Reach? reach,
]) {
  final ar = Localizations.localeOf(context).languageCode == 'ar';
  final fit = Fit.of(d, spec.format, card, signed: sender != null || recipient != null, reach: reach);
  final family = ar && ruqaa ? 'ArefRuqaa' : 'Amiri';
  return CustomPaint(
    painter: Scene(
      d,
      m,
      Directionality.of(context) == TextDirection.rtl,
      pattern: pattern,
      fit: fit,
    ),
    child: Padding(
      padding: EdgeInsetsDirectional.fromSTEB(fit.start, fit.top, fit.end, fit.bottom),
      child: Column(
        children: [
          SizedBox(
            width: fit.title,
            height: 36,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  card.title,
                  style: font(
                    family,
                    size: ar ? 21 : 19,
                    weight: 700,
                    height: 1.4,
                    inherit: false,
                    color: m.brass,
                  ).copyWith(fontFamilyFallback: _fallback),
                ),
              ),
            ),
          ),
          SizedBox(height: fit.gap),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (recipient != null)
                  SizedBox(
                    height: 31,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        recipient,
                        style: font(family, size: 17, color: m.brass, inherit: false, height: 1.4),
                      ),
                    ),
                  ),
                Flexible(child: text),
                if (sender != null) signature(d, m, sender, family: family),
              ],
            ),
          ),
          SizedBox(height: fit.tight ? 2 : 8),
          SizedBox(
            height: 24,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (spec.count > 1) ...[
                  Text(
                    pageLabel(context, spec.index, spec.count),
                    key: const ValueKey('share_page_mark'),
                    style: font('Amiri', size: 12, color: m.brass, inherit: false),
                  ),
                  const SizedBox(width: 12),
                ],
                BrandLine(color: m.brass, size: 11),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
