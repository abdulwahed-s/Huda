import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/services/share_font_service.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/data/models/cards/card_wording.dart';
import 'package:huda/l10n/app_localizations.dart';
import '../design/huda_motion.dart';
import '../share/share_image_capture.dart';
import '../share/share_pagination.dart';
import '../share/share_series.dart';
import '../share/share_style.dart';
import '../share/styles/print_style.dart';
import 'card_editor.dart';
import 'cards_identity.dart';
import 'envelope.dart';

typedef OpenCard = void Function(String id, {String? wording});

/// Pictures of the cards, each rendered once per card, style and language
/// and shared by every place that shows it.
abstract final class CardPrints {
  static final _done = <String, Uint8List>{};
  static final _running = <String, Future<Uint8List?>>{};
  static Future<void> _queue = Future.value();
  static const _most = 120;

  static (String key, CardShareContent card, PrintStyle style) _what(BuildContext context, String id, String? wording) {
    final options = CardWording.available(id);
    final card = cardContent(context, options.firstWhere((w) => w.id == wording, orElse: () => options.first));
    final base = cardPresentation(AppLocalizations.of(context)!, id).$2;
    final style = PrintStyle(base.design, base.mood, loaded: ShareFont.values.where(ShareFontService.instance.ready).toSet());
    return ('${card.cacheKey}/${style.id}/${style.loaded}', card, style);
  }

  /// The picture's key, and the picture when it is already there.
  static (String, Uint8List?) look(BuildContext context, String id, String? wording) {
    final (key, _, _) = _what(context, id, wording);
    return (key, _done[key]);
  }

  /// Renders it, one card at a time. Null when it could not be, or when
  /// the page that asked first has gone.
  static Future<Uint8List?> of(BuildContext context, String id, String? wording) {
    final (key, card, style) = _what(context, id, wording);
    if (_done[key] case final ready?) return Future.value(ready);
    return _running.putIfAbsent(key, () {
      final request = _queue.then<Uint8List?>((_) async {
        if (!context.mounted) return null;
        try {
          final layout = await measureShareSeries(context: context, style: style, content: card, format: id == '15' ? ShareFormat.card : ShareFormat.post);
          if (!context.mounted || layout.tooLong) return null;
          final bytes = await ShareImageCapture.capturePng(context: context, card: layout.page(style, card, 0), width: 360, pixelRatio: 1.4);
          if (_done.length >= _most) _done.remove(_done.keys.first);
          return _done[key] = bytes;
        } catch (_) {
          return null;
        }
      }).whenComplete(() {
        // A block: returning the removed future would wait for itself.
        _running.remove(key);
      });
      _queue = request.then((_) {});
      return request;
    });
  }
}

/// One card's picture at [width]. Until it is ready its place is a sheet
/// of the card's own paper, nothing written on it yet.
class CardPrint extends StatefulWidget {
  const CardPrint(this.id, {super.key, required this.width, this.wording, this.radius, this.line = true});
  final String id;
  final String? wording;
  final double width;
  final double? radius;

  /// A hairline around it, for a card lying on the page itself.
  final bool line;

  static double corner(HudaTokens t, double width) => width < 90 ? 4 : t.radius.sm;

  @override
  State<CardPrint> createState() => _CardPrintState();
}

