import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:huda/core/services/get_fonts.dart';
import 'package:huda/core/services/mushaf_pack_service.dart';
import 'package:huda/core/services/share_font_service.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/data/models/tafsir_model.dart' show TafsirModel;
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/share/share_pagination.dart';
import 'package:huda/presentation/widgets/share/huda_share_sheet.dart';
import 'package:huda/presentation/widgets/share/share_style.dart';
import 'package:huda/presentation/widgets/share/styles/catalogue.dart';
import 'package:share_plus/share_plus.dart';
import 'package:huda/core/services/video/video_render_jobs.dart' show VideoJob;
import 'package:huda/presentation/widgets/share/video/ui/video_job_view.dart';
import 'package:huda/presentation/widgets/share/video/ui/video_maker.dart';
import 'package:huda/presentation/widgets/share/video/ui/video_studio.dart';
import 'quran_range.dart';

Future<void> shareAyah(
  BuildContext context, {
  required int surah,
  required int ayah,
  required String text,
  List<String>? verses,
  TafsirModel? edition,
  String? selectedEdition,
  bool loading = false,
  bool printedReader = false,
  MushafPackService? readerPack,
  String? translation,
  String? tafsir,
  String? readerId,
}) {
  final l10n = AppLocalizations.of(context)!;
  final data = QuranRange.reader(
    surah, ayah, text,
    verses: verses,
    edition: edition,
    selectedEdition: selectedEdition,
    loading: loading,
    translation: translation,
    crops: printedReader && readerPack == null
        ? null : QuranRange.installed(readerPack),
  );
  return showQuickShareSheet(
    context: context,
    title: l10n.share,
    ownHead: true,
    builder: (_) => QuranShareSheet(
      title: l10n.share,
      screenContext: context,
      surah: surah,
      ayah: ayah,
      text: text,
      data: data,
      packs: readerPack != null ? [readerPack]
          : printedReader ? const [] : QuranRange.registered.toList(),
      translation: translation,
      tafsir: tafsir,
      readerId: readerId,
      translationId: selectedEdition,
    ),
  );
}

class QuranShareSheet extends StatefulWidget {
  const QuranShareSheet({
    super.key,
    required this.screenContext,
    required this.surah,
    required this.ayah,
    required this.text,
    this.data,
    this.packs = const [],
    this.fontService,
    this.translation,
    this.tafsir,
    this.readerId,
    this.translationId,
    this.title,
  });

  /// The sheet's title: with it the sheet draws its own head, with the
  /// Image | Video switch (see [ShareModes]).
  final String? title;

  final BuildContext screenContext;
  final int surah;
  final int ayah;
  final String text;
  final QuranRange? data;
  final List<MushafPackService> packs;
  final ShareFontService? fontService;
  final String? translation;
  final String? tafsir;

  /// The reciter and translation open in the reader, for videos.
  final String? readerId, translationId;

  @override
  State<QuranShareSheet> createState() => _QuranShareSheetState();
}

class _QuranShareSheetState extends State<QuranShareSheet> {
  bool _withTranslation = true;
  bool _withTafsir = false;

  late QuranRange _data = widget.data ?? QuranRange.reader(
    widget.surah, widget.ayah, widget.text, translation: widget.translation,
  );
  late int _first = widget.ayah, _last = widget.ayah;
  Timer? _trim;
  final _subscriptions = <StreamSubscription<MushafPackState>>[];

  @override
  void initState() {
    super.initState();
    for (final pack in widget.packs) {
      _subscriptions.add(pack.stateStream.listen((_) => _refreshPack()));
    }
    if (widget.packs.isNotEmpty) _refreshPack();
  }

