import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:huda/core/services/share_font_service.dart';
import 'package:huda/core/theme/capitals.dart';
import 'package:huda/l10n/app_localizations.dart';

import '../share_pagination.dart';
import '../share_style.dart';
import 'art.dart' show Tint, grad, haze;
import 'classic/classic.dart';
import 'kit.dart';
import 'palette.dart';

enum DayDesign {
  almanac(null),
  lanternNight(ClassicArt.sprigs),
  blossoms(ClassicArt.iznik);

  const DayDesign(this.art);
  final ClassicArt? art;
  List<Palette> get moods => switch (this) {
    almanac => leaf,
    lanternNight => [lantern[1], lantern.first],
    blossoms => [flowers.first, flowers[1]],
  };
  String label(AppLocalizations l) => switch (this) {
    almanac => l.shareAlmanac,
    lanternNight => l.shareSprigs,
    blossoms => l.shareIznik,
  };
}

class PrayerDayStyle extends ShareStyle {
  const PrayerDayStyle(this.design, this.mood, {this.loaded = const {}});
  static final standard = PrayerDayStyle(DayDesign.almanac, leaf.first);
  final DayDesign design;
  final Palette mood;
  final Set<ShareFont> loaded;

  @override
  String get id => 'day-${design.name}/${mood.id}';
  @override
  bool fits(ShareContent content) => content is PrayerDayContent;

  Set<ShareFont> requiredFonts(String language) {
    final ar = language == 'ar';
    return {
      if (ar && design == DayDesign.lanternNight) ShareFont.kufi,
      if (ar && design == DayDesign.blossoms) ShareFont.ruqaa,
      if ((ar && design != DayDesign.lanternNight) ||
          (design == DayDesign.blossoms &&
              const {
                'en',
                'fr',
                'de',
                'es',
                'ms',
                'tr',
                'ru',
              }.contains(language)))
        ShareFont.messiri,
    };
  }

  // The day is one table. It has no paragraphs to paginate.
  @override
  ShareBlock block(
    BuildContext context,
    ShareFormat format,
    ShareContent content,
    int index,
  ) => throw RangeError.index(index, content.texts);

  @override
  Widget page(BuildContext context, SharePageSpec spec, Widget text) =>
      card(spec.content as PrayerDayContent, spec.format);

  Widget card(PrayerDayContent content, ShareFormat format) =>
      MediaQuery.withNoTextScaling(
        child: Material(
          type: MaterialType.transparency,
          child: SizedBox(
            width: ShareFormat.width,
            height: format.autoHeight ? null : format.height,
            child: _DayCard(this, content, format),
          ),
        ),
      );
}

class _DayCard extends StatelessWidget {
  const _DayCard(this.style, this.d, this.format);
  final PrayerDayStyle style;
  final PrayerDayContent d;
  final ShareFormat format;
  Palette get m => style.mood;
  bool get rtl => d.language == 'ar' || d.language == 'ur';
  bool get story => format == ShareFormat.story;
  bool get square => format == ShareFormat.square;
  bool get leafCard => style.design == DayDesign.almanac;
  bool get night => style.design == DayDesign.lanternNight;
  bool get floral => style.design == DayDesign.blossoms;
  bool get stacked => floral && !const {'ar', 'en'}.contains(d.language);
  Color get accent => floral ? (m.dark ? m.gold : m.deep) : m.brass;
  double get scale => square
      ? .86
      : story
      ? 1.12
      : 1;
  static final _marked = RegExp(
    r'[\u064b-\u065f\u0670\u06d6-\u06ed\u0660-\u0669\u06f0-\u06f9]',
  );

  Widget text(
    String value,
    double size, {
    Color? color,
    bool strong = false,
    ShareFont? family,
    double spacing = 0,
    double ratio = 1.2,
    TextDirection? direction,
    Key? key,
  }) {
    final face =
        family != null &&
            style.loaded.contains(family) &&
            style.requiredFonts(d.language).contains(family) &&
            !(family == ShareFont.messiri && _marked.hasMatch(value))
        ? family.family
        : 'Amiri';
    return Text(
      value,
      key: key,
      textDirection: direction,
      textAlign: TextAlign.center,
      style: font(
        face,
        size: size * scale,
        height: ratio,
        letterSpacing: spacing * scale,
        color: color ?? m.ink,
        weight: strong ? 700 : null,
        inherit: false,
      ),
    );
  }

