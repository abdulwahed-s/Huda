import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'package:huda/core/bootstrap/boot_timings.dart';
import 'package:huda/core/bootstrap/bootstrap.dart';
import 'package:huda/core/diagnostics/crash_reporter.dart';
import 'package:huda/core/layout/adaptive_layout.dart';
import 'package:huda/core/layout/fold.dart';
import 'package:huda/core/layout/insets.dart';
import 'package:huda/core/localization/localizations_delegates.dart';
import 'package:huda/core/routes/app_route.dart';
import 'package:huda/core/theme/app_colors.dart';
import 'package:huda/core/theme/huda_system_ui.dart';
import 'package:huda/core/theme/huda_theme.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/core/utils/first_moments.dart';
import 'package:huda/core/utils/memory_calm.dart';
import 'package:huda/core/utils/restart_huda.dart';
import 'package:huda/cubit/localization/localization_cubit.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/screens/app.dart';
import 'package:huda/presentation/screens/error.dart' show setCustomErrorWidget;
import 'package:huda/presentation/widgets/design/huda_first_screen.dart';
import 'package:huda/presentation/widgets/design/huda_lamp.dart';
import 'package:huda/presentation/widgets/design/huda_states.dart';
import 'package:huda/presentation/widgets/design/huda_still.dart';
import 'package:huda/presentation/widgets/error/system_identity.dart';

const Color _bootBackground = Color(0xFF1D1914);
const LinearGradient _bootGilt = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFEAD799), Color(0xFFCC9933)],
);
const String _bootLogo = 'assets/images/huda.png';

class Bootstrapper extends StatefulWidget {
  const Bootstrapper({
    super.key,
    this.initialize = initCriticalAndGetRoute,
    this.buildApp = App.new,
  });

  final Future<String> Function() initialize;
  final Widget Function({required String initialRoute}) buildApp;

  @override
  State<Bootstrapper> createState() => _BootstrapperState();
}

class _BootstrapperState extends State<Bootstrapper> {
  String? _initialRoute;
  Object? _error;
  bool _retrying = false;
  AppLifecycleListener? _resumeRetry;

  final _memory = MemoryCalm.brief()..hold();
  Timer? _settled, _lit;

  @override
  void initState() {
    super.initState();
    _runGate();
  }

  @override
  void dispose() {
    _settled?.cancel();
    _lit?.cancel();
    FirstMoments.endAtOnce();
    _memory.release();
    _resumeRetry?.dispose();
    super.dispose();
  }

  bool get _onScreen =>
      defaultTargetPlatform != TargetPlatform.android ||
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  void _retryWhenOnScreen() {
    _resumeRetry?.dispose();
    _resumeRetry = AppLifecycleListener(
      onResume: () {
        _resumeRetry?.dispose();
        _resumeRetry = null;
        if (mounted) _runGate();
      },
    );
  }

  void _runGate({bool retry = false}) {
    setState(() {
      _initialRoute = null;
      _retrying = retry;
      if (!retry) _error = null;
    });
    FirstMoments.begin();

    widget
        .initialize()
        .then((route) {
          if (!mounted) return;
          setCustomErrorWidget();
          setState(() {
            _retrying = false;
            _initialRoute = route;
          });
          if (route != AppRoute.home) {
            FirstMoments.endAtOnce();
            WidgetsBinding.instance.endOfFrame.then((_) => firstScreenDrawn());
          }
          _settled = Timer(const Duration(seconds: 2), _memory.release);
        })
        .catchError((Object e, StackTrace stack) {
          final steps = BootTimings.critical.summary;
          debugPrint('Critical bootstrap failed: $e ($steps)');
          debugPrintStack(stackTrace: stack);
          _memory.release();
          FirstMoments.endAtOnce();
          if (!mounted) return;
          if (!_onScreen) {
            _retryWhenOnScreen();
            return;
          }
          CrashReporter.recordHandled(
            e,
            stack,
            reason: 'boot_critical',
            extra: {'boot_steps': steps},
          );
          setState(() {
            _retrying = false;
            _error = e;
          });
        });
  }

  void _homeShown() {
    firstScreenDrawn();
    _lit = Timer(lampsLit + const Duration(milliseconds: 150), FirstMoments.end);
  }

