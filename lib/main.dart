import 'dart:async';
import 'dart:io' show Platform;
import 'dart:ui';

import 'package:dart_pdf_editor_assets/dart_pdf_editor_assets.dart';
import 'package:flutter/foundation.dart' show kIsWeb, LicenseRegistry;
import 'package:flutter/widgets.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:huda/core/diagnostics/crash_reporter.dart';
import 'package:huda/core/diagnostics/diagnostics_lab.dart';
import 'package:huda/core/diagnostics/iphone_lab_network.dart';
import 'package:huda/core/services/huda_android_geolocator.dart';
import 'package:huda/core/services/share_font_licenses.dart';
import 'package:huda/core/theme/huda_system_ui.dart';
import 'package:huda/presentation/screens/bootstrapper.dart';

void main() {
  installIPhoneLabNetworkGuard();
  runZonedGuarded(() {
    WidgetsFlutterBinding.ensureInitialized();
    CrashReporter.initializeMain();
    registerBundledEditorAssets();
    LicenseRegistry.addLicense(shareFontLicenses);
    unawaited(HudaSystemUi.enableEdgeToEdge());

    if (!kIsWeb && Platform.isAndroid) {
      GeolocatorPlatform.instance = HudaAndroidGeolocator();
    }

    FlutterError.onError = (FlutterErrorDetails details) {
      FlutterError.presentError(details);
      if (details.silent) return;

      debugPrint('FlutterError: ${details.exceptionAsString()}');
      CrashReporter.report(
        details.exception,
        details.stack,
        source: 'flutter',
        flutterLibrary: details.library,
      );
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      debugPrint('Uncaught platform error: $error');
      CrashReporter.report(error, stack, source: 'platform');
      return true;
    };

    runApp(const Bootstrapper());
    if (diagnosticsLabEnabled) DiagnosticsLabConfig.scheduleIPhoneJetsam();
  }, (error, stack) {
    debugPrint('Uncaught zone error: $error');
    CrashReporter.report(error, stack, source: 'zone');
  });
}
