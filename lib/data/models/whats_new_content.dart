import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show appFlavor;
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/core/utils/platform_utils.dart';
import 'package:huda/core/utils/version_utils.dart';

class WhatsNewFeature {
  final String Function(BuildContext) title;
  final IconData icon;

  const WhatsNewFeature({required this.title, required this.icon});
}

class WhatsNewContent {
  final String version;
  final String Function(BuildContext) title;
  final List<WhatsNewFeature> features;
  final String Function(BuildContext) buttonText;

  const WhatsNewContent({
    required this.version,
    required this.title,
    required this.features,
    required this.buttonText,
  });

  static final Map<String, WhatsNewContent> _versionContent = {
    '1.5.3': WhatsNewContent(
      version: '1.5.3',
      title: (context) => AppLocalizations.of(context)!.whatsNewTitle,
      features: [
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew153Feature1,
          icon: Icons.nightlight_round,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew153Feature2,
          icon: Icons.shield_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew153Feature3,
          icon: Icons.checklist_rounded,
        ),
      ],
      buttonText: (context) =>
          AppLocalizations.of(context)!.whatsNewExploreButton,
    ),
    '2.0.0': WhatsNewContent(
      version: '2.0.0',
      title: (context) => AppLocalizations.of(context)!.whatsNewTitle,
      features: [
        if (PlatformUtils.isMobile)
          WhatsNewFeature(
            title: (context) =>
                AppLocalizations.of(context)!.whatsNew200Feature1,
            icon: Icons.app_blocking_outlined,
          ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew200Feature2,
          icon: Icons.edit_calendar_outlined,
        ),
        if (PlatformUtils.isMobile)
          WhatsNewFeature(
            title: (context) =>
                AppLocalizations.of(context)!.whatsNew200Feature3,
            icon: Icons.alarm_on_outlined,
          ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew200Feature4,
          icon: Icons.auto_awesome_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew200Feature5,
          icon: Icons.bug_report_outlined,
        ),
      ],
      buttonText: (context) => AppLocalizations.of(context)!.gotIt,
    ),
    '3.0.0': WhatsNewContent(
      version: '3.0.0',
      title: (context) => AppLocalizations.of(context)!.whatsNewTitle,
      features: [
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew300Feature1,
          icon: Icons.find_in_page_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew300Feature2,
          icon: Icons.menu_book_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew300Feature3,
          icon: Icons.auto_stories_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew300Feature4,
          icon: Icons.headphones_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew300Feature5,
          icon: Icons.radio_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew300Feature6,
          icon: Icons.access_time_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew300Feature7,
          icon: Icons.auto_awesome_outlined,
        ),
      ],
      buttonText: (context) => AppLocalizations.of(context)!.gotIt,
    ),
    '3.1.0': WhatsNewContent(
      version: '3.1.0',
      title: (context) => AppLocalizations.of(context)!.whatsNewTitle,
      features: [
        if (PlatformUtils.isIOS)
          WhatsNewFeature(
            title: (context) =>
                AppLocalizations.of(context)!.whatsNew310Feature1iOS,
            icon: Icons.access_time_outlined,
          ),
        if (PlatformUtils.isAndroid)
          WhatsNewFeature(
            title: (context) =>
                AppLocalizations.of(context)!.whatsNew310Feature1Android,
            icon: Icons.access_time_outlined,
          ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew310Feature2,
          icon: Icons.auto_awesome_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew310Feature3,
          icon: Icons.bug_report_outlined,
        ),
      ],
      buttonText: (context) => AppLocalizations.of(context)!.gotIt,
    ),
    '3.3.0': WhatsNewContent(
      version: '3.3.0',
      title: (context) => AppLocalizations.of(context)!.whatsNewTitle,
      features: [
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew330Feature1,
          icon: Icons.menu_book_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew330Feature2,
          icon: Icons.bug_report_outlined,
        ),
      ],
      buttonText: (context) => AppLocalizations.of(context)!.gotIt,
    ),
    '3.4.0': WhatsNewContent(
      version: '3.4.0',
      title: (context) => AppLocalizations.of(context)!.whatsNewTitle,
      features: [
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew340Feature1,
          icon: Icons.headphones_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew340Feature2,
          icon: Icons.play_circle_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew340Feature3,
          icon: Icons.menu_book_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew340Feature4,
          icon: Icons.bug_report_outlined,
        ),
      ],
      buttonText: (context) => AppLocalizations.of(context)!.gotIt,
    ),
    '3.5.0': WhatsNewContent(
      version: '3.5.0',
      title: (context) => AppLocalizations.of(context)!.whatsNewTitle,
      features: [
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew350Feature1,
          icon: Icons.text_fields_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew350Feature3,
          icon: Icons.auto_awesome_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew350Feature2,
          icon: Icons.bug_report_outlined,
        ),
      ],
      buttonText: (context) => AppLocalizations.of(context)!.gotIt,
    ),
    '3.7.0': WhatsNewContent(
      version: '3.7.0',
      title: (context) => AppLocalizations.of(context)!.whatsNewTitle,
      features: [
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew370Feature1,
          icon: Icons.access_time_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew370Feature2,
          icon: Icons.explore_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew370Feature3,
          icon: Icons.bug_report_outlined,
        ),
      ],
      buttonText: (context) => AppLocalizations.of(context)!.gotIt,
    ),
    '4.0.0': WhatsNewContent(
      version: '4.0.0',
      title: (context) => AppLocalizations.of(context)!.whatsNewTitle,
      features: [
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew400Feature1,
          icon: Icons.home_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew400Feature2,
          icon: Icons.calendar_month_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew400Feature3,
          icon: Icons.notifications_active_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew400Feature4,
          icon: Icons.palette_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew400Feature5,
          icon: Icons.touch_app_outlined,
        ),
      ],
      buttonText: (context) => AppLocalizations.of(context)!.gotIt,
    ),
    '4.2.0': WhatsNewContent(
      version: '4.2.0',
      title: (context) => AppLocalizations.of(context)!.whatsNewTitle,
      features: [
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew420Feature1,
          icon: Icons.widgets_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew420Feature2,
          icon: Icons.wb_twilight_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew420Feature3,
          icon: Icons.travel_explore_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew420Feature4,
          icon: Icons.history_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew420Feature5,
          icon: Icons.home_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew420Feature6,
          icon: Icons.feedback_outlined,
        ),
      ],
      buttonText: (context) => AppLocalizations.of(context)!.gotIt,
    ),
    '4.3.0': WhatsNewContent(
      version: '4.3.0',
      title: (context) => AppLocalizations.of(context)!.whatsNewTitle,
      features: [
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew430Feature1,
          icon: Icons.notifications_active_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew430Feature2,
          icon: Icons.menu_book_outlined,
        ),
      ],
      buttonText: (context) => AppLocalizations.of(context)!.gotIt,
    ),
    '5.0.0': WhatsNewContent(
      version: '5.0.0',
      title: (context) => AppLocalizations.of(context)!.whatsNewTitle,
      features: [
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew500Feature1,
          icon: Icons.auto_awesome_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew500Feature2,
          icon: Icons.notifications_active_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew500Feature3,
          icon: Icons.mosque_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew500Feature4,
          icon: Icons.menu_book_outlined,
        ),
        if (PlatformUtils.isIOS)
          WhatsNewFeature(
            title: (context) =>
                AppLocalizations.of(context)!.whatsNew500Feature5iOS,
            icon: Icons.alarm_on_outlined,
          ),
        if (PlatformUtils.isAndroid)
          WhatsNewFeature(
            title: (context) =>
                AppLocalizations.of(context)!.whatsNew500Feature5Android,
            icon: Icons.widgets_outlined,
          ),
        if (PlatformUtils.isMacOS || PlatformUtils.isWindows)
          WhatsNewFeature(
            title: (context) =>
                AppLocalizations.of(context)!.whatsNew500Feature5Desktop,
            icon: Icons.schedule_outlined,
          ),
      ],
      buttonText: (context) => AppLocalizations.of(context)!.gotIt,
    ),
    '5.1.0': WhatsNewContent(
      version: '5.1.0',
      title: (context) => AppLocalizations.of(context)!.whatsNewTitle,
      features: [
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew510Feature1,
          icon: Icons.checklist_rounded,
        ),
        if (PlatformUtils.isAndroid)
          WhatsNewFeature(
            title: (context) =>
                AppLocalizations.of(context)!.whatsNew510Feature2Android,
            icon: Icons.rocket_launch_outlined,
          ),
        if (PlatformUtils.isIOS)
          WhatsNewFeature(
            title: (context) =>
                AppLocalizations.of(context)!.whatsNew510Feature2iOS,
            icon: Icons.download_done_outlined,
          ),
        if (PlatformUtils.isAndroid && appFlavor == 'foss')
          WhatsNewFeature(
            title: (context) => AppLocalizations.of(
              context,
            )!.whatsNew510FeatureCrashReportsFoss,
            icon: Icons.bug_report_outlined,
          ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew510Feature3,
          icon: Icons.build_outlined,
        ),
      ],
      buttonText: (context) => AppLocalizations.of(context)!.gotIt,
    ),
    '5.2.0': WhatsNewContent(
      version: '5.2.0',
      title: (context) => AppLocalizations.of(context)!.whatsNewTitle,
      features: [
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew520Feature1,
          icon: Icons.onetwothree_rounded,
        ),
        if (PlatformUtils.isMobile)
          WhatsNewFeature(
            title: (context) =>
                AppLocalizations.of(context)!.whatsNew520Feature2Mobile,
            icon: Icons.widgets_outlined,
          ),
        if (PlatformUtils.isMacOS)
          WhatsNewFeature(
            title: (context) =>
                AppLocalizations.of(context)!.whatsNew520Feature2macOS,
            icon: Icons.widgets_outlined,
          ),
        if (PlatformUtils.isWindows)
          WhatsNewFeature(
            title: (context) =>
                AppLocalizations.of(context)!.whatsNew520Feature2Windows,
            icon: Icons.desktop_windows_outlined,
          ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew520Feature3,
          icon: Icons.timer_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew520Feature4,
          icon: Icons.home_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew520Feature5,
          icon: Icons.build_outlined,
        ),
      ],
      buttonText: (context) => AppLocalizations.of(context)!.gotIt,
    ),
    '5.3.0': WhatsNewContent(
      version: '5.3.0',
      title: (context) => AppLocalizations.of(context)!.whatsNewTitle,
      features: [
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew530Feature1,
          icon: Icons.mail_outline_rounded,
        ),
        if (!PlatformUtils.isLinux)
          WhatsNewFeature(
            title: (context) =>
                AppLocalizations.of(context)!.whatsNew530Feature2,
            icon: Icons.movie_outlined,
          ),
        if (PlatformUtils.isMobile)
          WhatsNewFeature(
            title: (context) =>
                AppLocalizations.of(context)!.whatsNew530Feature3Mobile,
            icon: Icons.palette_outlined,
          ),
        if (PlatformUtils.isDesktop)
          WhatsNewFeature(
            title: (context) =>
                AppLocalizations.of(context)!.whatsNew530Feature3Desktop,
            icon: Icons.palette_outlined,
          ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew530Feature4,
          icon: Icons.person_search_outlined,
        ),
        WhatsNewFeature(
          title: (context) => AppLocalizations.of(context)!.whatsNew530Feature5,
          icon: Icons.speed_rounded,
        ),
      ],
      buttonText: (context) => AppLocalizations.of(context)!.gotIt,
    ),
  };

  static WhatsNewContent? getForVersion(String version) {
    return _versionContent[version];
  }

  static WhatsNewContent? getLatestForVersion(String version) {
    WhatsNewContent? latestContent;

    for (final content in _versionContent.values) {
      if (VersionUtils.isNewer(content.version, version)) continue;

      if (latestContent == null ||
          VersionUtils.isNewer(content.version, latestContent.version)) {
        latestContent = content;
      }
    }

    return latestContent;
  }
}
