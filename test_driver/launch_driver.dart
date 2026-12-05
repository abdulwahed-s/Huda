import 'dart:io';

import 'package:integration_test/integration_test_driver.dart';

Future<void> main() => integrationDriver(
  responseDataCallback: (data) async {
    final expected = Platform.environment['HUDA_EXPECT_LAUNCH_CASE'];
    if (expected == null || data?['launchCase'] != expected) {
      throw StateError(
        'Expected launch case $expected, got ${data?['launchCase']}',
      );
    }
  },
);
