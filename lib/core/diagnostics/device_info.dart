import 'dart:io';
import 'dart:ui' as ui;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show appFlavor;
import 'package:package_info_plus/package_info_plus.dart';

import '../services/prayer_time_zone_service.dart';

/// The `app` and `device` blocks of the envelope (plan section 4.1), built for
/// every platform from `device_info_plus` and `package_info_plus`.
///
/// Native-only fields (Vulkan level, GPU, thermal state, ...) come from the
/// Phase 4/5/5b `deviceSnapshot` and stay `null` until then. Nothing here
/// reads the computer name, user name or any identifier.
class DeviceSnapshot {
  const DeviceSnapshot({required this.app, required this.device});

  final Map<String, Object?> app;
  final Map<String, Object?> device;
}

abstract final class DeviceInfoCollector {
  static Future<DeviceSnapshot>? _cached;

  /// The native `deviceSnapshot` (main isolate): Android GPU API levels and
  /// the low-RAM flag, the iOS OS build, Rosetta on macOS: values the plugins
  /// don't expose.
  static Future<Map<String, Object?>?> Function()? nativeSnapshot;

  static Future<DeviceSnapshot> collect() => _cached ??= _collect();

  /// What an event carries when the plugins couldn't answer: the real
  /// platform and channel, nothing else.
  static DeviceSnapshot minimal() => DeviceSnapshot(
    app: <String, Object?>{
      'channel': _channel(),
      'build_source': 'current',
      'build_mode': kProfileMode ? 'profile' : 'release',
    },
    device: <String, Object?>{'platform': platformName},
  );

  @visibleForTesting
  static void debugReset() => _cached = null;

  static Future<DeviceSnapshot> _collect() async {
    final device = await _deviceBlock();
    final app = await _appBlock(device['distribution']);
    return DeviceSnapshot(app: app, device: device);
  }

  static String get platformName {
    if (kIsWeb) return 'web';
    if (Platform.isAndroid) return 'android';
    if (Platform.isIOS) return 'ios';
    if (Platform.isMacOS) return 'macos';
    if (Platform.isWindows) return 'windows';
    if (Platform.isLinux) return 'linux';
    return 'linux';
  }

  static Future<Map<String, Object?>> _appBlock(Object? distribution) async {
    String? version;
    int? build;
    String? installer;
    try {
      final info = await PackageInfo.fromPlatform();
      version = info.version;
      build = int.tryParse(info.buildNumber);
      installer = info.installerStore;
    } catch (_) {}

    final source = Platform.isIOS
        ? iosInstallSource(distribution, installer)
        : (channel: _channel(), installer: installer);
    return <String, Object?>{
      'version': version,
      'build': build,
      // Dart events always run in the build that is reporting them.
      'build_source': 'current',
      'previous_build': null,
      'first_launch_after_update': null,
      'channel': source.channel,
      'installer': source.installer,
      'build_mode': kProfileMode ? 'profile' : 'release',
      'dart': Platform.version.split(' ').first,
    };
  }

  @visibleForTesting
  static ({String channel, String? installer}) iosInstallSource(
    Object? distribution,
    String? installer,
  ) => switch (distribution) {
    'direct' => (channel: 'direct', installer: null),
    'sandbox' => (channel: 'testflight', installer: 'com.apple.testflight'),
    'appstore' => (channel: 'appstore', installer: 'com.apple'),
    _ => (
      channel: installer == 'com.apple.testflight' ? 'testflight' : 'appstore',
      installer: installer,
    ),
  };

  static String _channel() {
    if (kIsWeb) return 'dev';
    if (Platform.isAndroid) {
      return switch (appFlavor) {
        'foss' => 'foss',
        'appgallery' => 'appgallery',
        _ => 'gplay',
      };
    }
    if (Platform.isIOS) return 'appstore';
    if (Platform.isMacOS) return 'macappstore';
    if (Platform.isWindows) {
      return Platform.resolvedExecutable.contains('WindowsApps')
          ? 'msstore'
          : 'direct';
    }
    if (Platform.isLinux) {
      return Platform.environment.containsKey('SNAP') ? 'snap' : 'direct';
    }
    return 'dev';
  }

