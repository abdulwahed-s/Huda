part of 'huda_share_sheet.dart';

Future<void> showQuickShareSheet({
  required BuildContext context,
  required String title,
  required WidgetBuilder builder,
  bool ownHead = false,
}) => showHudaSheet<void>(
  context: context,
  title: title,
  expand: true,
  maxDialogWidth: 760,
  builder: (sheet) => ownHead
      ? builder(sheet)
      : Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ShareSheetHead(title: title),
            Expanded(child: builder(sheet)),
          ],
        ),
);

Future<void> showCardSheet({
  required BuildContext context,
  required String title,
  required WidgetBuilder builder,
}) {
  if (context.windowClass.isCompact || FoldInfo.of(context).avoided) {
    return showHudaSheet<void>(
      context: context,
      title: title,
      expand: true,
      maxDialogWidth: 860,
      builder: builder,
    );
  }
  final tokens = context.tokens;
  final motion = tokens.motion;
  return showDialog<void>(
    context: context,
    barrierColor: tokens.chrome.withValues(alpha: .55),
    animationStyle: motion.of(context, motion.long) == Duration.zero
        ? AnimationStyle.noAnimation
        : null,
    builder: (context) => Padding(
      padding: SideChrome.clearance(context),
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 20),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 1120,
            maxHeight: MediaQuery.sizeOf(context).width < 1000 ? 1040 : 880,
          ),
          child: HudaSheetFrame(
            title: title,
            dialog: true,
            expand: true,
            reachesBottom: true,
            child: Builder(builder: builder),
          ),
        ),
      ),
    ),
  );
}

class ShareSheetHead extends StatelessWidget {
  const ShareSheetHead({
    super.key,
    required this.title,
    this.namesRoute = false,
    this.trailing,
    this.below,
  });
  final String title;
  final bool namesRoute;
  final Widget? trailing, below;

  @override
  Widget build(BuildContext context) {
    final space = context.tokens.space;
    final theme = Theme.of(context);
    final dialog = ModalRoute.of(context) is DialogRoute;
    final close = dialog && Navigator.of(context).canPop();
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        space.xl,
        dialog ? space.md : 0,
        close ? space.xs : (trailing == null ? space.xl : space.lg),
        space.xxs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          OverflowBar(
            alignment: MainAxisAlignment.spaceBetween,
            spacing: space.sm,
            overflowSpacing: space.xs,
            overflowAlignment: OverflowBarAlignment.start,
            children: [
              Semantics(
                namesRoute: namesRoute,
                liveRegion: namesRoute,
                header: true,
                headingLevel: 1,
                child: Text(title, style: theme.textTheme.titleLarge),
              ),
              if (trailing != null || close)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (trailing != null) trailing!,
                    if (close) ...[
                      if (trailing != null) SizedBox(width: space.xxs),
                      IconButton(
                        tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                        icon: Icon(
                          Icons.close_rounded,
                          semanticLabel: AppLocalizations.of(context)!.close,
                        ),
                        onPressed: () => Navigator.maybePop(context),
                      ),
                    ],
                  ],
                ),
            ],
          ),
          if (below != null) ...[
            SizedBox(height: space.xs),
            Padding(
              padding: EdgeInsetsDirectional.only(end: close ? space.sm : 0),
              child: below!,
            ),
          ],
        ],
      ),
    );
  }
}

class ShareToggle {
  const ShareToggle({
    required this.label,
    required this.icon,
    required this.value,
    required this.onChanged,
  });
  final String label;
  final IconData icon;
  final bool value;
  final ValueChanged<bool>? onChanged;
}

class ShareStudio {
  const ShareStudio({
    this.words,
    this.wordsLabel = '',
    this.chooseFirst = false,
  });

  final bool chooseFirst;

  final Widget? words;
  final String wordsLabel;
}

class ShareChoiceSheet extends InheritedWidget {
  const ShareChoiceSheet({super.key, required super.child});

  static void done(BuildContext context) {
    if (context.getInheritedWidgetOfExactType<ShareChoiceSheet>() == null) {
      return;
    }
    Navigator.of(context).maybePop();
  }

  @override
  bool updateShouldNotify(ShareChoiceSheet oldWidget) => false;
}

