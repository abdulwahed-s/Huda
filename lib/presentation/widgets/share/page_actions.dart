import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_lamp.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/design/huda_sheet.dart';
import 'package:huda/presentation/widgets/design/huda_states.dart';
import 'huda_share_sheet.dart';
import 'share_image_saver.dart';

/// Kept on the sheet state so reflow never creates a second writer.
mixin PageActions<T extends StatefulWidget> on State<T> {
  bool _canCopy = false, _canSet = false;
  bool _writing = false, _preparing = false, _setting = false;
  bool _retryWallpaper = false;
  String? _failure;
  Timer? _check;
  int _revision = 0;
  final _banner = GlobalKey();

  bool get pageBusy => _writing || _preparing || _setting;
  bool get linux => defaultTargetPlatform == TargetPlatform.linux;
  bool get canStartPage;
  Future<Uint8List> preparePage();
  Color get pageGround;
  String get pageDescription;

  @override
  void initState() {
    super.initState();
    ShareImageSaver.capabilities().then((flags) {
      if (!mounted) return;
      setState(() {
        _canCopy = flags.copy;
        _canSet = flags.wallpaper;
      });
    });
  }

  /// For layouts that place these actions themselves (the card maker).
  bool get canCopyPage => _canCopy;
  bool get canSetWallpaper => _canSet;
  bool get pageCopied => _check != null;
  Future<void> startPage({bool wallpaper = false}) => _start(wallpaper);

  /// The copy or wallpaper failure, with a retry where it can help.
  Widget? pageFailureBanner({bool canSave = true}) {
    final code = _failure;
    if (code == null) return null;
    final l = AppLocalizations.of(context)!;
    final enabled = canStartPage && !pageBusy;
    return HudaStatusBanner(
      key: _banner,
      status: HudaStatus.failed,
      message: switch (code) {
        'prepare' => l.sharePrepareFailed,
        'unsupported' => [
          l.shareCopyUnavailable,
          if (canSave) l.shareCopyInstead,
        ].join(' '),
        'write' || 'busy' || 'decode' || 'denied' => l.shareImageCopyFailed,
        _ => l.shareCopyUnconfirmed,
      },
      onRetry: enabled && code != 'unsupported'
          ? () => _start(_retryWallpaper)
          : null,
    );
  }

  void clearPageFeedback() {
    _revision++;
    _check?.cancel();
    _check = null;
    _failure = null;
  }

  @override
  void dispose() {
    clearPageFeedback();
    super.dispose();
  }

  Future<void> _start(bool wallpaper) async {
    if (pageBusy || !canStartPage || !(wallpaper ? _canSet : _canCopy)) return;
    final revision = _revision;
    final route = ModalRoute.of(context);
    bool current() =>
        mounted && revision == _revision && (route?.isActive ?? true);
    setState(() {
      _check?.cancel();
      _check = null;
      _failure = null;
      _preparing = true;
      _setting = wallpaper;
      _retryWallpaper = wallpaper;
    });
    try {
      final Uint8List png;
      try {
        png = await preparePage();
        if (png.isEmpty || (wallpaper && png.length < 24)) {
          throw StateError('Empty page');
        }
      } catch (_) {
        if (current()) _failure = 'prepare';
        return;
      }
      if (!mounted || !current() || route?.isCurrent == false) return;
      setState(() => _preparing = false);
      if (wallpaper) {
        final ground = pageGround;
        final description = pageDescription;
        await showHudaSheet<void>(
          context: context,
          title: AppLocalizations.of(context)!.shareWallpaper,
          maxDialogWidth: 460,
          builder: (_) => WallpaperPicker(
            png: png,
            ground: ground,
            description: description,
            current: current,
            unsupported: () => _canSet = false,
          ),
        );
        return;
      }
      _writing = true;
      final failure = await ShareImageSaver.copy(png);
      if (!mounted || !current()) return;
      _failure = failure;
      if (failure == 'unsupported') _canCopy = false;
      if (failure == null) {
        HudaHaptics.light(context);
        _check = Timer(const Duration(seconds: 2), () {
          if (mounted) setState(() => _check = null);
        });
      }
    } finally {
      if (mounted) {
        setState(() => _writing = _preparing = _setting = false);
        if (_failure != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            final banner = _banner.currentContext;
            if (banner != null) Scrollable.ensureVisible(banner, alignment: .5);
          });
        }
      }
    }
  }

  List<Widget> pageActions({
    required String copyLabel,
    Widget Function(bool compact)? save,
    List<Widget> text = const [],
  }) {
    final l = AppLocalizations.of(context)!;
    final enabled = canStartPage && !pageBusy;
    final busy = _writing || (_preparing && !_setting);
    final gap = SizedBox(height: context.tokens.space.sm);
    Widget copy(bool compact) => HudaShareOption(
      key: const ValueKey('share_copy_image'),
      icon: _check != null ? Icons.check_rounded : Icons.photo_library_outlined,
      label: _writing
          ? l.shareCopying
          : busy
          ? l.generatingImage
          : _check != null
          ? l.shareImageCopied
          : copyLabel,
      busy: busy,
      lit: linux,
      compact: compact,
      announce: busy || _check != null,
      onTap: enabled ? () => _start(false) : null,
    );
    final rows = <Widget>[
      if (linux && _canCopy) copy(false),
      if (!linux && _canCopy || save != null)
        actionPair([if (!linux && _canCopy) copy, ?save]),
      ?pageFailureBanner(canSave: save != null),
      ...text,
      if (_canSet)
        HudaShareOption(
          key: const ValueKey('share_wallpaper'),
          icon: Icons.wallpaper_rounded,
          label: _setting && _preparing ? l.generatingImage : l.shareWallpaper,
          busy: _setting && _preparing,
          announce: _setting && _preparing,
          disclosure: true,
          onTap: enabled ? () => _start(true) : null,
        ),
    ];
    return [
      for (final row in rows) ...[gap, row],
    ];
  }
}

