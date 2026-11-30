import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:huda/core/diagnostics/breadcrumbs.dart';
import 'package:huda/core/diagnostics/crash_reporter.dart';
import 'package:huda/core/diagnostics/diagnostics_lab.dart';
import 'package:huda/core/diagnostics/iphone_lab_network.dart';
import 'package:huda/core/services/prayer_display_snapshot.dart';
import 'package:huda/core/services/prayer_location_monitor.dart';
import 'package:huda/core/services/prayer_location_time_zone_service.dart';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/notifications/notification_orchestrator.dart';
import 'package:huda/core/notifications/reminder_model.dart';
import 'package:huda/core/services/prayer_notification_background_scheduler.dart';
import 'package:huda/core/services/prayer_notification_models.dart';
import 'package:huda/core/services/prayer_notification_scheduler.dart';
import 'package:huda/core/services/prayer_location_coordinator.dart';
import 'package:huda/core/services/prayer_location_generation.dart';
import 'package:huda/core/services/prayer_location_repository.dart';
import 'package:workmanager/workmanager.dart';

const String dailyTaskKey =
    PrayerNotificationBackgroundScheduler.legacyTaskName;

@pragma('vm:entry-point')
void callbackDispatcher() {
  installIPhoneLabNetworkGuard();
  Workmanager().executeTask((task, inputData) {
    if (diagnosticsLabEnabled &&
        (task == DiagnosticsLabConfig.task ||
            task == DiagnosticsLabConfig.asyncTask)) {
      return _runLabTask(task);
    }
    return guardBackgroundTask(task, () async {
      WidgetsFlutterBinding.ensureInitialized();
      // `return await` matters: without `await` the surrounding catch only
      // sees synchronous throws and async failures escape unreported.
      switch (task) {
        case PrayerNotificationBackgroundScheduler.taskName:
        case PrayerNotificationBackgroundScheduler.legacyTaskName:
        case PrayerNotificationBackgroundScheduler.iosIdentifier:
          return await _reconcilePrayerNotifications();
        case 'reconcilePrayerLocationCandidate':
          return await _reconcilePrayerLocationCandidate(inputData);
        case 'renewAthkarNotifications':
        case 'retryAthkarScheduling':
          return await _renewAthkar();
        default:
          debugPrint('Unknown Workmanager task: $task');
          return true;
      }
    });
  });
}

Future<bool> _runLabTask(String task) async {
  await guardBackgroundTask(task, () async {
    WidgetsFlutterBinding.ensureInitialized();
    if (task == DiagnosticsLabConfig.asyncTask) {
      return await DiagnosticsLabConfig.throwAsync();
    }
    throw StateError('Lab one-off WorkManager failure');
  });
  // WorkManager maps false to retry. This lab job must run just once.
  return true;
}

/// A task that ran at least this long skips the post-task send.
const Duration _longTask = Duration(seconds: 20);

/// Runs a background [body] so every failure is reported and none is lost.
///
/// WorkManager may run a task in a headless engine, where `main.dart`'s zone
/// and handlers do not exist, or in-process on the main engine (workmanager
/// 0.9.3). So "background" is "the main-isolate flag is unset", and the
/// platform handler is only replaced in a headless engine.
///
/// Reports through `CrashReporter` (mechanism `background_isolate`), waits for
/// the outbox write, then flushes with a 5 s budget when headless: the sender
/// needs no Supabase, and people who rely on background adhan rarely open the
/// app. Returns `false` when [body] threw.
Future<bool> guardBackgroundTask(String task, Future<bool> Function() body) {
  final completer = Completer<bool>();
  final headless = !CrashReporter.isMainIsolate;
  if (headless) {
    PlatformDispatcher.instance.onError = (error, stack) {
      CrashReporter.report(
        error,
        stack,
        mechanism: Mechanism.backgroundIsolate,
      );
      return true;
    };
  }
  runZonedGuarded(
    () async {
      var succeeded = false;
      final clock = Stopwatch()..start();
      try {
        try {
          Breadcrumbs.add('background', 'task $task started');
          if (headless) await CrashReporter.backgroundSessionStarted(task);
          succeeded = await body();
          Breadcrumbs.add('background', 'task $task finished ok=$succeeded');
        } catch (error, stackTrace) {
          // Nothing in here may throw: the task must always complete.
          try {
            debugPrint('Workmanager task $task failed: $error');
            Breadcrumbs.add('background', 'task $task failed');
            await CrashReporter.reportAndWait(
              error,
              stackTrace,
              mechanism: Mechanism.backgroundIsolate,
            );
            debugPrintStack(stackTrace: stackTrace);
          } catch (_) {}
        }
        try {
          await CrashReporter.awaitPendingWrites(
            timeout: const Duration(seconds: 2),
          );
          // Nothing queued is a cheap no-op inside flush. A task that already
          // ran long (an iOS BGTask is close to its limit) doesn't send.
          if (headless && clock.elapsed < _longTask) {
            await CrashReporter.flushWithBudget();
          }
        } catch (_) {}
      } finally {
        if (headless) await CrashReporter.backgroundSessionEnded(succeeded);
        if (!completer.isCompleted) completer.complete(succeeded);
      }
    },
    (error, stackTrace) {
      // An async error nobody awaited. Report it; the task result stands.
      CrashReporter.report(
        error,
        stackTrace,
        mechanism: Mechanism.backgroundIsolate,
      );
    },
  );
  return completer.future;
}