class _Choice {
  const _Choice(
    this.id,
    this.label,
    this.icon, {
    this.panel,
    this.toggle,
    this.on = false,
  });
  final String id, label;
  final IconData icon;

  final WidgetBuilder? panel;
  final ShareToggle? toggle;

  final bool on;
}

extension _StudioBody on _HudaShareSheetBodyState {
  Widget _studioBody(BuildContext context, ShareStudio studio) {
    final l = AppLocalizations.of(context)!;
    final format = context.hudaFormat;
    final space = context.tokens.space;
    final series = _series.layoutOf(_format);
    final tooLong = series?.tooLong ?? false;
    final count = series == null || tooLong ? 1 : series.count;
    final saved = _saved?.result == ShareImageSaveResult.saved;
    final pending = widget.validatingRange;
    final blocked = tooLong || _downloading || _exporting || pending;
    final canShareImage = !linux;
    final card = widget.content is CardShareContent;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _changes.value++;
    });

    final saveLabel = _saving
        ? _busyLabel(l)
        : saved
        ? (PlatformUtils.isDesktop
              ? l.shareImageSavedDownloads
              : l.shareImageSaved)
        : count > 1
        ? format.localize(l.shareSaveImages(count))
        : l.shareSaveImage;

    Future<void> save() async {
      await _save();
      if (!context.mounted) return;
      if (_saved?.result == ShareImageSaveResult.saved) {
        showHudaToast(
          context,
          message: PlatformUtils.isDesktop
              ? l.shareImageSavedDownloads
              : l.shareImageSaved,
        );
      }
    }

    final status = <Widget>[
      if (_needed.any(_failedFonts.contains))
        HudaStatusBanner(
          status: HudaStatus.failed,
          message: l.shareFontsFailed,
          onRetry: _exporting ? null : _retryFonts,
        ),
      if (_series.failed(_format) || _renderFailed)
        HudaStatusBanner(
          key: const ValueKey('share_prepare_failed'),
          status: HudaStatus.failed,
          message: l.sharePrepareFailed,
          onRetry: _exporting ? null : _retryRender,
        ),
      if (_copyFailed)
        HudaStatusBanner(
          status: HudaStatus.failed,
          message: l.shareCopyFailed,
          onRetry: pageBusy ? null : _copy,
        ),
      if (_saved case final saved?
          when saved.result != ShareImageSaveResult.saved)
        HudaStatusBanner(
          key: _failureKey,
          status: HudaStatus.failed,
          message: saved.partial
              ? format.localize(l.shareSavePartial(saved.saved, saved.total))
              : saved.result == ShareImageSaveResult.unavailable
              ? l.shareSaveUnavailable
              : l.shareSaveFailed,
        ),
      ?pageFailureBanner(canSave: widget.canSave),
    ];

    Future<void> more() async {
      final enabled = canStartPage && !pageBusy;
      final image = canCopyPage || canSetWallpaper;
      final choice = await showHudaSheet<int>(
        context: context,
        title: l.cardsMore,
        builder: (sheet) {
          final theme = Theme.of(sheet);
          Widget heading(String text) => Padding(
            padding: EdgeInsets.only(bottom: space.xs),
            child: Text(text, style: theme.textTheme.titleSmall),
          );
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (image) ...[
                heading(l.cardsMoreImage),
                if (canCopyPage)
                  HudaSettingsRow(
                    key: const ValueKey('share_copy_image'),
                    icon: Icons.photo_library_outlined,
                    title: l.shareCopyImage,
                    subtitle: l.cardsCopyImageHint,
                    onTap: enabled ? () => Navigator.of(sheet).pop(0) : null,
                  ),
                if (canSetWallpaper)
                  HudaSettingsRow(
                    key: const ValueKey('share_wallpaper'),
                    icon: Icons.wallpaper_rounded,
                    title: l.shareWallpaper,
                    subtitle: l.cardsWallpaperHint,
                    onTap: enabled ? () => Navigator.of(sheet).pop(3) : null,
                  ),
                SizedBox(height: space.md),
              ],
              heading(l.cardsMoreText),
              if (widget.onCopyText != null)
                HudaSettingsRow(
                  key: const ValueKey('share_copy_text'),
                  icon: Icons.copy_rounded,
                  title: l.copyText,
                  subtitle: l.cardsCopyTextHint,
                  onTap: _copying || pending
                      ? null
                      : () => Navigator.of(sheet).pop(1),
                ),
              HudaSettingsRow(
                key: const ValueKey('share_text'),
                icon: Icons.notes_rounded,
                title: l.shareAsText,
                subtitle: l.cardsShareTextHint,
                onTap: pending ? null : () => Navigator.of(sheet).pop(2),
              ),
            ],
          );
        },
      );
      if (!context.mounted || choice == null) return;
      switch (choice) {
        case 0:
          await startPage();
          if (context.mounted && pageCopied) {
            showHudaToast(context, message: l.shareImageCopied);
          }
        case 1:
          await _copy();
          if (context.mounted && _copied) {
            showHudaToast(context, message: l.copiedToClipboard);
          }
        case 2:
          widget.onShareText();
        case 3:
          await startPage(wallpaper: true);
      }
    }

    final scheme = Theme.of(context).colorScheme;
    Widget busy(Color color) => HudaLampSpinner(size: 18, color: color);
    final saveButton = IconButton.outlined(
      key: const ValueKey('share_save'),
      tooltip: saveLabel,
      onPressed: !widget.canSave || blocked ? null : save,
      icon: _saving
          ? busy(scheme.onSurfaceVariant)
          : Icon(
              saved ? Icons.check_rounded : Icons.download_rounded,
              semanticLabel: saveLabel,
            ),
    );
    final moreButton = IconButton.outlined(
      key: const ValueKey('share_more'),
      tooltip: l.cardsMore,
      onPressed: _exporting || _copying ? null : more,
      icon: pageBusy || _copying
          ? busy(scheme.onSurfaceVariant)
          : Icon(Icons.more_horiz_rounded, semanticLabel: l.cardsMore),
    );
    final Widget primary;
    if (canShareImage) {
      primary = FilledButton.icon(
        key: const ValueKey('share_image'),
        onPressed: blocked ? null : _shareImage,
        icon: _generating
            ? busy(scheme.onPrimary)
            : const Icon(Icons.send_rounded),
        label: Text(
          _generating
              ? _busyLabel(l)
              : card
              ? l.cardsSend
              : l.shareSend,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      );
    } else {
      primary = FilledButton.icon(
        key: const ValueKey('share_save'),
        onPressed: !widget.canSave || blocked ? null : save,
        icon: _saving
            ? busy(scheme.onPrimary)
            : Icon(saved ? Icons.check_rounded : Icons.download_rounded),
        label: Text(saveLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
      );
    }
    final footer = _StudioFooter(
      busy: _progress != null || _saving || _generating || _copying || pageBusy,
      children: _progress != null ? [Expanded(child: _exportProgress(l))] : [
        if (canShareImage && widget.canSave) saveButton,
        moreButton,
        Expanded(child: primary),
      ],
    );

    final named =
        card ||
        widget.content is QuranShareContent ||
        widget.content is AthkarShareContent ||
        widget.content is HadithShareContent;
    final words = studio.words;
    final range = widget.rangeControls;
    final toggle = widget.toggle;
    final controls = widget.controls;
    final choices = <_Choice>[
      if (words != null)
        _Choice(
          'words',
          studio.wordsLabel,
          Icons.format_quote_rounded,
          on: studio.chooseFirst,
          panel: (_) => AbsorbPointer(absorbing: _exporting, child: words),
        ),
      if (range != null)
        _Choice(
          'verses',
          l.shareVerses,
          Icons.format_list_numbered_rounded,
          panel: (_) => range(_series.style, _format, _exporting),
        ),
      if (toggle != null)
        _Choice('toggle', toggle.label, toggle.icon, toggle: toggle),
      if (controls != null)
        _Choice(
          'options',
          l.cardsMore,
          Icons.tune_rounded,
          panel: (_) => AbsorbPointer(absorbing: _exporting, child: controls),
        ),
      if (named)
        _Choice(
          'names',
          card ? l.cardsNames : l.cardsSender,
          Icons.person_outline_rounded,
          on: _sender != null || _recipient != null,
          panel: (_) => ShareNames(
            key: _namesKey,
            allowRecipient: card,
            enabled: !_exporting && !pending,
            onChanged: _namesChanged,
            studio: true,
            initial: (_fromName ?? '', _toName ?? ''),
          ),
        ),
      _Choice(
        'look',
        l.shareStyle,
        Icons.palette_outlined,
        panel: (_) => Opacity(
          opacity: _exporting ? 0.6 : 1,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _styles(l, pending, heading: false),
              SizedBox(height: space.md),
              _formats(pending),
            ],
          ),
        ),
      ),
    ];

    if (!card) {
      return _StudioFrame(
        preview: (height) => _preview(context, height),
        choices: choices,
        changes: _changes,
        status: status,
        footer: footer,
      );
    }
    final settled =
        _series.failed(_format) ||
        _renderFailed ||
        (series != null && (!tooLong || _format == ShareFormat.card));
    final paper = switch (_series.style) {
      final PrintStyle style => CardPaper(
        ground: style.mood.base,
        edge: style.mood.edge,
        gold: style.mood.gold,
      ),
      _ => CardPaper(
        ground: scheme.surface,
        edge: scheme.outlineVariant,
        gold: context.tokens.gilt,
      ),
    };
    return _CardFrame(
      preview: (height, frame) => _preview(context, height, frame: frame),
      paper: paper,
      dress: switch (widget.content) {
        CardShareContent card => EnvelopeDress.of(card.cardId),
        _ => EnvelopeDress.jumuah,
      },
      settled: settled,
      choices: choices,
      changes: _changes,
      status: status,
      footer: footer,
    );
  }
}

