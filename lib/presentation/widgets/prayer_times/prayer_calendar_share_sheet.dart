import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:hijri_plus/hijri_plus.dart' show UnsupportedCalendarDateError;
import 'package:huda/core/services/share_font_service.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/presentation/widgets/prayer_times/prayer_attention_strip.dart';
import 'package:huda/core/services/prayer_calendar_data.dart';
import 'package:huda/cubit/athan/prayer_times_cubit.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/prayer_times/prayer_calendar_exporter.dart';
import 'package:huda/presentation/widgets/prayer_times/prayer_calendar_pickers.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/presentation/widgets/design/huda_lamp.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/design/huda_sheet.dart';
import 'package:huda/presentation/widgets/design/huda_states.dart';
import 'package:huda/presentation/widgets/prayer_times/prayer_palette.dart';
import 'package:huda/presentation/widgets/share/page_actions.dart';
import 'package:huda/presentation/widgets/share/share_format_picker.dart';
import 'package:huda/presentation/widgets/share/share_pagination.dart';
import 'package:huda/presentation/widgets/share/share_series.dart';
import 'package:huda/presentation/widgets/share/share_style.dart';
import 'package:huda/presentation/widgets/share/styles/catalogue.dart';
import 'package:huda/presentation/widgets/share/styles/day_style.dart';
import 'package:huda/presentation/widgets/share/styles/style_picker.dart';
import 'package:share_plus/share_plus.dart';

String prayerCalendarCaption(
  AppLocalizations l, {
  required String location,
  required String period,
}) => '${l.prayerCalendarShareText(location, period)}\n\n${l.shareDownload}';

Future<void> showPrayerCalendarShareSheet(
  BuildContext context, {
  ShareFontService? fontService,
  DateTime? initialDate,
}) {
  return showHudaSheet<void>(
    context: context,
    title: AppLocalizations.of(context)!.prayerCalendarShare,
    builder: (_) => BlocProvider.value(
      value: context.read<PrayerTimesCubit>(),
      child: _PrayerCalendarShareSheet(
        fonts: fontService ?? ShareFontService.instance,
        initialDate: initialDate,
      ),
    ),
  );
}

class _PrayerCalendarShareSheet extends StatefulWidget {
  const _PrayerCalendarShareSheet({required this.fonts, this.initialDate});
  final ShareFontService fonts;
  final DateTime? initialDate;

  @override
  State<_PrayerCalendarShareSheet> createState() =>
      _PrayerCalendarShareSheetState();
}

