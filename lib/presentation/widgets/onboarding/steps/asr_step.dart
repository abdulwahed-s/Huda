import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/services/prayer_times_calculator.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/cubit/athan/prayer_times_cubit.dart';
import 'package:huda/cubit/onboarding/onboarding_cubit.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/onboarding/onboarding_frame.dart';
import 'package:huda/presentation/widgets/onboarding/petal.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/design/huda_surfaces.dart';
import 'package:huda/presentation/widgets/prayer_times/prayer_time_adjustment_bottom_sheet.dart'
    show prayerMethodLabel;
import 'package:prayer_time_plus/prayer_time_plus.dart';
import 'package:huda/core/utils/text_utils.dart';

const Set<String> onboardingHanafiCountries = {
  'PK',
  'IN',
  'BD',
  'AF',
  'TR',
  'UZ',
  'TJ',
  'KZ',
  'KG',
  'TM',
  'BA',
  'AL',
  'XK',
  'MK',
};

const Set<String> onboardingHanafiLanguages = {'ur', 'bn', 'tr'};

({String token, bool suggested}) onboardingAsrSuggestion({
  required String savedToken,
  required String? countryCode,
  required String languageCode,
}) {
  if (savedToken == 'hanafi') return (token: 'hanafi', suggested: false);
  final country = countryCode?.trim().toUpperCase() ?? '';
  final hanafi = country.isNotEmpty
      ? onboardingHanafiCountries.contains(country)
      : onboardingHanafiLanguages.contains(languageCode);
  return hanafi
      ? (token: 'hanafi', suggested: true)
      : (token: PrayerTimesCalculator.defaultMadhabToken, suggested: false);
}

const List<String> onboardingCommonMethods = [
  'muslimWorldLeague',
  'ummAlQura',
  'egyptian',
  'karachi',
  'northAmerica',
  'turkey',
];

class AsrStep extends StatefulWidget {
  const AsrStep({super.key});

  @override
  State<AsrStep> createState() => _AsrStepState();
}

class _AsrStepState extends State<AsrStep> {
  late final ({String token, bool suggested}) _suggestion = _suggest();
  late String _token = _suggestion.token;
  late String _method = context.read<PrayerTimesCubit>().calculationMethodToken;

  late bool _showMethods = _method != PrayerTimesCalculator.autoMethodToken;
  final _methodsKey = GlobalKey(debugLabel: 'onboarding-methods');

  void _scrollToMethods() {
    final tokens = context.tokens;
    final wait = tokens.motion.of(context, tokens.motion.medium);
    Future<void>.delayed(wait + const Duration(milliseconds: 16), () {
      final target = _methodsKey.currentContext;
      if (!mounted || target == null || !target.mounted) return;
      Scrollable.ensureVisible(
        target,
        duration: tokens.motion.of(context, tokens.motion.medium),
        curve: tokens.motion.standard,
      );
    });
  }

  bool _saving = false;

  /// The place in use: it is saved only once its alerts are scheduled.
  String get _country =>
      context.read<PrayerTimesCubit>().calculationCountryCode;

  ({String token, bool suggested}) _suggest() {
    final cubit = context.read<PrayerTimesCubit>();
    final state = cubit.state;
    final placemarkCountry =
        state is PrayerTimesLoaded && state.placemarks.isNotEmpty
        ? state.placemarks.first.isoCountryCode
        : null;
    return onboardingAsrSuggestion(
      savedToken: cubit.madhabToken,
      countryCode: placemarkCountry ?? (_country.isEmpty ? null : _country),
      languageCode: Localizations.localeOf(context).languageCode,
    );
  }