  Widget label(String value, {bool friday = false, bool heading = false}) {
    final caps = !rtl && leafCard;
    return text(
      caps ? capitals(value, d.language) : value,
      heading
          ? (rtl ? 13 : 11)
          : rtl
          ? (night ? 15.5 : 13.5)
          : caps
          ? 10.5
          : night
          ? 16
          : 13,
      family: rtl && night
          ? ShareFont.kufi
          : rtl || floral
          ? ShareFont.messiri
          : null,
      color: heading || friday
          ? accent
          : night
          ? m.ink
          : m.quiet,
      strong: friday || heading || rtl,
      spacing: caps ? (heading ? 2.15 : 1.31) : 0,
    );
  }

  Widget name(int i) {
    final friday = i == 2 && d.friday;
    final title = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (friday) ...[
          CustomPaint(
            key: const ValueKey('day-friday'),
            size: const Size.square(11),
            painter: FridayFlower(m, floral),
          ),
          const SizedBox(width: 4),
        ],
        Flexible(child: label(d.rows[i].name, friday: friday)),
      ],
    );
    final day = d.rows[i].dayLabel;
    if (day == null) return title;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 5,
      children: [
        title,
        text(
          day,
          rtl ? 12 : 11,
          color: m.quiet,
          key: ValueKey('day-offset-$i'),
        ),
      ],
    );
  }

  Widget time(int i) {
    final row = d.rows[i];
    final friday = i == 2 && d.friday;
    final size = leafCard
        ? 27.0
        : floral
        ? 19.0
        : 21.5;
    final period = row.period;
    Widget suffix() => text(
      period!,
      rtl ? 12 : 9,
      color: friday ? accent : m.quiet,
      strong: true,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        if (period != null && d.periodFirst) ...[
          suffix(),
          const SizedBox(width: 3),
        ],
        text(
          row.digits,
          size + (rtl ? 2 : 0),
          key: ValueKey('day-time-$i'),
          color: friday
              ? accent
              : i == 1
              ? m.quiet
              : m.ink,
          strong: true,
          ratio: 1.18,
          direction: TextDirection.ltr,
        ),
        if (period != null && !d.periodFirst) ...[
          const SizedBox(width: 3),
          suffix(),
        ],
      ],
    );
  }

  Widget list() => Column(
    children: [
      for (int i = 0; i < 6; i++)
        Expanded(
          child: Row(
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 154),
                child: name(i),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(8, 6, 8, 0),
                  child: Divider(
                    thickness: .56,
                    color: m.gold.at(i == 2 && d.friday ? .94 : .43),
                  ),
                ),
              ),
              time(i),
            ],
          ),
        ),
    ],
  );

  Widget entry(int i) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      name(i),
      SizedBox(height: square || (stacked && d.rows[i].dayLabel != null) ? 1 : 3),
      time(i),
    ],
  );
  Widget grid() {
    if (floral) {
      return Column(
        children: [
          for (int i = 0; i < 3; i++) ...[
            if (i > 0)
              Divider(
                color: m.glaze.at(.42),
                thickness: .65,
                height: square ? 5 : 14,
              ),
            Expanded(
              child: Row(
                children: [
                  for (int j = 0; j < 2; j++) ...[
                    if (j == 1)
                      VerticalDivider(
                        width: story ? 22 : 30,
                        indent: 5,
                        endIndent: 5,
                        thickness: .65,
                        color: m.gold.at(.69),
                      ),
                    Expanded(
                      child: stacked
                          ? entry(i + j * 3)
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(child: name(i + j * 3)),
                                time(i + j * 3),
                              ],
                            ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      );
    }
    return Row(
      children: [
        for (int col = 0; col < 2; col++) ...[
          if (col != 0)
            VerticalDivider(
              width: 1,
              color: m.gold.at(.52),
              thickness: .6,
              indent: story ? 4 : 10,
              endIndent: story ? 4 : 10,
            ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [for (int j = 0; j < 3; j++) entry(col * 3 + j)],
            ),
          ),
        ],
      ],
    );
  }

  Widget date() {
    final title = label(d.title, heading: true);
    final city = text(
      d.city,
      floral ? 15 : 14,
      strong: true,
      key: const ValueKey('day-city'),
    );
    final hijri = text(d.hijri, leafCard ? 32 : 26, strong: rtl);
    final day = text(
      '${d.weekday}  ·  ${d.date}',
      rtl ? 15 : 14,
      color: m.quiet,
    );
    return Column(
      key: const ValueKey('day-date'),
      mainAxisSize: MainAxisSize.min,
      children: [
        title,
        SizedBox(
          height: square
              ? 4
              : night
              ? 7
              : 11,
        ),
        if (floral) ...[
          text(
            d.weekday,
            rtl ? 34 : 31,
            color: accent,
            family: rtl ? ShareFont.ruqaa : null,
            strong: true,
          ),
          SizedBox(height: square ? 3 : 7),
          text('${d.hijri}   •   ${d.date}', 15.5),
        ] else ...[
          hijri,
          const SizedBox(height: 3),
          day,
        ],
        const SizedBox(height: 4),
        city,
        if (leafCard) ...[
          SizedBox(height: square ? 3 : 8),
          CustomPaint(
            size: Size(86 * scale, 14 * scale),
            painter: ClassicDetail(m, divider: true),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final inset = leafCard
        ? 28.0
        : night
        ? 39.0
        : 32.0;
    final top = story
        ? format.safeTop + 5
        : square
        ? (leafCard ? 22.0 : 29.0)
        : leafCard
        ? 30.0
        : 43.0;
    final bottom = story
        ? format.safeBottom + 5
        : square
        ? (leafCard ? 21.0 : 30.0)
        : leafCard
        ? 27.0
        : 47.0;
    final foot = text(d.method, rtl ? 11.5 : 10.5, color: m.quiet);
    final logo = BrandLine(color: accent, size: 10.5 * scale);
    final register = KeyedSubtree(
      key: const ValueKey('day-rows'),
      child: night ? list() : grid(),
    );
    // On Post, cap the register at the study's dimensions so the bottom
    // corners stay clear. Story uses all the space between date and credit.
    final postHeight = leafCard
        ? 190.0
        : night
        ? 204.0
        : stacked
        ? 188.0
        : 160.0;
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: CustomPaint(
        painter: leafCard
            ? PaperLeaf(m)
            : ClassicScene(style.design.art!, m, rtl, long: square),
        child: Padding(
          padding: EdgeInsets.fromLTRB(inset, top, inset, bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              date(),
              if (format.autoHeight)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 22),
                  child: SizedBox(height: postHeight, child: register),
                )
              else if (format == ShareFormat.post)
                Expanded(
                  child: Center(
                    child: SizedBox(height: postHeight, child: register),
                  ),
                )
              else
                Expanded(child: register),
              if (leafCard)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(child: foot),
                    const SizedBox(width: 6),
                    logo,
                  ],
                )
              else ...[
                foot,
                SizedBox(height: square ? 3 : 7),
                logo,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class FridayFlower extends CustomPainter {
  FridayFlower(this.m, this.red);
  final Palette m;
  final bool red;
  @override
  void paint(Canvas c, Size s) {
    final o = s.center(Offset.zero);
    for (int i = 0; i < 5; i++) {
      c.drawCircle(
        polar(o, 3, 2 * pi * i / 5 - pi / 2),
        2.2,
        fill(red ? m.blush : m.gold),
      );
    }
    c.drawCircle(o, 1.35, fill(red ? m.gold : m.light));
  }

  @override
  bool shouldRepaint(FridayFlower old) => old.m != m || old.red != red;
}

class PaperLeaf extends CustomPainter {
  PaperLeaf(this.m);
  final Palette m;
  @override
  void paint(Canvas c, Size s) {
    final area = Offset.zero & s;
    c.drawRect(area, grad(area, [m.edge, m.base, m.base, m.edge]));
    haze(c, const Offset(138, 28), 262, 218, m.light, m.dark ? .045 : .49);
    for (final dy in [13.0, s.height - 13]) {
      c.drawLine(Offset(27, dy), Offset(333, dy), stroke(m.gold.at(.8), .7));
      c.drawLine(
        Offset(27, dy + 2),
        Offset(333, dy + 2),
        stroke(m.gold.at(.58), .36),
      );
    }
  }

  @override
  bool shouldRepaint(PaperLeaf old) => old.m != m;
}
