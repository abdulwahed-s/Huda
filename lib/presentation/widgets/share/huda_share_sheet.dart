import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/layout/adaptive_layout.dart';
import 'package:huda/core/layout/fold.dart';
import 'package:huda/core/layout/tabletop_split.dart';
import 'package:huda/core/layout/window_class.dart';
import 'package:huda/core/services/share_font_service.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_lantern_border.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/core/utils/platform_utils.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/cards/envelope.dart';
import 'package:huda/presentation/widgets/design/huda_app_bars.dart';
import 'package:huda/presentation/widgets/design/huda_lamp.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/design/huda_sheet.dart';
import 'package:huda/presentation/widgets/design/huda_states.dart';
import 'package:huda/presentation/widgets/design/huda_surfaces.dart';
import 'package:huda/presentation/widgets/design/huda_toast.dart';
import 'package:huda/presentation/widgets/share/page_actions.dart';
import 'package:huda/presentation/widgets/share/share_format_picker.dart';
import 'package:huda/presentation/widgets/share/share_image_capture.dart';
import 'package:huda/presentation/widgets/share/share_image_saver.dart';
import 'package:huda/presentation/widgets/share/share_names.dart';
import 'package:huda/presentation/widgets/share/share_pagination.dart';
import 'package:huda/presentation/widgets/share/share_series.dart';
import 'package:huda/presentation/widgets/share/share_style.dart';
import 'package:huda/presentation/widgets/share/styles/catalogue.dart';
import 'package:huda/presentation/widgets/share/styles/mushaf_style.dart';
import 'package:huda/presentation/widgets/share/styles/print_style.dart';
import 'package:huda/presentation/widgets/share/styles/style_picker.dart';

part 'share_studio.dart';

/// Opens the share sheet for [content] drawn in [style].
Future<void> showHudaShareSheet({
  required BuildContext context,
  required String title,
  required ShareContent content,
  required ShareStyle style,
  required String fileName,
  required String imageText,
  required VoidCallback onShareText,
  FutureOr<void> Function()? onCopyText,
}) => showQuickShareSheet(
  context: context,
  title: title,
  builder: (_) => HudaShareSheetBody(
    captureContext: context,
    content: content,
    style: style,
    fileName: fileName,
    imageText: imageText,
    previewLabel: title,
    onShareText: onShareText,
    onCopyText: onCopyText,
  ),
);

/// The share sheet: a format picker, a preview of the image series, and
/// share image, share text, copy text and save.
///
/// The body owns a [ShareSeries]: it lays out and renders the chosen format
/// ahead while the sheet opens, keeps every page per format, and drops
/// them when [content] changes (an option was ticked). The format is
/// remembered per content kind.
class HudaShareSheetBody extends StatefulWidget {
  const HudaShareSheetBody({
    super.key,
    required this.captureContext,
    required this.content,
    required this.style,
    required this.fileName,
    required this.imageText,
    required this.onShareText,
    this.imageSubject,
    this.previewLabel,
    this.controls,
    this.toggle,
    this.rangeControls,
    this.validatingRange = false,
    this.onCopyText,
    this.canSave = true,
    this.catalogue = false,
    this.fontService,
    this.studio,
    this.onDelivered,
    this.names,
  });

  /// The screen under the sheet: images render in its overlay and themes,
  /// and failure toasts show on it.
  final BuildContext captureContext;
  final ShareContent content;
  final ShareStyle style;
  final bool catalogue;
  final ShareFontService? fontService;

  /// What a card adds: its wordings and its arrival.
  final ShareStudio? studio;

  /// After an image was shared (the share sheet closed without being
  /// dismissed) or saved.
  final VoidCallback? onDelivered;

  /// The names as typed (null when not set), shared with a video made
  /// from the same sheet: either side's change shows on both.
  final ValueNotifier<(String?, String?)>? names;

  /// The file name without extension; a series adds `-1of3`.
  final String fileName;

  /// The text that travels with the shared images.
  final String imageText;
  final String? imageSubject;
  final String? previewLabel;
  final VoidCallback onShareText;

  /// Options (include translation, include tafsir…).
  final Widget? controls;

  /// One option that switches on its own, shown as a chip.
  final ShareToggle? toggle;
  final bool validatingRange;
  final Widget Function(ShareStyle, ShareFormat, bool)? rangeControls;

  final FutureOr<void> Function()? onCopyText;
  final bool canSave;

  @override
  State<HudaShareSheetBody> createState() => _HudaShareSheetBodyState();
}