  void _refreshPack() {
    if (!mounted) return;
    final old = _data.crops;
    final installed = widget.packs.where((p) => p.isReady);
    final ready = installed.where((p) => identical(p.layout, old?.layout)).firstOrNull
        ?? installed.firstOrNull;
    if (identical(old?.layout, ready?.layout)) return;
    _trim?.cancel();
    setState(() {
      _data = QuranRange(widget.surah, widget.ayah, _data.arabic,
          _data.translations,
          translationName: _data.translationName,
          crops: ready == null ? null : QuranRange.installed(ready));
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
  }

  void _scheduleTrim() {
    _trim?.cancel();
    if (_data.crops == null) return;
    _trim = Timer(const Duration(seconds: 1), () {
      _data.crops?.retain(widget.surah, _first, _last);
    });
  }

  @override
  void dispose() {
    _trim?.cancel();
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _data.crops?.dispose();
    super.dispose();
  }

  String? get _tafsir {
    final t = widget.tafsir?.trim();
    return _withTafsir && t != null && t.isNotEmpty ? t : null;
  }

  QuranShareContent _make(int first, int last, bool translated) => _data.content(
    context, first, last,
    translated: translated, font: getQuranFonts(), tafsir: _tafsir,
  );

  QuranShareContent get _content => _make(_first, _last, _withTranslation);
  String get _reference => _content.reference;
  String get _text => QuranRange.sharedText(_content, AppLocalizations.of(context)!);

  /// Any From–To inside the surah is taken as is: the preview counts the
  /// images per format and says so when one ayah can't fit a format.
  void _select(int a, int b, bool translation) {
    if (!_data.allows(a, b)) return;
    _trim?.cancel();
    setState(() {
      _first = a;
      _last = b;
      _withTranslation = translation;
    });
    _scheduleTrim();
  }

  /// The video studio for the chosen ayat, with the reader's translation
  /// and reciter, and every Mushaf edition (the open one first).
  Widget _video(BuildContext context, ValueChanged<VideoJob> started) {
    return VideoStudio(
      subject: QuranVideoSubject(
        surah: widget.surah,
        first: _first,
        last: _last,
        translations: _data.translations,
        translationId: widget.translationId,
        mushafs: _mushafs,
        readerId: widget.readerId,
      ),
      range: _data,
      onRange: (a, b) => _select(a, b, _withTranslation),
      fontFamily: getQuranFonts(),
      onShareText: _shareText,
      onCopyText: () => Clipboard.setData(ClipboardData(text: _text)),
      onStarted: started,
    );
  }

  late final _mushafs = [...widget.packs, ...QuranRange.registered];

  void _shareText() {
    final size = MediaQuery.sizeOf(context);
    SharePlus.instance.share(
      ShareParams(
        text: _text,
        subject: _reference,
        sharePositionOrigin: Rect.fromCenter(
          center: Offset(size.width / 2, size.height / 2),
          width: 1,
          height: 1,
        ),
      ),
    );
  }

  Widget _options(ShareStyle style, ShareFormat format, bool busy) {
    final l10n = AppLocalizations.of(context)!;
    final hasTranslation = _data.available(_first, _last);
    final hasTafsir = _first == widget.ayah && _first == _last && (widget.tafsir?.trim() ?? '').isNotEmpty;
    final options = <Widget>[
      AyahSteppers(
        data: _data,
        first: _first,
        last: _last,
        fontFamily: getQuranFonts(),
        onChange: busy ? null : (a, b) => _select(a, b, _withTranslation),
      ),
      if (hasTranslation || hasTafsir) SizedBox(height: context.tokens.space.xs),
      if (hasTranslation)
        HudaTickOption(
          key: const ValueKey('quran_share_translation'),
          label: l10n.shareIncludeTranslation,
          icon: Icons.translate_rounded,
          value: _withTranslation,
          onChanged: (value) {
            HudaHaptics.selection(context);
            _select(_first, _last, value);
          },
        ),
      if (hasTranslation && hasTafsir) SizedBox(height: context.tokens.space.xs),
      if (hasTafsir)
        HudaTickOption(
          key: const ValueKey('quran_share_tafsir'),
          label: l10n.includeTafsir,
          icon: Icons.menu_book_rounded,
          value: _withTafsir,
          onChanged: (value) {
            HudaHaptics.selection(context);
            setState(() => _withTafsir = value);
          },
        ),
    ];
    return Column(mainAxisSize: MainAxisSize.min, children: options);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final body = HudaShareSheetBody(
      captureContext: widget.screenContext,
      fontService: widget.fontService,
      content: _content,
      style: ShareCatalogue.fallback(ShareContentKind.quran),
      catalogue: true,
      fileName: 'quran_${widget.surah}_$_first${_last == _first ? '' : '-$_last'}',
      imageText: '$_reference\n\n${l10n.shareDownload}',
      previewLabel: l10n.share,
      rangeControls: _options,
      onShareText: _shareText,
      onCopyText: () => Clipboard.setData(ClipboardData(text: _text)),
    );
    final title = widget.title;
    if (title == null) return body;
    return ShareModes(
      title: title,
      image: body,
      video: canMakeVideos ? _video : null,
    );
  }
}