  final _logo = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final route = _initialRoute;
    if (route != null && route != AppRoute.home) {
      return widget.buildApp(initialRoute: route);
    }

    final app = MaterialApp(
      key: _logo,
      debugShowCheckedModeBanner: false,
      theme: bootTheme(),
      localizationsDelegates: hudaLocalizationsDelegates,
      supportedLocales: LocalizationCubit.supportedLocales,
      home: _error != null
          ? BootRetry(onRetry: () => _runGate(retry: true), retrying: _retrying)
          : const BootSplash(),
    );
    if (route == null) return app;
    return HudaFirstScreen(
      logo: app,
      onShown: _homeShown,
      child: widget.buildApp(initialRoute: route),
    );
  }
}

ThemeData bootTheme() {
  final night = HudaTheme.build(
    colorTheme: AppColors.defaultTheme,
    brightness: Brightness.dark,
  ).extension<HudaTokens>()!.night();
  return night.copyWith(scaffoldBackgroundColor: _bootBackground);
}

class BootSplash extends StatelessWidget {
  const BootSplash({super.key});

  @override
  Widget build(BuildContext context) {
    return _bootBars(
      Scaffold(
        backgroundColor: _bootBackground,
        body: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const _BootLogo(size: 160),
                const SizedBox(height: 40),
                HudaLampSpinner(
                  size: 26,
                  step: const Duration(milliseconds: 33),
                  color: Colors.white.withValues(alpha: 0.7),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class BootRetry extends StatelessWidget {
  const BootRetry({super.key, required this.onRetry, this.retrying = false});

  final VoidCallback onRetry;
  final bool retrying;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final tokens = context.tokens;
    final theme = Theme.of(context);
    return _bootBars(
      Scaffold(
        body: LayoutBuilder(
          builder: (context, outer) {
            final fold = FoldInfo.of(context);
            final top = fold.separatorAxis == Axis.horizontal && fold.avoided
                ? fold.start
                : null;
            final page = LayoutBuilder(
              builder: (context, box) {
                final short = box.maxHeight < 480;
                return SingleChildScrollView(
                  padding: context.scrollPadding(
                    EdgeInsets.all(tokens.space.gutter(box.maxWidth)),
                    includeTop: true,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (box.maxHeight - tokens.space.xxl * 2).clamp(
                        0,
                        double.infinity,
                      ),
                    ),
                    child: Center(
                      child: ReadableWidth(
                        maxWidth: 420,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _BootLogo(size: short ? 72 : 112),
                            SizedBox(height: tokens.space.lg),
                            SystemMendLine(
                              color: tokens.gilt,
                              mending: retrying,
                              width: 180,
                              height: 24,
                            ),
                            SizedBox(height: tokens.space.lg),
                            Semantics(
                              header: true,
                              headingLevel: 1,
                              child: Text(
                                l10n.bootFailedTitle,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.titleLarge,
                              ),
                            ),
                            SizedBox(height: tokens.space.xs),
                            Text(
                              l10n.bootFailedMessage,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            SizedBox(height: tokens.space.xl),
                            Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: tokens.space.sm,
                              runSpacing: tokens.space.sm,
                              children: [
                                HudaRetryButton(
                                  onRetry: onRetry,
                                  retrying: retrying,
                                ),
                                OutlinedButton(
                                  onPressed: restartHuda,
                                  child: Text(l10n.restartAppButton),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
            if (top == null || top < 200) return page;
            return Column(
              children: [
                SizedBox(
                  height: top,
                  child: MediaQuery.removePadding(
                    context: context,
                    removeBottom: true,
                    child: page,
                  ),
                ),
                const Spacer(),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BootLogo extends StatelessWidget {
  const _BootLogo({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return HudaStill(
      child: ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: _bootGilt.createShader,
        child: Image.asset(
          _bootLogo,
          width: size,
          height: size,
          errorBuilder: (_, _, _) => SizedBox(
            width: size,
            height: size,
            child: Icon(Icons.mosque, size: size * 0.6, color: Colors.white70),
          ),
        ),
      ),
    );
  }
}

Widget _bootBars(Widget child) => AnnotatedRegion<SystemUiOverlayStyle>(
  value: HudaSystemUi.over(top: Brightness.dark, bottom: Brightness.dark),
  child: child,
);