class _HudaShareSheetBodyState extends State<HudaShareSheetBody>
    with PageActions<HudaShareSheetBody> {
  @override
  bool get canStartPage => !_exporting && !_copying && !widget.validatingRange &&
      _pages.currentState?.scrolling != true &&
      !_downloading &&
      !_series.failed(_format) && _series.layoutOf(_format)?.tooLong == false;

  @override
  Future<Uint8List> preparePage() {
    _renderFailed = false;
    _copiedTimer?.cancel();
    _copied = _copyFailed = false;
    return _series.page(_format, _page);
  }

  @override
  String get pageDescription {
    final l = AppLocalizations.of(context)!;
    final count = _series.layoutOf(_format)!.count;
    return [
      if (count > 1) context.hudaFormat.localize(l.sharePageOf(_page + 1, count)),
      ShareFormatPicker.label(l, _format),
    ].join(' · ');
  }

  @override
  Color get pageGround {
    final scheme = Theme.of(context).colorScheme;
    return switch (_series.style) {
      PrintStyle(:final mood) || MushafStyle(:final mood) ||
      LanternAiStyle(:final mood) => mood.base,
      _ => scheme.brightness == Brightness.dark
          ? scheme.surfaceContainerLow : scheme.surfaceContainerLowest,
    };
  }

  String? _language;
  late ShareSeries _series;
  late ShareStyle _choice;
  final _pending = <ShareFont>{};
  final _failedFonts = <ShareFont>{};
  Set<ShareFont> _needed = const {};
  int _renderRevision = 0;
  final _namesKey = GlobalKey();
  String? _sender, _recipient;

  /// The names as typed, for a names sheet opened again.
  String? _fromName, _toName;

  /// Ticks after each build, so a choice sheet over the body follows it.
  final _changes = ValueNotifier<int>(0);

  void _namesChanged(String? from, String? to) {
    if (_exporting || widget.validatingRange) return;
    _fromName = from;
    _toName = to;
    widget.names?.value = (from, to);
    final l = AppLocalizations.of(context)!;
    final sender = from == null ? null : l.cardsFrom(from);
    final recipient = to == null ? null : l.cardsTo(to);
    if (_sender == sender && _recipient == recipient) return;
    setState(() {
      _sender = sender;
      _recipient = recipient;
      _renderRevision++;
      _newSeries();
    });
  }

  Brightness? _brightness;
  ShareFontService get _fonts => widget.fontService ?? ShareFontService.instance;
  bool get _downloading => _needed.any(_pending.contains);

  ShareStyle _resolve(ShareStyle choice) => choice is MushafStyle
      ? MushafStyle(choice.mood, kufi: _fonts.ready(ShareFont.kufi), sender: _sender)
      : choice is PrintStyle
      ? PrintStyle(
          choice.design,
          choice.mood,
          pattern: choice.pattern,
          loaded: ShareFont.values.where(_fonts.ready).toSet(),
          sender: _sender,
          recipient: _recipient,
        )
      : choice;

  /// Where the images render and failures show: the screen under the
  /// sheet while it can (mounted, under an overlay). A caller that passed a
  /// context that can't (a navigator's own, a dialog that closed) gets the
  /// sheet's, so the card still renders.
  BuildContext get _capture {
    final screen = widget.captureContext;
    if (screen.mounted && Overlay.maybeOf(screen) != null) return screen;
    return context;
  }

  late BuildContext _seriesContext;

  /// The series renders with its context; if that one left the tree, start
  /// again with one that can.
  void _keepSeriesContext() {
    if (_seriesContext.mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _seriesContext.mounted) return;
      setState(() {
        _renderRevision++;
        _newSeries();
      });
    });
  }

  void _newSeries({bool initial = false}) {
    if (!initial) {
      _series.dispose();
      _saved = null;
      _resetPages();
    }
    _seriesContext = _capture;
    _series = ShareSeries(
      context: _seriesContext,
      style: _resolve(_choice),
      content: widget.content,
    )..addListener(_changed);
    _renderAhead(Duration(milliseconds: initial ? 450 : 60));
  }

  void _requestFonts() {
    if (!widget.catalogue) return;
    _needed = ShareCatalogue.fonts(
      _choice,
      widget.content,
      Localizations.localeOf(context).languageCode,
    );
    for (final font in _needed) {
      if (_fonts.ready(font) || _failedFonts.contains(font)) continue;
      if (_pending.add(font)) unawaited(_load(font));
    }
  }

  Future<void> _load(ShareFont font) async {
    try {
      await _fonts.ensure(font);
    } catch (_) {
      _failedFonts.add(font);
    }
    if (!mounted) return;
    setState(() {
      _pending.remove(font);
      if (_fonts.ready(font)) {
        _renderRevision++;
        if (_needed.contains(font)) _newSeries();
      }
    });
  }

  void _pick(ShareStyle choice) {
    if (_exporting) return;
    setState(() {
      _choice = choice;
      _requestFonts();
      _newSeries();
    });
    unawaited(ShareStyleMemory.write(widget.content.kind, choice, cardId: _card?.cardId));
  }

  CardShareContent? get _card => switch (widget.content) {
    CardShareContent card => card,
    _ => null,
  };

  late ShareFormat _format;
  bool _generating = false;
  (int, int)? _progress;
  bool _stopping = false;

  Widget _exportProgress(AppLocalizations l) {
    final (done, total) = _progress!;
    final current = math.min(done + 1, total);
    return Row(
      children: [
        Expanded(
          child: Text(
            context.hudaFormat.localize(
              _saving
                  ? l.videoSaving(current, total)
                  : l.sharePreparingImage(current, total),
            ),
          ),
        ),
        OutlinedButton(
          key: const ValueKey('share_stop'),
          onPressed: _stopping ? null : () => setState(() => _stopping = true),
          child: Text(l.stop),
        ),
      ],
    );
  }

  bool _copied = false;
  bool _copying = false;
  bool _renderFailed = false;
  bool _copyFailed = false;
  bool _saving = false;
  ShareSeriesSaveResult? _saved;
  Timer? _copiedTimer;
  Timer? _ahead;
  int _page = 0;
  var _pages = GlobalKey<_PreviewPagesState>();
  bool get _exporting => _saving || _generating || pageBusy;
  final _failureKey = GlobalKey();

  static const _loadingHold = Duration(milliseconds: 900);

  @override
  void initState() {
    super.initState();
    _format = ShareFormatMemory.read(widget.content.kind,
        cardId: _card?.cardId, initial: _card?.paired == true ? ShareFormat.card : null);
    _choice = widget.catalogue
        ? ShareCatalogue.read(widget.content, seed: _card == null ? null : widget.style)
        : widget.style;
    _newSeries(initial: true);
    widget.names?.addListener(_namesFromVideo);
    final shared = widget.names?.value;
    if (shared != null && (shared.$1 != null || shared.$2 != null)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _namesFromVideo());
    } else if (widget.content is CardShareContent) {
      // A card is signed with the saved name from the start; the names
      // sheet only opens to change it.
      ShareSender.read().then((name) {
        if (!mounted || name == null || name.isEmpty || _fromName != null) {
          return;
        }
        _namesChanged(name, _toName);
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final brightness = Theme.of(context).brightness;
    final language = Localizations.localeOf(context).toString();
    if ((_language != null && _language != language) ||
        (_brightness != null &&
        _brightness != brightness &&
        widget.content.kind == ShareContentKind.hudaAi)) {
      _renderRevision++;
      _newSeries();
    }
    _language = language;
    _brightness = brightness;
    _requestFonts();
  }

  @override
  void didUpdateWidget(HudaShareSheetBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.validatingRange != oldWidget.validatingRange) clearPageFeedback();
    if (oldWidget.content.cacheKey != widget.content.cacheKey) {
      _copiedTimer?.cancel();
      _copied = false;
      _copyFailed = false;
      _saved = null;
      if (widget.catalogue) {
        final lostPack = _choice is MushafStyle &&
            oldWidget.content is QuranShareContent &&
            widget.content is QuranShareContent &&
            (oldWidget.content as QuranShareContent).crops !=
                (widget.content as QuranShareContent).crops;
        if (lostPack || !_choice.fits(widget.content)) {
          _choice = _choice is MushafStyle
              ? ShareCatalogue.fallback(ShareContentKind.quran)
              : ShareCatalogue.read(widget.content);
          _format = ShareFormatMemory.read(widget.content.kind);
        }
        _requestFonts();
        _newSeries();
        return;
      }
      _series.update(widget.content);
      _resetPages();
      _renderAhead();
    }
  }

  /// Names typed in the video studio of the same sheet.
  void _namesFromVideo() {
    final names = widget.names?.value;
    if (!mounted || names == null) return;
    if (names.$1 == _fromName && names.$2 == _toName) return;
    _namesChanged(names.$1, names.$2);
  }

  @override
  void dispose() {
    widget.names?.removeListener(_namesFromVideo);
    _changes.dispose();
    _copiedTimer?.cancel();
    _ahead?.cancel();
    _series
      ..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    if (_card != null && !_exporting && _format != ShareFormat.card &&
        _series.countOf(_format)?.tooLong == true) {
      _select(ShareFormat.card, remember: false);
      return;
    }
    setState(() {});
  }

  void _resetPages() {
    clearPageFeedback();
    _renderFailed = false;
    _page = 0;
    _pages = GlobalKey<_PreviewPagesState>();
  }

  /// Lays out the chosen format first (the preview), then renders its
  /// pages one per frame, then counts the other formats.
  void _renderAhead([Duration delay = const Duration(milliseconds: 300)]) {
    _ahead?.cancel();
    _ahead = Timer(delay, () async {
      final format = _format;
      final owner = _series;
      final key = widget.content.cacheKey;
      bool current() =>
          mounted &&
          owner == _series &&
          _format == format &&
          widget.content.cacheKey == key;
      try {
        final series = await _series.layout(format);
        if (!current()) return;
        // A series too long for this format has no images to render, but
        // the other formats are still counted, so the picker shows where
        // it does fit. A long series (a whole surah) renders only the page
        // on show ahead; sharing and saving stream the rest.
        final first = _page;
        final ahead = series.count <= owner.pngWindow ? series.count : 1;
        for (var i = 0; !series.tooLong && i < ahead; i++) {
          if (!current()) return;
          try {
            await owner.page(format, (first + i) % series.count);
          } catch (_) {
            if (current() && !pageBusy) setState(() => _renderFailed = true);
            break;
          }
        }
        for (final other in ShareFormat.values) {
          if (!current()) return;
          await _series.layout(other, countOnly: true);
        }
      } catch (_) {
        // The series shows the failure; nothing to do here.
      }
    });
  }

  void _select(ShareFormat format, {bool remember = true}) {
    if (_exporting) return;
    setState(() {
      _format = format;
      _saved = null;
      _resetPages();
    });
    _series.keepPngsOf(format);
    if (remember) {
      unawaited(ShareFormatMemory.write(widget.content.kind, format, cardId: _card?.cardId));
    }
    _series.layout(format).ignore();
    _renderAhead();
  }

  Future<void> _copy() async {
    final copy = widget.onCopyText;
    if (copy == null || _copying || pageBusy) return;
    final key = widget.content.cacheKey;
    _copiedTimer?.cancel();
    setState(() {
      clearPageFeedback();
      _copying = true;
      _copyFailed = _copied = false;
    });
    var success = false;
    try {
      await copy();
      success = true;
    } catch (_) {
      // A failed clipboard write can be retried from the sheet.
    }
    if (!mounted) return;
    setState(() {
      _copying = false;
      if (widget.content.cacheKey == key) {
        _copied = success;
        _copyFailed = !success;
      }
    });
    if (!_copied) return;
    _copiedTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  void _retryFonts() => setState(() {
    _failedFonts.removeAll(_needed);
    _requestFonts();
  });

  void _retryRender() {
    setState(() => _renderFailed = false);
    _series.retry(_format);
    _series.layout(_format).ignore();
    _renderAhead(Duration.zero);
  }

  void _onProgress(int done, int total) {
    if (mounted && total > 1) setState(() => _progress = (done, total));
  }

  /// Saves the series. A tap before measuring finishes waits for it; an
  /// option changed meanwhile saves the new content; too long for this
  /// format shows that state, never a failure.
  Future<void> _save() async {
    if (_exporting || _downloading) return;
    setState(() {
      _saving = true;
      _saved = null;
      _progress = null;
      _stopping = false;
    });
    ShareSeriesSaveResult? saved;
    try {
      for (var attempt = 0; attempt < 3 && mounted; attempt++) {
        if (_downloading) return;
        try {
          saved = await _series.save(
            _format,
            fileName: widget.fileName,
            onProgress: _onProgress,
            cancelled: () => !mounted || _stopping,
          );
          break;
        } on ShareSeriesCancelled {
          return;
        } on ShareSeriesStale {
          saved = null; // The content changed: save the current one.
        } on ShareSeriesTooLong {
          saved = null; // The preview shows the too-long note.
          break;
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
          _progress = null;
          _saved = saved;
        });
        if (saved?.result == ShareImageSaveResult.saved) {
          HudaHaptics.light(context);
          widget.onDelivered?.call();
        } else if (saved != null) {
          _revealFailure();
        }
      }
    }
  }

  void _revealFailure() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final failure = _failureKey.currentContext;
      if (!mounted || failure == null || !failure.mounted) return;
      final position = Scrollable.maybeOf(failure)?.position;
      if (position == null) return;
      final motion = context.tokens.motion;
      final duration = motion.of(context, motion.medium);
      if (duration == Duration.zero) {
        position.jumpTo(position.maxScrollExtent);
      } else {
        position.animateTo(
          position.maxScrollExtent,
          duration: duration,
          curve: motion.standard,
        );
      }
    });
  }

  Future<void> _shareImage() async {
    if (_exporting || _downloading) return;
    final shown = Stopwatch()..start();
    final l10n = AppLocalizations.of(context)!;
    final screen = _capture;
    void failed(Object _) {
      if (screen.mounted) {
        showHudaToast(
          screen,
          message: l10n.failedToShareImage,
          kind: HudaToastKind.failed,
        );
      }
    }

    setState(() {
      _generating = true;
      _progress = null;
      _stopping = false;
    });
    try {
      // A tap before measuring finishes waits for it; an option changed
      // meanwhile shares the new content; too long for this format shows
      // that state (the preview's note), never a failure.
      // Written to files page by page, so a long series (a whole surah)
      // never sits in memory.
      List<String>? files;
      for (var attempt = 0; attempt < 3 && files == null; attempt++) {
        if (!mounted || _downloading) return;
        try {
          files = await _series.files(
            _format,
            fileName: widget.fileName,
            onProgress: _onProgress,
            cancelled: () => !mounted || _stopping,
          );
        } on ShareSeriesCancelled {
          return;
        } on ShareSeriesStale {
          continue;
        } on ShareSeriesTooLong {
          return;
        } catch (error) {
          failed(error);
          return;
        }
      }
      if (files == null) return;
      if (!screen.mounted) return;
      final delivered = widget.onDelivered;
      unawaited(
        ShareImageCapture.shareFiles(
          context: screen,
          paths: files,
          text: widget.imageText,
          subject: widget.imageSubject,
        ).then((sent) {
          if (sent) delivered?.call();
        }, onError: failed),
      );
      final rest = _loadingHold - shown.elapsed;
      if (rest > Duration.zero) await Future<void>.delayed(rest);
    } finally {
      if (mounted) {
        setState(() {
          _generating = false;
          _progress = null;
        });
      }
    }
  }

  ShareFormatPicker _formats(bool pending) => ShareFormatPicker(
    value: _format,
    onChanged: _exporting || pending ? null : _select,
    counts: {
      for (final f in ShareFormat.values)
        // A card is one page; only a rare second one is worth a number.
        if (_series.countOf(f) case final s?
            when !s.tooLong && (_card == null || s.count > 1))
          f: s.count,
    },
    status: {
      for (final f in ShareFormat.values)
        f: switch (_series.countOf(f)) {
          null when _series.failed(f) => ShareFormatStatus.failed,
          null => ShareFormatStatus.unknown,
          final s when s.tooLong => ShareFormatStatus.tooLong,
          _ => ShareFormatStatus.ready,
        },
    },
  );

  ShareStylePicker _styles(
    AppLocalizations l10n,
    bool pending, {
    bool heading = true,
  }) => ShareStylePicker(
        heading: heading,
        captureContext: _capture,
        content: widget.content,
        selected: _choice,
        format: _format,
        resolve: _resolve,
        fontRevision: _renderRevision,
        onChanged: _exporting || pending ? null : _pick,
        notice: _downloading
            ? l10n.shareFontsDownloading
            : _needed.any(_failedFonts.contains)
            ? l10n.shareFontsFailed
            : null,
      );

  String _busyLabel(AppLocalizations l10n) {
    final progress = _progress;
    if (progress == null) return l10n.generatingImage;
    return context.hudaFormat.localize(
      l10n.sharePreparingImage(
        math.min(progress.$1 + 1, progress.$2),
        progress.$2,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    _keepSeriesContext();
    if (widget.studio != null || widget.catalogue) {
      return _studioBody(context, widget.studio ?? const ShareStudio());
    }
    final l10n = AppLocalizations.of(context)!;
    final space = context.tokens.space;
    final window = MediaQuery.sizeOf(context);
    final canShareImage = !linux;
    final series = _series.layoutOf(_format);
    final tooLong = series?.tooLong ?? false;
    final count = series == null || tooLong ? 1 : series.count;
    final format = context.hudaFormat;
    final pending = widget.validatingRange;
    final saved = _saved?.result == ShareImageSaveResult.saved;
    final actions = [
      if (_needed.any(_failedFonts.contains))
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(
            onPressed: _exporting ? null : _retryFonts,
            child: Text(l10n.retry),
          ),
        ),
      if (_progress != null) _exportProgress(l10n),
      if (canShareImage) ...[
        HudaShareOption(
          key: const ValueKey('share_image'),
          icon: count > 1 ? Icons.collections_outlined : Icons.image_outlined,
          label: _generating
              ? _busyLabel(l10n)
              : count > 1
              ? format.localize(l10n.shareAsImages(count))
              : l10n.shareAsImage,
          lit: true,
          busy: _generating,
          onTap: pending || tooLong || _downloading || _exporting ? null : _shareImage,
        ),
      ],
      ...pageActions(
        copyLabel: count > 1
            ? l10n.shareCopyPage(format.number(_page + 1)) : l10n.shareCopyImage,
        save: !widget.canSave ? null : (compact) => HudaShareOption(
          key: const ValueKey('share_save'),
          icon: saved ? Icons.check_rounded : Icons.download_rounded,
          label: _saving
              ? _busyLabel(l10n)
              : saved
              ? (PlatformUtils.isDesktop
                    ? l10n.shareImageSavedDownloads
                    : l10n.shareImageSaved)
              : count > 1
              ? format.localize(l10n.shareSaveImages(count))
              : l10n.shareSaveImage,
          busy: _saving,
          compact: compact,
          onTap: pending || tooLong || _downloading || _exporting ? null : _save,
        ),
        text: [
          actionPair([
            (compact) => HudaShareOption(
              icon: Icons.notes_rounded,
              label: l10n.shareAsText,
              compact: compact,
              onTap: pending ? null : widget.onShareText,
            ),
            if (widget.onCopyText != null)
              (compact) => HudaShareOption(
                icon: _copied ? Icons.check_rounded : Icons.copy_rounded,
                label: _copied ? l10n.copiedToClipboard : l10n.copyText,
                compact: compact,
                onTap: pending || _copying || pageBusy ? null : _copy,
              ),
          ]),
        ],
      ),
    ];
    final banners = <Widget>[
      if (_copyFailed)
        HudaStatusBanner(
          status: HudaStatus.failed,
          message: l10n.shareCopyFailed,
          onRetry: pageBusy || pending ? null : _copy,
        ),
      if (_series.failed(_format) || _renderFailed)
        HudaStatusBanner(
          key: const ValueKey('share_prepare_failed'),
          status: HudaStatus.failed,
          message: l10n.sharePrepareFailed,
          onRetry: _exporting ? null : _retryRender,
        ),
      if (_saved case final saved?
          when saved.result != ShareImageSaveResult.saved)
        HudaStatusBanner(
          key: _failureKey,
          status: HudaStatus.failed,
          message: saved.partial
              ? format.localize(l10n.shareSavePartial(saved.saved, saved.total))
              : saved.result == ShareImageSaveResult.unavailable
              ? l10n.shareSaveUnavailable
              : l10n.shareSaveFailed,
        ),
    ];
    final formats = _formats(pending);
    final choices = widget.catalogue
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              formats,
              SizedBox(height: space.sm),
              _styles(l10n, pending),
              if (widget.content is CardShareContent ||
                  widget.content is QuranShareContent ||
                  widget.content is AthkarShareContent ||
                  widget.content is HadithShareContent)
                ShareNames(
                  key: _namesKey,
                  allowRecipient: widget.content is CardShareContent,
                  enabled: !_exporting && !pending,
                  onChanged: _namesChanged,
                ),
            ],
          )
        : formats;
    final picker = Opacity(opacity: _exporting ? 0.6 : 1, child: choices);
    final options = widget.rangeControls?.call(_series.style, _format, _exporting)
        ?? widget.controls;
    final controls = options == null
        ? null
        : ExcludeFocus(
            excluding: _exporting,
            child: AbsorbPointer(
              absorbing: _exporting,
              child: Opacity(
                opacity: _exporting ? 0.42 : 1,
                child: options,
              ),
            ),
          );

    List<Widget> after() => [
      for (final banner in banners) ...[SizedBox(height: space.sm), banner],
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final side =
            constraints.maxWidth >= 600 ||
            (constraints.maxWidth >= 420 && window.height < 600);
        var previewHeight =
            (window.height * (side ? 0.62 : (window.height < 700 ? 0.24 : 0.3)))
                .clamp(160.0, 560.0)
                .clamp(0.0, (window.height - 220).clamp(160.0, 560.0));
        if (widget.catalogue && !side) {
          previewHeight = (window.height * 0.22).clamp(140.0, 300.0);
          if (widget.rangeControls != null) {
            previewHeight = (window.height * 0.17).clamp(140.0, 210.0);
          }
        }
        final column = SideChrome.sideOf(context);
        final besideOptions =
            column != null &&
            !side &&
            controls != null &&
            MediaQuery.textScalerOf(context).scale(1) <= 1.3;
        if (column != null && !side) {
          final room = window.height - SideChrome.freeTop(context, column);
          previewHeight = besideOptions
              ? math.min(previewHeight, 150.0)
              : math.min(previewHeight, math.max(140.0, room - 400));
        }
        final preview = _preview(context, previewHeight);
        if (side) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(
                flex: window.height < 600 ? 2 : 3,
                child: Center(child: preview),
              ),
              SizedBox(width: space.xl),
              Expanded(
                flex: window.height < 600 || widget.catalogue ? 3 : 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    picker,
                    SizedBox(height: space.lg),
                    if (controls != null) ...[
                      controls,
                      SizedBox(height: space.lg),
                    ],
                    ...actions,
                    ...after(),
                  ],
                ),
              ),
            ],
          );
        }
        if (besideOptions) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, row) => Row(
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: row.maxWidth * 0.4),
                      child: preview,
                    ),
                    SizedBox(width: space.md),
                    Expanded(child: controls),
                  ],
                ),
              ),
              SizedBox(height: space.lg),
              picker,
              SizedBox(height: space.lg),
              ...actions,
              ...after(),
            ],
          );
        }
        final gap = widget.rangeControls == null ? space.lg : space.sm;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: preview),
            SizedBox(height: gap),
            picker,
            SizedBox(height: gap),
            if (controls != null) ...[controls, SizedBox(height: gap)],
            ...actions,
            ...after(),
          ],
        );
      },
    );
  }

  /// The series preview: the pages at the format's aspect, swipeable, with
  /// a page indicator; a quiet panel while measuring, when the content is
  /// too long, or after a failure. A card's [frame] goes around its page
  /// and stays while the page changes.
  Widget _preview(
    BuildContext context,
    double maxHeight, {
    Widget Function(Size size, Widget page, double under)? frame,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final tokens = context.tokens;
    final motion = tokens.motion;
    final change = motion.of(context, motion.medium);
    final series = _series.layoutOf(_format);
    final failed = _series.failed(_format);
    final pageHeight =
        series?.pageHeight ??
        (_format.autoHeight ? _format.height * 0.75 : _format.height);
    return LayoutBuilder(
      builder: (context, room) {
        final count = series == null || series.tooLong ? 0 : series.count;
        final indicator = count > 1 ? 48.0 : 0.0;
        var height = math.max(120.0, maxHeight - indicator);
        var width = height * ShareFormat.width / pageHeight;
        if (width > room.maxWidth) {
          width = room.maxWidth;
          height = width * pageHeight / ShareFormat.width;
        }
        final Widget body;
        final Object stateKey;
        if (failed) {
          stateKey = ('failed', _format);
          body = _PreviewPanel(message: l10n.sharePrepareFailed);
        } else if (series == null) {
          stateKey = ('measuring', _format);
          body = _PreviewPanel(message: l10n.sharePreparingPages, busy: true);
        } else if (series.tooLong) {
          stateKey = ('long', _format);
          final cardTooLong = _series.countOf(ShareFormat.card)?.tooLong;
          body = _PreviewPanel(
            key: const ValueKey('share_too_long'),
            message: _format == ShareFormat.card || cardTooLong == true
                ? l10n.shareTooLongText
                : l10n.shareTooLongTryCard,
            icon: Icons.notes_rounded,
          );
        } else {
          final style = _series.style;
          final content = widget.content;
          final owner = _pages;
          stateKey = owner;
          body = _PreviewPages(
            key: owner,
            locked: _exporting,
            initialPage: _page,
            itemCount: series.count,
            onScrollChanged: () {
              if (mounted && owner == _pages) setState(() {});
            },
            onPageChanged: (page) {
              if (mounted && owner == _pages && page != _page) {
                setState(() {
                  clearPageFeedback();
                  _page = page;
                });
              }
            },
            itemBuilder: (context, index) => IgnorePointer(
              child: RepaintBoundary(
                child: FittedBox(
                  child: series.page(style, content, index),
                ),
              ),
            ),
          );
        }
        final framed = frame != null && !failed && series?.tooLong != true;
        final page = ClipRRect(
          key: framed ? ValueKey(stateKey) : null,
          borderRadius: BorderRadius.circular(tokens.radius.sm),
          child: body,
        );
        final box = SizedBox(
          key: ValueKey(framed ? 'framed' : stateKey),
          width: width,
          height: height,
          child: framed ? frame(Size(width, height), page, indicator) : page,
        );
        return Semantics(
          label: [
            ?widget.previewLabel,
            if (count > 1)
              context.hudaFormat.localize(l10n.sharePageOf(_page + 1, count)),
          ].join(', '),
          image: true,
          child: _EaseSize(
            duration: change,
            curve: motion.standard,
            // A card's envelope is wider than its page.
            clip: frame == null ? Clip.hardEdge : Clip.none,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedSwitcher(
                  duration: change,
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.center,
                    children: [
                      for (final old in previous)
                        Positioned.fill(
                          child: OverflowBox(
                            maxWidth: room.maxWidth,
                            maxHeight: maxHeight,
                            child: old,
                          ),
                        ),
                      ?current,
                    ],
                  ),
                  child: box,
                ),
                if (count > 1) _pager(context, count),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _pager(BuildContext context, int count) {
    final l10n = AppLocalizations.of(context)!;
    final f = context.hudaFormat;
    final theme = Theme.of(context);
    final motion = context.tokens.motion;
    void go(int page) {
      if (_exporting) return;
      final controller = _pages.currentState?.controller;
      if (controller == null || !controller.hasClients) return;
      final duration = motion.of(context, motion.medium);
      if (duration == Duration.zero) {
        controller.jumpToPage(page);
      } else {
        controller.animateToPage(page, duration: duration, curve: motion.standard);
      }
    }

    return SizedBox(
      height: 48,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: l10n.previous,
            onPressed: !_exporting && _page > 0 ? () => go(_page - 1) : null,
            icon: Icon(
              Icons.chevron_left_rounded,
              semanticLabel: l10n.previous,
            ),
          ),
          ExcludeSemantics(
            child: Text(
              '${f.number(_page + 1)} / ${f.number(count)}',
              key: const ValueKey('share_preview_page'),
              style: f.style(
                theme.textTheme.labelLarge!.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: l10n.next,
            onPressed: !_exporting && _page < count - 1 ? () => go(_page + 1) : null,
            icon: Icon(Icons.chevron_right_rounded, semanticLabel: l10n.next),
          ),
        ],
      ),
    );
  }
}

// AnimatedSwitcher keeps the outgoing view alive until its fade finishes.
// Its controller must live exactly as long as that view.
class _PreviewPages extends StatefulWidget {
  const _PreviewPages({
    required super.key,
    required this.locked,
    required this.initialPage,
    required this.itemCount,
    required this.itemBuilder,
    required this.onPageChanged,
    required this.onScrollChanged,
  });

  final bool locked;
  final int initialPage;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final ValueChanged<int> onPageChanged;
  final VoidCallback onScrollChanged;

  @override
  State<_PreviewPages> createState() => _PreviewPagesState();
}

class _PreviewPagesState extends State<_PreviewPages> {
  late final controller = PageController(
    initialPage: widget.initialPage,
    keepPage: false,
    onAttach: (p) => p.isScrollingNotifier.addListener(_scrollChanged),
    onDetach: (p) => p.isScrollingNotifier.removeListener(_scrollChanged),
  );

  // Check synchronously on tap too, before the disabled actions rebuild.
  bool get scrolling => controller.hasClients && controller.position.isScrollingNotifier.value;

  void _scrollChanged() => widget.onScrollChanged();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PageView.builder(
    controller: controller,
    physics: widget.locked ? const NeverScrollableScrollPhysics() : null,
    itemCount: widget.itemCount,
    onPageChanged: widget.onPageChanged,
    itemBuilder: widget.itemBuilder,
  );
}

/// The preview's quiet panel: measuring (a lamp), too long, or failed.
class _PreviewPanel extends StatelessWidget {
  const _PreviewPanel({
    super.key,
    required this.message,
    this.busy = false,
    this.icon,
  });

  final String message;
  final bool busy;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = context.tokens;
    final icon = this.icon;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(tokens.radius.sm),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: EdgeInsets.all(tokens.space.md),
        child: Center(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (busy)
                  HudaLamp(
                    size: 36,
                    child: HudaLampSpinner(size: 18, color: tokens.gilt),
                  )
                else if (icon != null)
                  HudaIconMark(icon),
                SizedBox(height: tokens.space.sm),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class HudaShareOption extends StatelessWidget {
  const HudaShareOption({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.lit = false,
    this.busy = false,
    this.compact = false,
    this.disclosure = false,
    this.announce = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool lit;
  final bool busy;

  final bool compact;
  final bool disclosure;
  final bool announce;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = context.tokens;
    final shape = HudaLanternBorder(
      radius: tokens.radius.lg,
      side: lit ? BorderSide.none : BorderSide(color: scheme.outline),
      engraving: lit ? tokens.onChrome.withValues(alpha: 0.24) : null,
    );
    final fade = tokens.motion.of(context, tokens.motion.medium);
    Widget swap(Widget child, {AlignmentGeometry? alignment}) =>
        AnimatedSwitcher(
          duration: fade,
          transitionBuilder: (child, animation) {
            final half = CurvedAnimation(
              parent: animation,
              curve: Interval(0.5, 1, curve: tokens.motion.standard),
            );
            return FadeTransition(
              opacity: half,
              child: ScaleTransition(
                scale: Tween(begin: 0.85, end: 1.0).animate(half),
                child: child,
              ),
            );
          },
          layoutBuilder: (current, previous) => Stack(
            alignment: alignment ?? Alignment.center,
            children: [...previous, ?current],
          ),
          child: child,
        );
    Widget spinner() => HudaLampSpinner(
      key: const ValueKey('busy'),
      size: 18,
      color: tokens.gilt,
    );
    final accent = theme.brightness == Brightness.dark ? tokens.gilt : scheme.primary;
    final mark = lit
        ? HudaLamp(
            child: swap(busy ? spinner() : Icon(icon, key: ValueKey(icon))),
          )
        : busy ? SizedBox.square(dimension: 38, child: Center(child: spinner()))
        : disclosure ? Icon(icon, color: accent)
        : HudaIconMark(icon);
    return Semantics(
      button: true,
      enabled: onTap != null && !busy,
      onTap: busy ? null : onTap,
      liveRegion: announce,
      label: label,
      excludeSemantics: true,
      // Unavailable (a series too long for this format): quieted, so it
      // doesn't read as an action.
      child: AnimatedOpacity(
        opacity: onTap == null && !busy && !announce ? 0.42 : 1,
        duration: fade,
        child: HudaPressable(
          enabled: onTap != null && !busy,
          child: Material(
            color: lit
                ? tokens.lit
                : disclosure
                ? Color.alphaBlend(scheme.primary.withValues(alpha: 0.09), scheme.surface)
                : scheme.surface,
            shape: shape,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: busy || onTap == null ? null : onTap,
              customBorder: shape,
              splashColor: lit ? tokens.onChrome.withValues(alpha: 0.12) : null,
              highlightColor: lit
                  ? tokens.onChrome.withValues(alpha: 0.06)
                  : null,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: disclosure ? 52 : 64),
                child: compact
                    ? Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 10,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            swap(
                              busy
                                  ? SizedBox.square(
                                      key: const ValueKey('busy'),
                                      dimension: 38,
                                      child: Center(child: spinner()),
                                    )
                                  : HudaIconMark(icon, key: ValueKey(icon)),
                            ),
                            const SizedBox(height: 6),
                            swap(
                              Text(
                                label,
                                key: ValueKey(label),
                                textAlign: TextAlign.center,
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: scheme.onSurface,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : Padding(
                        padding: EdgeInsetsDirectional.fromSTEB(
                          12, disclosure ? 7 : 12, 16, disclosure ? 7 : 12,
                        ),
                        child: Row(
                          children: [
                            mark,
                            const SizedBox(width: 12),
                            Expanded(
                              child: swap(
                                Text(
                                  label,
                                  key: ValueKey(label),
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: lit
                                        ? tokens.onChrome
                                        : disclosure ? accent : scheme.onSurface,
                                  ),
                                ),
                                alignment: AlignmentDirectional.centerStart,
                              ),
                            ),
                            if (disclosure) Icon(Icons.chevron_right_rounded, color: accent),
                          ],
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EaseSize extends StatelessWidget {
  const _EaseSize({
    required this.duration,
    required this.curve,
    this.clip = Clip.hardEdge,
    required this.child,
  });

  final Duration duration;
  final Curve curve;
  final Clip clip;
  final Widget child;

  @override
  Widget build(BuildContext context) => duration == Duration.zero
      ? child
      : AnimatedSize(
          duration: duration,
          curve: curve,
          clipBehavior: clip,
          child: child,
        );
}

class HudaTickOption extends StatelessWidget {
  const HudaTickOption({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.icon,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = context.tokens;
    final motion = tokens.motion;
    final change = motion.of(context, motion.short);
    final radius = BorderRadius.circular(tokens.radius.md);
    final icon = this.icon;
    final tick = AnimatedContainer(
      duration: change,
      curve: motion.standard,
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: value ? scheme.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(tokens.radius.sm),
        border: Border.all(
          color: value ? scheme.primary : scheme.onSurfaceVariant,
          width: 2,
        ),
      ),
      child: AnimatedSwitcher(
        duration: change,
        transitionBuilder: (child, animation) =>
            ScaleTransition(scale: animation, child: child),
        child: value
            ? Icon(
                Icons.check_rounded,
                key: const ValueKey('ticked'),
                size: 18,
                color: scheme.onPrimary,
              )
            : const SizedBox.shrink(),
      ),
    );
    return Semantics(
      checked: value,
      label: label,
      excludeSemantics: true,
      child: HudaPressable(
        child: AnimatedContainer(
          duration: change,
          curve: motion.standard,
          decoration: BoxDecoration(
            color: value
                ? scheme.primary.withValues(alpha: 0.07)
                : Colors.transparent,
            borderRadius: radius,
            border: Border.all(
              color: value
                  ? scheme.primary.withValues(alpha: 0.55)
                  : scheme.outline,
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: () => onChanged(!value),
              borderRadius: radius,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: LayoutBuilder(
                  builder: (context, constraints) => Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 16, 8),
                    child: Row(
                      children: [
                        if (icon != null && constraints.maxWidth >= 240) ...[
                          Icon(
                            icon,
                            size: 20,
                            color: value
                                ? scheme.primary
                                : scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 12),
                        ] else
                          const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            label,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: scheme.onSurface,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        tick,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