  DateTime? _asr(Madhab madhab) {
    final cubit = context.read<PrayerTimesCubit>();
    final place = cubit.displayLocation;
    final coordinates = place != null
        ? Coordinates(place.latitude, place.longitude)
        : PrayerTimesCalculator.coordinatesFromCache(
            OnboardingScope.read(context).environment.cache,
          );
    if (coordinates == null) return null;
    try {
      final times = PrayerTimesCalculator.compute(
        coordinates,
        DateTime.now(),
        methodToken: _method,
        countryCode: _country,
        timeZoneName: cubit.prayerTimeZoneId,
        madhab: madhab,
        highLatitudeRule: PrayerTimesCalculator.highLatitudeRuleFromToken(
          cubit.highLatitudeRuleToken,
        ),
        customAngles: cubit.customPrayerAngles,
      );
      return PrayerTimesCalculator.adjustedTimeFor(
        times,
        Prayer.asr,
        cubit.prayerOffsets,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final cubit = context.read<PrayerTimesCubit>();
    final onboarding = context.read<OnboardingCubit>();
    if (_token != cubit.madhabToken ||
        _method != cubit.calculationMethodToken) {
      setState(() => _saving = true);
      try {
        await cubit.savePrayerSettings(
          methodToken: _method,
          madhabToken: _token,
          highLatToken: cubit.highLatitudeRuleToken,
          offsets: cubit.prayerOffsets,
          customAngles: cubit.customPrayerAngles,
        );
      } catch (error) {
        debugPrint('Onboarding calculation not saved: $error');
        if (mounted) showOnboardingError(context);
        return;
      } finally {
        if (mounted) setState(() => _saving = false);
      }
    }
    if (!mounted) return;
    onboarding.next();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final space = context.tokens.space;
    context.watch<PrayerTimesCubit>();
    final format = context.hudaFormat;
    String? today(Madhab madhab) {
      final time = _asr(madhab);
      return time == null
          ? null
          : '${l10n.today}${format.separator}${format.time(time)}';
    }

    final hanafi = _token == 'hanafi';
    final resolved = PrayerTimesCalculator.resolveMethod(
      PrayerTimesCalculator.autoMethodToken,
      _country,
    ).name;
    final others = [
      ...onboardingCommonMethods,
      for (final token in PrayerTimesCalculator.pickerMethodTokens)
        if (token != PrayerTimesCalculator.autoMethodToken &&
            token != 'other' &&
            !onboardingCommonMethods.contains(token))
          token,
    ];
    return OnboardingStepFrame(
      art: OnboardingArt(hanafi: hanafi),
      message: l10n.setupAsrMessage,
      primary: OnboardingAction(
        l10n.continueButton,
        advances: true,
        busyLabel: _saving ? l10n.prayerAlertSaving : null,
        onPressed: _save,
      ),
      children: [
        PetalHeading(l10n.asr),
        SizedBox(height: space.xs),
        OnboardingOptionGrid(
          minTileWidth: 150,
          children: [
            OnboardingOption(
              key: const ValueKey('onboarding-asr-standard'),
              title: l10n.setupAsrStandard,
              subtitle:
                  '${l10n.setupAsrStandardSchools}\n${l10n.setupAsrShadowOnce}',
              detail: today(Madhab.shafi),
              selected: !hanafi,
              badge: _suggestion.suggested && _suggestion.token != 'hanafi'
                  ? l10n.setupSuggested
                  : null,
              onTap: () => setState(
                () => _token = PrayerTimesCalculator.defaultMadhabToken,
              ),
            ),
            OnboardingOption(
              key: const ValueKey('onboarding-asr-hanafi'),
              title: l10n.prayerMadhabHanafi,
              subtitle:
                  '${l10n.setupAsrHanafiNote}\n${l10n.setupAsrShadowTwice}',
              detail: today(Madhab.hanafi),
              selected: hanafi,
              badge: _suggestion.suggested && _suggestion.token == 'hanafi'
                  ? l10n.setupSuggested
                  : null,
              onTap: () => setState(() => _token = 'hanafi'),
            ),
          ],
        ),
        SizedBox(height: space.md),
        PetalHeading(l10n.prayerCalculationMethod),
        SizedBox(height: space.xs),
        OnboardingOption(
          key: const ValueKey('onboarding-method-auto'),
          title: l10n.prayerMethodAuto,
          subtitle: l10n.setupMethodUses(prayerMethodLabel(l10n, resolved)),
          badge: l10n.setupSuggested,
          selected: _method == PrayerTimesCalculator.autoMethodToken,
          onTap: () =>
              setState(() => _method = PrayerTimesCalculator.autoMethodToken),
        ),
        SizedBox(height: space.xs),
        Text(
          l10n.setupCalcMessage,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        SizedBox(height: space.sm),
        HudaCard(
          key: const ValueKey('onboarding-method-change'),
          padding: EdgeInsets.zero,
          onTap: () {
            setState(() => _showMethods = !_showMethods);
            if (!_showMethods) return;
            _scrollToMethods();
          },
          child: Semantics(
            expanded: _showMethods,
            child: HudaSettingsRow(
              icon: Icons.tune_rounded,
              title: l10n.setupMethodOther,
              subtitle: _method == PrayerTimesCalculator.autoMethodToken
                  ? null
                  : prayerMethodLabel(l10n, _method),
              trailing: AnimatedRotation(
                turns: _showMethods ? 0.5 : 0,
                duration: context.tokens.motion.of(
                  context,
                  context.tokens.motion.short,
                ),
                child: const Icon(Icons.expand_more_rounded),
              ),
            ),
          ),
        ),
        HudaStateSwitcher(
          stateKey: _showMethods,
          child: !_showMethods
              ? const SizedBox(width: double.infinity)
              : Padding(
                  key: _methodsKey,
                  padding: EdgeInsets.only(top: space.sm),
                  child: _MethodList(
                    onFocus: _scrollToMethods,
                    tokens: others,
                    selected: _method,
                    onSelected: (token) => setState(() => _method = token),
                  ),
                ),
        ),
      ],
    );
  }
}

class _MethodList extends StatefulWidget {
  const _MethodList({
    required this.onFocus,
    required this.tokens,
    required this.selected,
    required this.onSelected,
  });

  final VoidCallback onFocus;
  final List<String> tokens;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  State<_MethodList> createState() => _MethodListState();
}

class _MethodListState extends State<_MethodList> {
  final _search = TextEditingController();
  final _focus = FocusNode();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (_focus.hasFocus) widget.onFocus();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final space = context.tokens.space;
    final theme = Theme.of(context);
    final query = _query.trim().toLowerCase();
    final shown = [
      for (final token in widget.tokens)
        if (TextUtils.searchMatches(query, [
          prayerMethodLabel(l10n, token),
          token,
        ]))
          token,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey('onboarding-method-search'),
          controller: _search,
          focusNode: _focus,
          onChanged: (value) => setState(() => _query = value),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: l10n.setupMethodSearch,
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).deleteButtonTooltip,
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(() {
                      _search.clear();
                      _query = '';
                    }),
                  ),
          ),
        ),
        SizedBox(height: space.sm),
        HudaStateSwitcher(
          stateKey: shown.isEmpty,
          child: shown.isEmpty
              ? Padding(
                  padding: EdgeInsets.symmetric(vertical: space.md),
                  child: Text(
                    l10n.noResultsFound,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              : OnboardingOptionGrid(
                  minTileWidth: 150,
                  maxColumns: 3,
                  children: [
                    for (final token in shown)
                      OnboardingOption(
                        key: ValueKey('onboarding-method-$token'),
                        title: prayerMethodLabel(l10n, token),
                        selected: widget.selected == token,
                        onTap: () => widget.onSelected(token),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