Widget actionPair(List<Widget Function(bool compact)> tiles) => LayoutBuilder(
  builder: (context, box) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final gap = context.tokens.space.sm;
    if (tiles.length == 1) return tiles.single(false);
    if (box.maxWidth < 260 * scale) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          tiles.first(false),
          SizedBox(height: gap),
          tiles.last(false),
        ],
      );
    }
    final compact = box.maxWidth < 340 * scale;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: tiles.first(compact)),
          SizedBox(width: gap),
          Expanded(child: tiles.last(compact)),
        ],
      ),
    );
  },
);

Rect wallpaperFit(Size page, Size display) => Alignment.center.inscribe(
  applyBoxFit(BoxFit.contain, page, display).destination,
  Offset.zero & display,
);

class WallpaperPicker extends StatefulWidget {
  const WallpaperPicker({
    super.key,
    required this.png,
    required this.ground,
    required this.description,
    required this.current,
    required this.unsupported,
  });
  final Uint8List png;
  final Color ground;
  final String description;
  final bool Function() current;
  final VoidCallback unsupported;
  @override
  State<WallpaperPicker> createState() => _WallpaperPickerState();
}

class _WallpaperPickerState extends State<WallpaperPicker>
    with WidgetsBindingObserver {
  WallpaperTarget? _target;
  Size? _display;
  bool _busy = false, _done = false;
  bool _announceSuccess = false, _refreshing = true;
  int _query = 0;
  String? _error;
  bool get _retryable =>
      _error == 'write' || _error == 'busy' || _error == 'zero';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshDisplay();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // A cached engine can report -1 even after the Activity is visible.
  Future<void> _refreshDisplay() async {
    final query = ++_query;
    if (!_refreshing) setState(() => _refreshing = true);
    final size = await ShareImageSaver.displaySize();
    if (!mounted || query != _query) return;
    setState(() {
      _refreshing = false;
      if (size == null) {
        _target = null;
        _error = 'display';
      } else if (_display != null && size != _display) {
        _target = null;
        _error = 'resized';
      } else if (_error == 'display') {
        _error = null;
      }
      _display = size;
    });
  }

  // A split sheet can retain its pane size when the physical display changes.
  @override
  void didChangeMetrics() {
    if (!mounted ||
        _busy ||
        _done ||
        (_error != null && !_retryable && _error != 'resized' && _error != 'display')) {
      return;
    }
    _refreshDisplay();
  }

  Future<void> _apply(WallpaperTarget target, Size display) async {
    if (!mounted ||
        target != _target ||
        display != _display ||
        _refreshing ||
        _busy ||
        _done ||
        (_error != null && !_retryable) ||
        ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    if (!widget.current()) {
      setState(() => _error = 'stale');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await ShareImageSaver.wallpaper(
      widget.png,
      target,
      display,
      widget.ground,
    );
    if (!mounted) return;
    final visible = ModalRoute.of(context)?.isCurrent ?? true;
    setState(() {
      _busy = false;
      _target = target;
      _error = widget.current() ? result.error : 'unconfirmed';
      if (_error == 'unsupported') widget.unsupported();
      if (_error == 'resized') {
        _display = result.display;
        _target = null;
      }
      _done = _error == null;
      _announceSuccess = _done && visible;
    });
    if (_error == 'resized' && _display == null) _refreshDisplay();
    if (_announceSuccess) HudaHaptics.light(context);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final space = context.tokens.space;
    final gap = SizedBox(height: space.md);
    final labels = [l.shareHome, l.shareLock, l.shareBoth];
    final icons = [
      Icons.home_outlined,
      Icons.lock_outline,
      Icons.filter_none_rounded,
    ];
    final selection = _target;
    final index = selection?.index;
    final error = _error;
    final editable = !_busy && !_done && (error == null || error == 'resized');
    final retry = _retryable;
    final action = index == null
        ? l.shareWallpaper
        : [l.shareSetHome, l.shareSetLock, l.shareSetBoth][index];
    final display = _display;
    final bytes = ByteData.sublistView(widget.png);
    final page = Size(
      bytes.getUint32(16).toDouble(),
      bytes.getUint32(20).toDouble(),
    );
    final size = applyBoxFit(
      BoxFit.contain,
      display ?? const Size(90, 190),
      editable ? const Size(90, 190) : const Size(46, 64),
    ).destination;
    final fit = wallpaperFit(page, size);
    const minimum = Size(48, 48);
    Widget button(WallpaperTarget target) {
      final selected = target == _target;
      return Semantics(
        selected: selected,
        inMutuallyExclusiveGroup: true,
        child: FilledButton(
          key: ValueKey('wallpaper_${target.name}'),
          style: FilledButton.styleFrom(
            backgroundColor: selected
                ? context.tokens.lit
                : theme.colorScheme.surface,
            foregroundColor: selected
                ? context.tokens.onChrome
                : theme.colorScheme.onSurface,
            minimumSize: minimum,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(context.tokens.radius.md),
              side: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
          ),
          onPressed: () {
            if (!mounted || _busy || _done || _target == target ||
                (_error != null && _error != 'resized')) {
              return;
            }
            HudaHaptics.selection(context);
            setState(() {
              _target = target;
              _error = null;
            });
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icons[target.index],
                color: selected
                    ? context.tokens.gilt
                    : theme.colorScheme.primary,
              ),
              Text(labels[target.index], textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    }

    return PopScope(
      canPop: !_busy,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox.fromSize(
                size: size,
                child: display == null
                    ? Center(
                        child: _refreshing
                            ? HudaLamp(
                                child: HudaLampSpinner(color: context.tokens.gilt),
                              )
                            : Icon(Icons.wallpaper_rounded, color: theme.colorScheme.primary),
                      )
                    : ColoredBox(
                        color: widget.ground,
                        child: Stack(
                          children: [
                            Positioned.fromRect(
                              rect: fit,
                              child: Image.memory(
                                widget.png,
                                excludeFromSemantics: true,
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
              SizedBox(width: space.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.description,
                      style: theme.textTheme.titleMedium,
                    ),
                    if (editable) Text(l.shareFit),
                  ],
                ),
              ),
            ],
          ),
          gap,
          if (editable) ...[
            LayoutBuilder(
              builder: (context, constraints) {
                final stack =
                    constraints.maxWidth <
                    250 * MediaQuery.textScalerOf(context).scale(14) / 14;
                return stack
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final t in WallpaperTarget.values) ...[
                            button(t),
                            SizedBox(height: space.xs),
                          ],
                        ],
                      )
                    : IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final t in WallpaperTarget.values) ...[
                              if (t.index > 0) SizedBox(width: space.sm),
                              Expanded(child: button(t)),
                            ],
                          ],
                        ),
                      );
              },
            ),
            gap,
            Text(l.shareZoom),
            gap,
          ] else if (index != null) ...[
            Row(
              children: [
                Icon(icons[index]),
                SizedBox(width: space.sm),
                Expanded(child: Text(labels[index])),
              ],
            ),
            gap,
          ],
          if (error != null) ...[
            HudaStatusBanner(
              status: HudaStatus.failed,
              onRetry: error == 'display' && !_refreshing ? _refreshDisplay : null,
              message: switch (error) {
                'policy' => l.sharePolicy,
                'denied' => l.shareDenied,
                'zero' => l.shareWallpaperZero,
                'unsupported' => l.shareWallpaperUnavailable,
                'write' || 'busy' => l.shareWallpaperFailed,
                'resized' => l.shareResized,
                'stale' || 'display' => l.sharePrepareFailed,
                _ => l.shareWallpaperUnknown,
              },
            ),
            gap,
          ],
          if (_busy || _done) ...[
            HudaShareOption(
              icon: Icons.check_rounded,
              lit: true,
              busy: _busy,
              announce: _busy || _announceSuccess,
              label: (_busy
                  ? [l.shareSettingHome, l.shareSettingLock, l.shareSettingBoth]
                  : [l.shareHomeSet, l.shareLockSet, l.shareBothSet])[index!],
              onTap: null,
            ),
            if (_done) gap,
          ],
          if (!_busy)
            if (editable || retry)
              Row(
                children: [
                  Flexible(
                    child: TextButton(
                      style: TextButton.styleFrom(minimumSize: minimum),
                      onPressed: () => Navigator.pop(context),
                      child: Text(l.cancel),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      key: const ValueKey('wallpaper_confirm'),
                      style: FilledButton.styleFrom(minimumSize: minimum),
                      onPressed: selection == null || display == null || _refreshing
                          ? null : () => _apply(selection, display),
                      child: Text(
                        retry ? l.retry : action,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              )
            else
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: minimum),
                onPressed: () => Navigator.pop(context),
                child: Text(_done ? l.done : l.close),
              ),
        ],
      ),
    );
  }
}
