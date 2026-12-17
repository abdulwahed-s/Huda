import 'package:flutter_test/flutter_test.dart';
import 'package:huda/core/services/desktop_quit_state.dart';
import 'package:huda/core/services/windows_prayer_experience.dart';
import 'package:huda/core/services/windows_prayer_taskbar_bridge.dart';
import 'package:huda/presentation/widgets/windows_exit/windows_exit_dialog.dart';

void main() {
  const focus = WindowsPrayerExperience(
    configured: true,
    mode: WindowsPrayerReminderMode.focus,
    focusAudio: true,
  );
  final until = DateTime.utc(2026, 12, 20);

  test('Exit lists the prayer effects, notifications and the taskbar', () {
    expect(
      windowsExitLosses(
        exit: true,
        experience: focus,
        state: const DesktopQuitState(),
        notificationsUntil: until,
      ),
      [
        WindowsExitLoss.focus,
        WindowsExitLoss.adhan,
        WindowsExitLoss.notifications,
        WindowsExitLoss.taskbar,
      ],
    );
  });

  test('Silent prayers only lose the taskbar countdown', () {
    expect(
      windowsExitLosses(
        exit: true,
        experience: const WindowsPrayerExperience(configured: true),
        state: const DesktopQuitState(),
      ),
      [WindowsExitLoss.taskbar],
    );
  });

  test('Prayers that are off do not count', () {
    final off = WindowsPrayerExperience(
      configured: true,
      overrides: {
        for (final key in windowsPrayerKeys)
          key: const WindowsPrayerOverride(off: true),
      },
      mode: WindowsPrayerReminderMode.focus,
    );
    expect(
      windowsExitLosses(
        exit: true,
        experience: off,
        state: const DesktopQuitState(),
      ),
      [WindowsExitLoss.taskbar],
    );
  });

  test('The close button only names the app\'s own audio and downloads', () {
    expect(
      windowsExitLosses(
        exit: false,
        experience: focus,
        state: const DesktopQuitState(),
        notificationsUntil: until,
      ),
      isEmpty,
    );
    expect(
      windowsExitLosses(
        exit: false,
        experience: focus,
        state: const DesktopQuitState(audio: 'radio', downloads: true),
      ),
      [WindowsExitLoss.radio, WindowsExitLoss.downloads],
    );
    expect(
      windowsExitLosses(
        exit: false,
        experience: focus,
        state: const DesktopQuitState(audio: 'other'),
      ),
      [WindowsExitLoss.audio],
    );
  });

  test('Ask before exiting is on unless turned off, and round-trips', () {
    expect(const WindowsPrayerTaskbarPreferences().confirmExit, isTrue);
    expect(
      WindowsPrayerTaskbarPreferences.fromMap(const {}).confirmExit,
      isTrue,
    );
    final off = const WindowsPrayerTaskbarPreferences().copyWith(
      confirmExit: false,
    );
    expect(off.toMap()['confirmExit'], isFalse);
    expect(
      WindowsPrayerTaskbarPreferences.fromMap(off.toMap()).confirmExit,
      isFalse,
    );
  });
}