Future<bool> _reconcilePrayerLocationCandidate(
  Map<String, dynamic>? inputData,
) async {
  final cache = CacheHelper();
  await cache.init();
  const key = 'prayer_location_native_candidate_v1';
  final raw = cache.getDataString(key: key);
  final repository = PrayerLocationRepository(cacheHelper: cache);
  final scheduler = PrayerNotificationScheduler(
    cacheHelper: cache,
    locationRepository: repository,
  );
  if (raw == null || raw.isEmpty) {
    final result = await scheduler.reconcile(
      reason: inputData?['reason']?.toString() ?? 'native-system-change',
      force: true,
    );
    return result.isSuccess ||
        result.status == PrayerScheduleStatus.locationUnavailable;
  }

  if (cache.getData(key: 'prayer_background_travel_enabled') != true) {
    await PrayerLocationMonitor.consumeNativeCandidate(raw);
    return true;
  }

  try {
    final decoded = jsonDecode(raw);
    if (decoded is! Map || decoded['schemaVersion'] != 1) {
      await repository.updateIssues(add: {PrayerWorkflowIssue.nativeCandidate});
      await PrayerLocationMonitor.consumeNativeCandidate(raw);
      return true;
    }
    double? number(String field) {
      final value = decoded[field];
      if (value is! num) return null;
      final result = value.toDouble();
      return result.isFinite ? result : null;
    }

    final latitude = number('latitude');
    final longitude = number('longitude');
    final accuracy = number('accuracyMeters');
    final capturedAt = DateTime.tryParse(
      decoded['capturedAtUtc']?.toString() ?? '',
    );
    if (latitude == null ||
        longitude == null ||
        accuracy == null ||
        capturedAt == null ||
        !capturedAt.isUtc) {
      await repository.updateIssues(add: {PrayerWorkflowIssue.nativeCandidate});
      await PrayerLocationMonitor.consumeNativeCandidate(raw);
      return true;
    }
    final metadata = PrayerLocationMetadata(
      countryCode: decoded['countryCode']?.toString(),
    );
    final source =
        decoded['source']?.toString() ==
            PrayerLocationSource.iosSignificantChange.name
        ? PrayerLocationSource.iosSignificantChange
        : PrayerLocationSource.androidBackground;
    final coordinator = PrayerLocationCoordinator(
      cacheHelper: cache,
      repository: repository,
      activator: scheduler,
      timeZoneResolver: PrayerLocationTimeZoneService.resolveExact,
      metadataResolver: (_, _) async => metadata,
    );
    final result = await coordinator.submit(
      fix: PrayerLocationFix(
        latitude: latitude,
        longitude: longitude,
        capturedAtUtc: capturedAt,
        accuracyMeters: accuracy,
      ),
      mode: PrayerLocationMode.automatic,
      source: source,
      reason:
          inputData?['reason']?.toString() ?? '${source.name}-queued-candidate',
      suppliedMetadata: metadata,
    );
    if (result.activated ||
        result.status == PrayerLocationUpdateStatus.ignoredInsignificant) {
      await cache.saveData(
        key: 'prayer_location_last_validation_ms',
        value: DateTime.now().millisecondsSinceEpoch,
      );
    }
    await cache.reload();
    final latest = cache.getDataString(key: key);
    final retryable = _retryableLocationStatus(result.status);
    if (latest == raw && !retryable) {
      if (await PrayerLocationMonitor.consumeNativeCandidate(raw)) {
        await repository.updateIssues(
          remove: {PrayerWorkflowIssue.nativeCandidate},
        );
      }
    } else if (retryable) {
      await repository.updateIssues(add: {PrayerWorkflowIssue.nativeCandidate});
    }
    return !retryable;
  } catch (error, stackTrace) {
    CrashReporter.recordHandled(
      error,
      stackTrace,
      reason: 'prayer_native_candidate_failed',
    );
    try {
      await repository.updateIssues(add: {PrayerWorkflowIssue.nativeCandidate});
    } catch (_) {}
    debugPrint('Native prayer candidate recovery failed: $error');
    return false;
  }
}

Future<bool> _reconcilePrayerNotifications() async {
  final cache = CacheHelper();
  await cache.init();
  const candidateKey = 'prayer_location_native_candidate_v1';
  if ((cache.getDataString(key: candidateKey) ?? '').isNotEmpty) {
    return _reconcilePrayerLocationCandidate(const {
      'reason': 'background-refresh-candidate-recovery',
    });
  }
  final result = await PrayerNotificationScheduler(
    cacheHelper: cache,
  ).reconcile(reason: 'background-refresh');
  return result.isSuccess ||
      result.status == PrayerScheduleStatus.locationUnavailable ||
      result.status == PrayerScheduleStatus.permissionDenied ||
      result.message == PrayerNotificationScheduler.verificationPendingMessage;
}

bool _retryableLocationStatus(PrayerLocationUpdateStatus status) =>
    status == PrayerLocationUpdateStatus.timeZoneUnavailable ||
    status == PrayerLocationUpdateStatus.deferredCountry ||
    status == PrayerLocationUpdateStatus.degraded ||
    status == PrayerLocationUpdateStatus.failed;

Future<bool> _renewAthkar() async {
  final cache = CacheHelper();
  await cache.init();
  if (cache.getData(key: 'randomAthkar') != true) return true;
  // An incomplete sync registers its own retry task.
  await NotificationOrchestrator(cache: cache).syncNow(
    'athkar-background-renewal',
    categories: {ReminderCategory.randomAthkar},
  );
  return true;
}