  static Future<Map<String, Object?>> _deviceBlock() async {
    final device = <String, Object?>{
      'platform': platformName,
      'os_version': null,
      'os_build': null,
      'sdk_int': null,
      'security_patch': null,
      'manufacturer': null,
      'brand': null,
      'model': null,
      'device': null,
      'model_identifier': null,
      'abis': null,
      'arch': null,
      'rosetta': null,
      'physical': null,
      'ram_total_mb': null,
      'low_ram_device': null,
      'vulkan_level': null,
      'gles_version': null,
      'screen': _screen(),
      ..._timezone(),
    };
    if (kIsWeb) return device;
    final plugin = DeviceInfoPlugin();
    try {
      if (Platform.isAndroid) {
        final info = await plugin.androidInfo;
        device
          ..['os_version'] = info.version.release
          ..['os_build'] = info.display
          ..['sdk_int'] = info.version.sdkInt
          ..['security_patch'] = info.version.securityPatch
          ..['manufacturer'] = info.manufacturer
          ..['brand'] = info.brand
          ..['model'] = info.model
          ..['device'] = info.device
          ..['abis'] = info.supportedAbis
          ..['arch'] = _androidArch(info.supportedAbis)
          ..['physical'] = info.isPhysicalDevice
          ..['ram_total_mb'] = info.physicalRamSize
          ..['low_ram_device'] = info.isLowRamDevice;
        await _addNative(device);
      } else if (Platform.isIOS) {
        final info = await plugin.iosInfo;
        device
          ..['os_version'] = info.systemVersion
          ..['manufacturer'] = 'Apple'
          ..['model'] = info.modelName
          ..['model_identifier'] = info.utsname.machine
          ..['physical'] = info.isPhysicalDevice
          ..['ram_total_mb'] = info.physicalRamSize
          ..['arch'] = 'arm64';
      } else if (Platform.isMacOS) {
        final info = await plugin.macOsInfo;
        device
          ..['os_version'] =
              '${info.majorVersion}.${info.minorVersion}.${info.patchVersion}'
          ..['os_build'] = info.osRelease
          ..['manufacturer'] = 'Apple'
          ..['model_identifier'] = info.model
          ..['model'] = info.modelName
          ..['arch'] = info.arch
          ..['physical'] = true
          ..['ram_total_mb'] = info.memorySize ~/ (1024 * 1024);
        await _addNative(device);
      } else if (Platform.isWindows) {
        final info = await plugin.windowsInfo;
        device
          ..['os_version'] =
              '${info.majorVersion}.${info.minorVersion}.${info.buildNumber}'
          ..['os_build'] = info.buildLabEx
          ..['physical'] = null
          ..['ram_total_mb'] = info.systemMemoryInMegabytes
          ..['windows'] = <String, Object?>{
            'display_version': info.displayVersion,
            'build': '${info.buildNumber}',
            'edition': info.editionId,
          };
      } else if (Platform.isLinux) {
        final info = await plugin.linuxInfo;
        device
          ..['os_version'] = info.versionId
          ..['os_build'] = info.buildId
          ..['linux'] = <String, Object?>{
            'distro': info.id,
            'distro_version': info.versionId,
            'desktop': Platform.environment['XDG_CURRENT_DESKTOP'],
            'session': Platform.environment['XDG_SESSION_TYPE'],
            'snap_revision': Platform.environment['SNAP_REVISION'],
          };
      }
    } catch (_) {
      // A plugin that is unavailable here (background isolate, headless
      // engine) leaves the fields null; the event is still worth sending.
    }
    if (Platform.isIOS || Platform.isWindows || Platform.isLinux) {
      await _addNative(device);
    }
    return device;
  }