class _StudioFooter extends StatelessWidget {
  const _StudioFooter({required this.children, required this.busy});
  final List<Widget> children;

  final bool busy;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final scheme = Theme.of(context).colorScheme;
    final space = tokens.space;
    return HudaStill(
      live: busy,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: scheme.outlineVariant,
              width: tokens.stroke.hairline,
            ),
          ),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            space.md,
            space.sm,
            space.md,
            space.sm + MediaQuery.paddingOf(context).bottom,
          ),
          child: Row(
            children: [
              for (final (i, child) in children.indexed) ...[
                if (i > 0) SizedBox(width: space.xs),
                child,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StudioFrame extends StatefulWidget {
  const _StudioFrame({
    required this.preview,
    required this.choices,
    required this.changes,
    required this.status,
    required this.footer,
  });

  final Widget Function(double maxHeight) preview;
  final List<_Choice> choices;
  final Listenable changes;
  final List<Widget> status;
  final Widget footer;

  @override
  State<_StudioFrame> createState() => _StudioFrameState();
}

class _StudioFrameState extends State<_StudioFrame> {
  String? _open;

  _Choice? _latest(String id) {
    if (!mounted) return null;
    for (final c in widget.choices) {
      if (c.id == id) return c;
    }
    return null;
  }

  Future<void> _openChoice(_Choice choice) async {
    if (_open != null) return;
    HudaHaptics.selection(context);
    _open = choice.id;
    try {
      await showHudaSheet<void>(
        context: context,
        title: choice.label,
        builder: (sheet) => ShareChoiceSheet(
          child: ListenableBuilder(
            listenable: widget.changes,
            builder: (context, _) =>
                _latest(choice.id)?.panel?.call(context) ??
                const SizedBox.shrink(),
          ),
        ),
      );
    } finally {
      if (mounted) _open = null;
    }
  }

  Widget _stage(BuildContext context) {
    final tokens = context.tokens;
    return LayoutBuilder(
      builder: (context, box) {
        final pad = tokens.space.sm;
        final height = box.maxHeight - pad * 2;
        if (height < 96 || box.maxWidth < 96) {
          return const SizedBox.expand();
        }
        return ClipRect(
          child: SizedBox.expand(
            child: Padding(
              padding: EdgeInsets.all(pad),
              child: Center(child: widget.preview(height)),
            ),
          ),
        );
      },
    );
  }

  Widget _status() => HudaAnimatedSize(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final banner in widget.status)
          Padding(
            padding: EdgeInsets.only(top: context.tokens.space.xs),
            child: banner,
          ),
      ],
    ),
  );

  Widget _chips(BuildContext context) {
    final space = context.tokens.space;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: space.xs,
      runSpacing: space.xs,
      children: [
        for (final c in widget.choices)
          if (c.toggle case final toggle?)
            FilterChip(
              key: ValueKey('share_choice_${c.id}'),
              avatar: Icon(
                c.icon,
                size: 18,
                color: toggle.value ? context.tokens.onChrome : null,
              ),
              label: Text(c.label),
              selected: toggle.value,
              showCheckmark: false,
              onSelected: toggle.onChanged == null
                  ? null
                  : (value) {
                      HudaHaptics.selection(context);
                      toggle.onChanged!(value);
                    },
            )
          else
            FilterChip(
              key: ValueKey('share_choice_${c.id}'),
              avatar: Icon(
                c.icon,
                size: 18,
                color: c.on ? context.tokens.onChrome : null,
              ),
              label: Text(c.label),
              selected: c.on,
              showCheckmark: false,
              onSelected: (_) => _openChoice(c),
            ),
      ],
    );
  }

  Widget _compact(BuildContext context, {bool stage = true}) {
    final space = context.tokens.space;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (stage)
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: space.md),
              child: _stage(context),
            ),
          )
        else
          const Spacer(),
        Padding(
          padding: EdgeInsets.fromLTRB(space.md, space.sm, space.md, space.md),
          child: _chips(context),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: space.md),
          child: _status(),
        ),
        if (!stage) const Spacer(),
        widget.footer,
      ],
    );
  }

  Widget _side(BuildContext context) {
    final space = context.tokens.space;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              space.lg,
              space.xs,
              space.lg,
              space.md,
            ),
            children: [
              for (final (i, c) in widget.choices.indexed) ...[
                if (i > 0) SizedBox(height: space.lg),
                if (c.toggle case final toggle?)
                  HudaTickOption(
                    key: ValueKey('share_choice_${c.id}'),
                    label: c.label,
                    icon: c.icon,
                    value: toggle.value,
                    onChanged: (v) => toggle.onChanged?.call(v),
                  )
                else ...[
                  HudaSectionHeader(c.label),
                  c.panel!(context),
                ],
              ],
              _status(),
            ],
          ),
        ),
        widget.footer,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final fold = context.fold;
    final space = context.tokens.space;
    if (fold.isTabletop) {
      return TabletopSplit(
        top: Padding(padding: EdgeInsets.all(space.sm), child: _stage(context)),
        bottom: _compact(context, stage: false),
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        if (!box.hasBoundedHeight) {
          final screen = MediaQuery.sizeOf(context).height;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: (screen * .45).clamp(220.0, 460.0),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: space.md),
                  child: _stage(context),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  space.md,
                  space.sm,
                  space.md,
                  space.md,
                ),
                child: _chips(context),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: space.md),
                child: _status(),
              ),
              widget.footer,
            ],
          );
        }
        if (!AdaptivePanes.showsTwoPanes(
          box.maxWidth,
          fold,
          twoPaneMinWidth: 760,
        )) {
          return _compact(context);
        }
        return AdaptivePanes(
          twoPaneMinWidth: 760,
          primaryFraction: .58,
          minPrimaryWidth: 360,
          maxPrimaryWidth: math.max(360, box.maxWidth - 340),
          primary: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              space.lg,
              space.xs,
              space.sm,
              space.lg,
            ),
            child: _stage(context),
          ),
          secondary: _side(context),
        );
      },
    );
  }
}