class _CardPrintState extends State<CardPrint> {
  String? _key;
  Uint8List? _bytes;
  int _tries = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ask();
  }

  @override
  void didUpdateWidget(CardPrint old) {
    super.didUpdateWidget(old);
    _ask();
  }

  void _ask() {
    final (key, ready) = CardPrints.look(context, widget.id, widget.wording);
    if (key != _key) {
      _tries = 0;
      // Keep the old picture while a new one of the same card comes.
      if (ready != null) _bytes = ready;
    } else if (_bytes != null || _tries > 0) {
      return;
    }
    _key = key;
    _bytes = ready ?? _bytes;
    if (ready == null) _render(key);
  }

  void _render(String key) {
    _tries++;
    CardPrints.of(context, widget.id, widget.wording).then((bytes) {
      if (!mounted || key != _key) return;
      if (bytes != null) {
        setState(() => _bytes = bytes);
      } else if (_tries < 3) {
        // The page that asked first may have closed before its turn.
        _render(key);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final scheme = Theme.of(context).colorScheme;
    final mood = cardPresentation(AppLocalizations.of(context)!, widget.id).$2.mood;
    final w = widget.width, h = w * 1.25;
    final corners = BorderRadius.circular(widget.radius ?? CardPrint.corner(t, w));
    final bytes = _bytes;
    return Container(
      width: w,
      height: h,
      foregroundDecoration: BoxDecoration(
        borderRadius: corners,
        border: widget.line ? Border.all(color: scheme.outlineVariant, width: t.stroke.hairline) : null,
      ),
      child: ClipRRect(
        borderRadius: corners,
        child: HudaStateSwitcher(
          stateKey: bytes != null,
          child: bytes == null
              ? ColoredBox(
                  key: const ValueKey('placeholder'),
                  color: mood.base,
                  child: CustomPaint(size: Size(w, h), painter: _Blank(mood.gold.withValues(alpha: .22))),
                )
              : Image.memory(
                  bytes,
                  key: const ValueKey('print'),
                  width: w,
                  height: h,
                  cacheWidth: math.min(504, (w * MediaQuery.devicePixelRatioOf(context)).ceil()),
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  filterQuality: FilterQuality.medium,
                  gaplessPlayback: true,
                  excludeFromSemantics: true,
                ),
        ),
      ),
    );
  }
}

class _Blank extends CustomPainter {
  const _Blank(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(jasmine(size.center(Offset.zero), size.width * .11), Paint()..color = color);
  @override
  bool shouldRepaint(_Blank old) => old.color != color;
}

/// A card on its open envelope: how a card shows wherever it is offered.
class CardOnEnvelope extends StatelessWidget {
  const CardOnEnvelope(this.id, {super.key, required this.width, this.wording});
  final String id;
  final String? wording;
  final double width;

  static const _spread = 1.36, _drop = .10, _tilt = -.07;

  /// The space it takes, so nothing of it is cut.
  static Size room(double width) {
    final w = width * _spread, h = w * .60, a = _tilt.abs();
    final box = Size(w * math.cos(a) + h * math.sin(a), h * math.cos(a) + w * math.sin(a));
    return Size(math.max(width, box.width) + 4, width * 1.25 * (1 + _drop) + (box.height - h) / 2 + width * .04);
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return SizedBox.fromSize(
      size: room(width),
      child: Align(
        alignment: Alignment.topCenter,
        child: CustomPaint(
          painter: EnvelopeUnder(EnvelopeInk.card(context, id), spread: _spread, drop: _drop, tilt: rtl ? -_tilt : _tilt, radius: CardPrint.corner(context.tokens, width)),
          child: CardPrint(id, width: width, wording: wording, line: false),
        ),
      ),
    );
  }
}

/// A card's name is never cut; this is only a guard.
const cardNameLines = 5;

/// The room the names of [ids] need under cards [width] wide.
double cardNamesHeight(BuildContext context, Iterable<String> ids, double width) {
  final l = AppLocalizations.of(context)!;
  final p = TextPainter(
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    locale: Localizations.maybeLocaleOf(context),
    maxLines: cardNameLines,
  );
  final style = DefaultTextStyle.of(context).style.merge(Theme.of(context).textTheme.labelLarge);
  var height = 0.0;
  for (final id in ids) {
    p.text = TextSpan(text: cardPresentation(l, id).$1, style: style);
    p.layout(maxWidth: width);
    height = math.max(height, p.height);
  }
  p.dispose();
  return height;
}

/// One card to pick: its picture, then its name.
class CardTile extends StatefulWidget {
  const CardTile({super.key, required this.id, required this.width, required this.onOpen, this.style, this.named = 1});
  final String id;

  /// How far its name shows; a card on the move has none yet.
  final double named;
  final double width;
  final OpenCard onOpen;
  final TextStyle? style;
  @override
  State<CardTile> createState() => _CardTileState();
}

class _CardTileState extends State<CardTile> {
  bool _over = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final title = cardPresentation(AppLocalizations.of(context)!, widget.id).$1;
    final short = t.motion.of(context, t.motion.short);
    final corners = BorderRadius.circular(t.radius.sm);
    return Semantics(
      button: true,
      label: title,
      child: HudaPressable(
        child: InkWell(
          key: ValueKey('card-${widget.id}'),
          borderRadius: corners,
          hoverColor: Colors.transparent,
          onHover: (over) => setState(() => _over = over),
          onTap: () => widget.onOpen(widget.id),
          child: ExcludeSemantics(
            child: SizedBox(
              width: widget.width,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Under a mouse a card lifts a little off the page.
                  AnimatedSlide(
                    duration: short,
                    curve: t.motion.standard,
                    offset: Offset(0, _over ? -.012 : 0),
                    child: AnimatedContainer(
                      duration: short,
                      decoration: BoxDecoration(
                        borderRadius: corners,
                        boxShadow: [
                          if (_over) BoxShadow(color: t.chrome.withValues(alpha: .28), blurRadius: 14, offset: const Offset(0, 6)),
                        ],
                      ),
                      child: CardPrint(widget.id, width: widget.width),
                    ),
                  ),
                  SizedBox(height: t.space.xs),
                  Opacity(
                    opacity: widget.named,
                    child: Text(title, maxLines: cardNameLines, overflow: TextOverflow.ellipsis, style: widget.style ?? Theme.of(context).textTheme.labelLarge),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