  /// `vulkan_level` is the hardware Vulkan version (e.g. `0x00403000` = 1.3),
  /// `vulkan_hw_level` the feature level, `gles_version` e.g. `3.2`.
  static Future<void> _addNative(Map<String, Object?> device) async {
    try {
      final native = await nativeSnapshot?.call().timeout(
        const Duration(seconds: 1),
      );
      if (native == null) return;
      if (native['vulkan_version'] is String) {
        device['vulkan_level'] = native['vulkan_version'];
      }
      if (native['vulkan_hw_level'] is int) {
        device['vulkan_hw_level'] = native['vulkan_hw_level'];
      }
      if (native['gles_version'] is String) {
        device['gles_version'] = native['gles_version'];
      }
      if (native['low_ram_device'] is bool) {
        device['low_ram_device'] = native['low_ram_device'];
      }
      // iOS/macOS: `kern.osversion` (e.g. `23A344`, which an OS update
      // changes), `hw.machine`/`hw.model`, Rosetta.
      if (device['os_build'] == null && native['os_build'] is String) {
        device['os_build'] = native['os_build'];
      }
      if (device['model_identifier'] == null &&
          native['model_identifier'] is String) {
        device['model_identifier'] = native['model_identifier'];
      }
      if (native['rosetta'] is bool) device['rosetta'] = native['rosetta'];
      final platform = device['platform'];
      if (platform == 'ios' && native['distribution'] is String) {
        device['distribution'] = native['distribution'];
      }
      if (platform case 'windows' || 'linux') {
        _mergeDesktop(device, native, platform as String);
      }
    } catch (_) {}
  }

  static void _mergeDesktop(
    Map<String, Object?> device,
    Map<String, Object?> native,
    String platform,
  ) {
    final ram = native['ram_total_mb'] ?? native['mem_total_mb'];
    if (ram is int) device['ram_total_mb'] = ram;
    for (final key in ['os_version', 'os_build']) {
      if (native[key] case final String value) device[key] = value;
    }
    final details = native[platform];
    if (details is Map) {
      if (platform == 'linux') {
        // In a strict snap the plugin may see the base image. The native
        // block omits distro fields when the host release file is unreadable.
        device[platform] = Map<String, Object?>.from(details);
        device['os_version'] = details['distro_version'];
        device['os_build'] = null;
      } else {
        final fromPlugin = device[platform];
        device[platform] = <String, Object?>{
          if (fromPlugin is Map) ...Map<String, Object?>.from(fromPlugin),
          ...Map<String, Object?>.from(details),
        };
        if (details['native_arch'] case final String arch) {
          device['arch'] = arch;
        }
      }
    }
  }

  static String? _androidArch(List<String> abis) {
    if (abis.isEmpty) return null;
    final first = abis.first;
    if (first.startsWith('arm64')) return 'arm64';
    if (first.startsWith('armeabi')) return 'arm';
    if (first.startsWith('x86_64')) return 'x64';
    if (first.startsWith('x86')) return 'x86';
    return first;
  }

  static Map<String, Object?> _screen() {
    try {
      final view = ui.PlatformDispatcher.instance.views.firstOrNull;
      if (view == null) return const <String, Object?>{};
      final dpr = view.devicePixelRatio;
      return <String, Object?>{
        'w_dp': (view.physicalSize.width / dpr).round(),
        'h_dp': (view.physicalSize.height / dpr).round(),
        'dpr': dpr,
        'refresh_hz': view.display.refreshRate.round(),
      };
    } catch (_) {
      return const <String, Object?>{};
    }
  }

  /// Device time zone, never the prayer location (plan D7). The IANA name is
  /// only known when the prayer code already resolved it.
  static Map<String, Object?> _timezone() {
    try {
      final now = DateTime.now();
      return <String, Object?>{
        'timezone':
            PrayerTimeZoneService.configuredLocalTimeZoneName ??
            now.timeZoneName,
        'utc_offset_min': now.timeZoneOffset.inMinutes,
      };
    } catch (_) {
      return const <String, Object?>{};
    }
  }
}