typedef _CardPreview = Widget Function(
  double height,
  Widget Function(Size size, Widget page, double under) frame,
);

class _CardFrame extends StatefulWidget {
  const _CardFrame({
    required this.preview,
    required this.paper,
    required this.dress,
    required this.settled,
    required this.choices,
    required this.changes,
    required this.status,
    required this.footer,
  });
  final _CardPreview preview;
  final CardPaper paper;
  final EnvelopeDress dress;

  final bool settled;
  final List<_Choice> choices;
  final Listenable changes;
  final List<Widget> status;
  final Widget footer;

  @override
  State<_CardFrame> createState() => _CardFrameState();
}

class _CardFrameState extends State<_CardFrame>
    with SingleTickerProviderStateMixin {
  late final AnimationController _arrival;
  final _envelope = GlobalKey<CardArrivalStageState>();
  Timer? _latest;
  bool _started = false;
  String? _open;

  @override
  void initState() {
    super.initState();
    _arrival = AnimationController(vsync: this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _arrive();
  }

  @override
  void didUpdateWidget(_CardFrame old) {
    super.didUpdateWidget(old);
    _arrive();
  }

  void _arrive() {
    if (_started || !widget.settled) return;
    _started = true;
    final motion = context.tokens.motion;
    final duration = motion.of(context, motion.long * 3.5);
    if (duration == Duration.zero) {
      _arrival.value = 1;
    } else {
      _arrival.duration = duration;
      WidgetsBinding.instance.addPostFrameCallback((_) => _begin());
    }
  }

  Future<void> _begin() async {
    if (!mounted) return;
    void go() {
      _latest?.cancel();
      _latest = null;
      if (mounted && _arrival.isDismissed && !_arrival.isAnimating) _arrival.forward();
    }

    _latest = Timer(const Duration(milliseconds: 500), go);
    try {
      await _envelope.currentState?.ahead();
    } finally {
      go();
    }
  }

  @override
  void dispose() {
    _latest?.cancel();
    _arrival.dispose();
    super.dispose();
  }

  _Choice? _of(String id) =>
      widget.choices.where((c) => c.id == id).firstOrNull;

  Future<void> _openChoice(_Choice choice) async {
    if (_open != null) return;
    HudaHaptics.selection(context);
    _open = choice.id;
    try {
      await showHudaSheet<void>(
        context: context,
        title: choice.label,
        builder: (sheet) => ShareChoiceSheet(
          child: ListenableBuilder(
            listenable: widget.changes,
            builder: (context, _) =>
                (mounted ? _of(choice.id)?.panel?.call(context) : null) ??
                const SizedBox.shrink(),
          ),
        ),
      );
    } finally {
      if (mounted) _open = null;
    }
  }

  Widget _stage(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (box.maxHeight < 120 || box.maxWidth < 96) {
        return const SizedBox.expand();
      }
      final tokens = context.tokens;
      final corner = BorderRadius.circular(tokens.radius.sm);
      final width = box.maxWidth / 1.12;
      final height = (box.maxHeight - 10) / 1.12;
      Widget frame(Size size, Widget page, double under) {
        final room = box.maxHeight - under;
        final fit = ArrivalPose.fit(size, Size(box.maxWidth, room));
        return Transform.translate(
          offset: Offset(0, fit.top + (fit.size.height - room) / 2),
          child: OverflowBox(
            minWidth: fit.size.width,
            maxWidth: fit.size.width,
            minHeight: fit.size.height,
            maxHeight: fit.size.height,
            child: CardArrivalStage(
              key: _envelope,
              arrival: _arrival,
              size: fit.size,
              paper: widget.paper,
              ready: _started,
              radius: tokens.radius.sm,
              spread: fit.spread,
              dress: widget.dress,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: widget.paper.ground,
                  borderRadius: corner,
                ),
                child: AnimatedSwitcher(
                  duration: _arrival.isCompleted
                      ? tokens.motion.of(context, tokens.motion.medium)
                      : Duration.zero,
                  child: page,
                ),
              ),
            ),
          ),
        );
      }

      return RepaintBoundary(
        child: SizedBox.expand(
          child: Center(
            child: SizedBox(
              width: width,
              child: Center(child: widget.preview(height, frame)),
            ),
          ),
        ),
      );
    },
  );

  Widget _status(BuildContext context) => HudaAnimatedSize(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final banner in widget.status)
          Padding(
            padding: EdgeInsets.only(top: context.tokens.space.xs),
            child: banner,
          ),
      ],
    ),
  );

  Widget _chips(BuildContext context) {
    final tokens = context.tokens, space = tokens.space;
    return HudaStill(
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: space.xs,
        runSpacing: space.xs,
        children: [
          for (final c in widget.choices)
            FilterChip(
              key: ValueKey('share_choice_${c.id}'),
              avatar: Icon(c.icon, size: 18, color: c.on ? tokens.onChrome : null),
              label: Text(c.label),
              selected: c.on,
              showCheckmark: false,
              onSelected: (_) => _openChoice(c),
            ),
        ],
      ),
    );
  }

  Widget _section(BuildContext context, _Choice c) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Padding(
        padding: EdgeInsets.only(bottom: context.tokens.space.xs),
        child: Semantics(
          header: true,
          headingLevel: 2,
          child: Text(c.label, style: Theme.of(context).textTheme.titleSmall),
        ),
      ),
      c.panel!(context),
    ],
  );

  Widget _compact(BuildContext context, {Widget? stage}) {
    final space = context.tokens.space;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        stage ?? const Spacer(),
        Padding(
          padding: EdgeInsets.fromLTRB(space.md, space.xs, space.md, space.md),
          child: _chips(context),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: space.md),
          child: _status(context),
        ),
        if (stage == null) const Spacer(),
        widget.footer,
      ],
    );
  }

  Widget _side(BuildContext context) {
    final space = context.tokens.space;
    final look = _of('look')!;
    return LayoutBuilder(
      builder: (context, box) {
        final apart =
            _of('words') != null &&
            box.maxHeight >= 720 &&
            MediaQuery.textScalerOf(context).scale(10) <= 13;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (r) => LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: const [Colors.black, Colors.black, Colors.transparent],
                  stops: [0, math.max(0, 1 - 18 / r.height), 1],
                ).createShader(r),
                child: ListView(
                  padding: EdgeInsets.fromLTRB(space.lg, space.xs, space.lg, space.lg),
                  children: [
                    for (final c in widget.choices)
                      if (c.id != 'look') ...[
                        _section(context, c),
                        SizedBox(height: space.md),
                      ],
                    if (!apart) _section(context, look),
                    _status(context),
                  ],
                ),
              ),
            ),
            if (apart)
              Padding(
                padding: EdgeInsets.fromLTRB(space.lg, 0, space.lg, space.sm),
                child: _section(context, look),
              ),
            widget.footer,
          ],
        );
      },
    );
  }

  Widget _tall(BuildContext context, double room) {
    final space = context.tokens.space;
    final words = _of('words'), names = _of('names');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: space.lg),
            child: _stage(context),
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: math.min(MediaQuery.sizeOf(context).height * .40, room * .62),
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(space.lg, space.sm, space.lg, space.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (words != null) ...[
                        _section(context, words),
                        SizedBox(height: space.md),
                      ],
                      if (names != null) _section(context, names),
                    ],
                  ),
                ),
                SizedBox(width: space.lg),
                Expanded(child: _section(context, _of('look')!)),
              ],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: space.lg),
          child: _status(context),
        ),
        widget.footer,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final fold = context.fold;
    final space = context.tokens.space;
    if (fold.isTabletop) {
      return TabletopSplit(
        top: Padding(padding: EdgeInsets.all(space.sm), child: _stage(context)),
        bottom: _compact(context),
      );
    }
    final tall = MediaQuery.sizeOf(context).height >= 960;
    return LayoutBuilder(
      builder: (context, box) {
        final stage = Padding(
          padding: EdgeInsets.symmetric(horizontal: space.md),
          child: _stage(context),
        );
        if (!box.hasBoundedHeight) {
          final screen = MediaQuery.sizeOf(context).height;
          return _compact(
            context,
            stage: SizedBox(
              height: (screen * .45).clamp(220.0, 460.0),
              child: stage,
            ),
          );
        }
        if (box.maxWidth < 640) {
          return _compact(context, stage: Expanded(child: stage));
        }
        if (tall && box.maxWidth < 960) return _tall(context, box.maxHeight);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Padding(
                padding: EdgeInsetsDirectional.fromSTEB(space.lg, 0, space.sm, space.md),
                child: _stage(context),
              ),
            ),
            SizedBox(
              width: (box.maxWidth * .42).clamp(320.0, 440.0),
              child: _side(context),
            ),
          ],
        );
      },
    );
  }
}