class _PrayerCalendarShareSheetState extends State<_PrayerCalendarShareSheet>
    with PageActions<_PrayerCalendarShareSheet> {
  @override
  bool get canStartPage => !_busy && _day != null &&
      !_needed.any(_pending.contains) && !_needed.any(_failed.contains);

  @override
  Color get pageGround => _choice!.mood.base;

  @override
  String get pageDescription => ShareFormatPicker.label(AppLocalizations.of(context)!, _format);

  @override
  Future<Uint8List> preparePage() async {
    final result = await PrayerCalendarExporter.generate(
      context: context,
      data: _data!,
      period: PrayerCalendarPeriod.day,
      selectedDate: _selected,
      onProgress: (_, _) {},
      isCancelled: () => _cancelRequested || !mounted,
      shareFormat: _format,
      dayStyle: _resolve(_choice!),
      preparedDay: _day!,
    );
    return result.bytes;
  }

  PrayerCalendarPeriod _period = PrayerCalendarPeriod.day;
  ShareFormat _format = ShareFormatMemory.read(
    ShareContentKind.prayerCalendar,
  );
  late DateTime _selected;
  late final PrayerCalendarData? _data;
  PrayerDayContent? _day;
  int _pickerRevision = 0;
  bool _generating = false;
  bool get _busy => _generating || pageBusy;
  bool _cancelRequested = false;
  int _page = 0;
  int _pageCount = 0;
  String? _error;
  PrayerDayStyle? _choice;
  final _pending = <ShareFont>{};
  final _failed = <ShareFont>{};
  int _revision = 0;

  PrayerDayStyle _resolve(ShareStyle choice) {
    final style = choice as PrayerDayStyle;
    return PrayerDayStyle(
      style.design,
      style.mood,
      loaded: ShareFont.values.where(widget.fonts.ready).toSet(),
    );
  }

  Set<ShareFont> get _needed => _choice?.requiredFonts(
    Localizations.localeOf(context).languageCode,
  ) ?? const {};

  void _requestFonts() {
    if (_day == null) return;
    for (final font in _needed) {
      if (widget.fonts.ready(font) || _failed.contains(font)) continue;
      if (_pending.add(font)) unawaited(_load(font));
    }
  }

  Future<void> _load(ShareFont font) async {
    try {
      await widget.fonts.ensure(font);
    } catch (_) {
      _failed.add(font);
    }
    if (!mounted) return;
    setState(() {
      _pending.remove(font);
      if (widget.fonts.ready(font)) _revision++;
    });
  }

  void _pick(ShareStyle style) {
    if (_busy || _day == null) return;
    clearPageFeedback();
    setState(() => _choice = style as PrayerDayStyle);
    _requestFonts();
    unawaited(ShareStyleMemory.write(ShareContentKind.prayerCalendar, style));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _prepareDay();
  }

  void _prepareDay() {
    final previous = _day?.cacheKey;
    _day = null;
    if (_period != PrayerCalendarPeriod.day) clearPageFeedback();
    final data = _data;
    if (data == null || _period != PrayerCalendarPeriod.day) return;
    try {
      _day = PrayerCalendarExporter.dayContent(context, data, _selected);
    } on UnsupportedCalendarDateError {
      // The Gregorian picker extends beyond the Hijri table. PDF periods
      // remain selectable and do not need a day preview.
      return;
    }
    if (previous != _day!.cacheKey) clearPageFeedback();
    _choice ??= ShareCatalogue.read(_day!) as PrayerDayStyle;
    _requestFonts();
  }

  @override
  void initState() {
    super.initState();
    // Pin the verified location, time zone and adjustments through export.
    final snapshot = context.read<PrayerTimesCubit>().verifiedExportSnapshot;
    _data = snapshot == null ? null : PrayerCalendarData(snapshot);
    final now = DateTime.now();
    _selected = widget.initialDate ?? _data?.localToday(now) ?? now;
  }

  void _close() {
    _cancelRequested = true;
    Navigator.of(context).pop();
  }

  Future<void> _generate() async {
    if (_busy) return;
    if (_period == PrayerCalendarPeriod.day &&
        (_day == null || _needed.any(_pending.contains))) {
      return;
    }
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();
    final data = _data;
    if (data == null) {
      setState(() => _error = l10n.prayerCalendarUnavailable);
      return;
    }
    setState(() {
      _generating = true;
      _error = null;
      _page = 0;
      _pageCount = 0;
    });
    try {
      final result = await PrayerCalendarExporter.generate(
        context: context,
        data: data,
        period: _period,
        selectedDate: _selected,
        onProgress: (current, total) {
          if (mounted && !_cancelRequested) {
            setState(() {
              _page = current;
              _pageCount = total;
            });
          }
        },
        isCancelled: () => _cancelRequested || !mounted,
        shareFormat: _format,
        dayStyle: _choice == null ? null : _resolve(_choice!),
        preparedDay: _day,
      );
      if (_cancelRequested || !mounted) return;
      final originSize = MediaQuery.sizeOf(context);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(result.bytes, mimeType: result.mimeType)],
          fileNameOverrides: [result.fileName],
          text: prayerCalendarCaption(
            l10n,
            location: PrayerCalendarExporter.locationLabel(data, l10n, locale),
            period: result.title,
          ),
          subject: result.title,
          sharePositionOrigin: Rect.fromLTWH(
            originSize.width / 2,
            originSize.height / 2,
            1,
            1,
          ),
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } on PrayerCalendarCancelled {
      // User cancelled the export; nothing to report.
    } catch (_) {
      if (mounted && !_cancelRequested) {
        setState(() => _error = l10n.prayerCalendarError);
      }
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();
    final theme = Theme.of(context);
    final palette = PrayerPalette.of(context);
    final data = _data;
    final location = data == null
        ? null
        : PrayerCalendarExporter.locationLabel(data, l10n, locale);
    final isImage = _period == PrayerCalendarPeriod.day;
    final unavailable = isImage && _day == null;
    final downloading = _day != null && _needed.any(_pending.contains);
    final tokens = context.tokens;
    final space = tokens.space;
    final period = _period;
    final revision = _pickerRevision;
    bool active() => mounted && !_busy && period == _period &&
        revision == _pickerRevision;
    void chooseDate(DateTime date) {
      if (!active()) return;
      setState(() {
        _selected = date;
        _error = null;
        _prepareDay();
      });
    }

    return PopScope(
      canPop: !_busy,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (location != null) ...[
            Row(
              children: [
                Icon(
                  Icons.location_on_outlined,
                  size: 18,
                  color: palette.muted,
                ),
                SizedBox(width: space.xxs),
                Expanded(
                  child: Text(
                    location,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: palette.muted,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: space.md),
          ],
          _PeriodSelector(
            value: _period,
            enabled: !_busy,
            onChanged: (next) {
              if (!active() || next == period) return;
              setState(() {
                _period = next;
                _pickerRevision++;
                _error = null;
                _prepareDay();
              });
            },
          ),
          SizedBox(height: space.md),
          HudaAnimatedSize(
            child: AnimatedSwitcher(
              duration: tokens.motion.of(context, tokens.motion.medium),
              switchInCurve: tokens.motion.standard,
              switchOutCurve: tokens.motion.standard,
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.topCenter,
                children: [
                  for (final child in [...previous, ?current])
                    IgnorePointer(
                      key: child.key,
                      ignoring: child != current,
                      child: ExcludeSemantics(
                        excluding: child != current,
                        child: child,
                      ),
                    ),
                ],
              ),
              child: KeyedSubtree(
                key: ValueKey(revision),
                child: switch (period) {
                  PrayerCalendarPeriod.day => PrayerDayPicker(
                    selected: _selected,
                    enabled: !_busy,
                    onChanged: chooseDate,
                  ),
                  PrayerCalendarPeriod.month => PrayerMonthPicker(
                    selected: _selected,
                    enabled: !_busy,
                    onChanged: chooseDate,
                  ),
                  PrayerCalendarPeriod.year => PrayerYearGrid(
                    selectedYear: _selected.year,
                    enabled: !_busy,
                    onChanged: (year) =>
                        chooseDate(DateTime(year, _selected.month)),
                  ),
                },
              ),
            ),
          ),
          // The day image comes in the share formats; month and year are
          // PDFs.
          HudaAnimatedSize(
            child: isImage
                ? Padding(
                    padding: EdgeInsets.only(top: space.md),
                    child: ShareFormatPicker(
                      key: const ValueKey('prayer-calendar-format'),
                      value: _format,
                      onChanged: _busy
                          ? null
                          : (format) {
                              if (!active() || !isImage) return;
                              clearPageFeedback();
                              setState(() => _format = format);
                              ShareFormatMemory.write(
                                ShareContentKind.prayerCalendar,
                                format,
                              );
                            },
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          if (unavailable)
            Padding(
              padding: EdgeInsets.symmetric(vertical: space.lg),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  data == null ? l10n.prayerCalendarUnavailable
                      : l10n.prayerDayUnavailable,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(color: palette.muted),
                ),
              ),
            ),
          if (_day case final day?) ...[
            SizedBox(height: space.sm),
            ShareStylePicker(
              content: day,
              selected: _choice!,
              format: _format,
              captureContext: context,
              onChanged: _busy ? null : _pick,
              resolve: _resolve,
              fontRevision: _revision,
              notice: downloading
                  ? l10n.shareFontsDownloading
                  : _needed.any(_failed.contains) ? l10n.shareFontsFailed : null,
            ),
          ],
          SizedBox(height: space.sm),
          Row(
            children: [
              Icon(
                isImage ? Icons.image_outlined : Icons.picture_as_pdf_outlined,
                size: 18,
                color: palette.muted,
              ),
              SizedBox(width: space.xs),
              Expanded(
                child: Text(
                  '${switch (_period) {
                    PrayerCalendarPeriod.day => context.hudaFormat.date(_selected, 'yMMMMEEEEd'),
                    PrayerCalendarPeriod.month => context.hudaFormat.date(_selected, 'yMMMM'),
                    PrayerCalendarPeriod.year => context.hudaFormat.date(_selected, 'y'),
                  }} · ${isImage ? l10n.prayerCalendarFormatImage : l10n.prayerCalendarFormatPdf}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: palette.muted,
                  ),
                ),
              ),
            ],
          ),
          AnimatedSize(
            duration: tokens.motion.of(context, tokens.motion.medium),
            curve: tokens.motion.standard,
            alignment: Alignment.topCenter,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null)
                  Padding(
                    padding: EdgeInsets.only(top: space.md),
                    child: PrayerStatusLine(
                      status: HudaStatus.failed,
                      message: _error,
                    ),
                  ),
                if (_generating)
                  Padding(
                    padding: EdgeInsets.only(top: space.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        LinearProgressIndicator(
                          value: _pageCount > 0 ? _page / _pageCount : null,
                          borderRadius: BorderRadius.circular(tokens.radius.sm),
                        ),
                        SizedBox(height: space.xs),
                        Text(
                          l10n.prayerCalendarPreparing(_page, _pageCount),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: palette.muted,
                          ),
                        ),
                        TextButton(onPressed: _close, child: Text(l10n.cancel)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(height: space.lg),
          if (isImage && _needed.any(_failed.contains))
            TextButton(
              onPressed: _busy ? null : () => setState(() {
                _failed.removeAll(_needed);
                _requestFonts();
              }),
              child: Text(l10n.retry),
            ),
          if (!isImage || !linux)
            FilledButton.icon(
              key: const ValueKey('prayer-calendar-generate'),
              onPressed: _busy || downloading || unavailable ? null : _generate,
              icon: _generating
                  ? const HudaLampSpinner(size: 18)
                  : const Icon(Icons.ios_share_rounded, size: 20),
              label: Text(l10n.prayerCalendarGenerate),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
            ),
          if (isImage && !unavailable)
            ...pageActions(copyLabel: l10n.shareCopyImage),
        ],
      ),
    );
  }
}

class _PeriodSelector extends StatelessWidget {
  const _PeriodSelector({
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final PrayerCalendarPeriod value;
  final bool enabled;
  final ValueChanged<PrayerCalendarPeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SegmentedButton<PrayerCalendarPeriod>(
      showSelectedIcon: false,
      segments: [
        ButtonSegment(
          value: PrayerCalendarPeriod.day,
          icon: const Icon(Icons.today_rounded),
          label: Text(l10n.prayerCalendarOneDay),
        ),
        ButtonSegment(
          value: PrayerCalendarPeriod.month,
          icon: const Icon(Icons.calendar_view_month_rounded),
          label: Text(l10n.prayerCalendarOneMonth),
        ),
        ButtonSegment(
          value: PrayerCalendarPeriod.year,
          icon: const Icon(Icons.date_range_rounded),
          label: Text(l10n.prayerCalendarWholeYear),
        ),
      ],
      selected: {value},
      onSelectionChanged: enabled ? (set) => onChanged(set.first) : null,
    );
  }
}
