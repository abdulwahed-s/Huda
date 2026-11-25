import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'atomic_file.dart';
import 'pipeline_stats.dart';

enum DiagnosticsPlatform { android, ios, macos, windows, linux }

/// The one place that decides where diagnostics live (plan section 3).
///
/// Nothing here may use `getApplicationSupportDirectory()` on Windows: that is
/// the roaming profile. Windows uses `%LOCALAPPDATA%\Huda\Diagnostics` (the
/// existing companion convention), or the native `diagnosticsDir` answer when
/// the runner provides one (step 5b).
abstract final class DiagnosticsPaths {
  static const MethodChannel _channel = MethodChannel(
    'com.aw.huda/diagnostics',
  );

  static Future<Directory?>? _cached;

  /// Pure resolution, so every platform can be tested from any host.
  ///
  /// [nativeDir] is the runner's own answer (Windows/Linux). It wins when it
  /// is present. [supportDirectory] is only read for Android/iOS/macOS.
  static String? pathFor({
    required DiagnosticsPlatform platform,
    required Map<String, String> environment,
    String? supportDirectory,
    String? nativeDir,
  }) {
    final native = nativeDir?.trim();
    if ((platform == DiagnosticsPlatform.windows ||
            platform == DiagnosticsPlatform.linux) &&
        native != null &&
        native.isNotEmpty) {
      return native;
    }
    switch (platform) {
      case DiagnosticsPlatform.android:
      case DiagnosticsPlatform.ios:
      case DiagnosticsPlatform.macos:
        if (supportDirectory == null || supportDirectory.isEmpty) return null;
        return p.join(supportDirectory, 'diagnostics');
      case DiagnosticsPlatform.windows:
        final local = environment['LOCALAPPDATA'];
        if (local == null || local.isEmpty) return null;
        return p.windows.join(local, 'Huda', 'Diagnostics');
      case DiagnosticsPlatform.linux:
        final snapCommon = environment['SNAP_USER_COMMON'];
        if (snapCommon != null && snapCommon.isNotEmpty) {
          return p.posix.join(snapCommon, 'diagnostics');
        }
        final xdg = environment['XDG_DATA_HOME'];
        if (xdg != null && xdg.isNotEmpty) {
          return p.posix.join(xdg, 'huda', 'diagnostics');
        }
        final home = environment['HOME'];
        if (home == null || home.isEmpty) return null;
        return p.posix.join(home, '.local', 'share', 'huda', 'diagnostics');
    }
  }

  static DiagnosticsPlatform? get currentPlatform {
    if (kIsWeb) return null;
    if (Platform.isAndroid) return DiagnosticsPlatform.android;
    if (Platform.isIOS) return DiagnosticsPlatform.ios;
    if (Platform.isMacOS) return DiagnosticsPlatform.macos;
    if (Platform.isWindows) return DiagnosticsPlatform.windows;
    if (Platform.isLinux) return DiagnosticsPlatform.linux;
    return null;
  }

  /// The directory for this process, created on first use. `null` means
  /// diagnostics are unavailable here (web, unknown platform, no usable path).
  static Future<Directory?> resolve() => _cached ??= _resolve();

  @visibleForTesting
  static void debugReset() => _cached = null;

  @visibleForTesting
  static Future<Directory?> resolveDesktop({
    required DiagnosticsPlatform platform,
    required Map<String, String> environment,
    String? nativeDir,
  }) async {
    final fallback = pathFor(platform: platform, environment: environment);
    final preferred = pathFor(
      platform: platform,
      environment: environment,
      nativeDir: nativeDir,
    );
    if (preferred == null) return null;
    final directory = Directory(preferred);
    try {
      await directory.create(recursive: true);
    } on FileSystemException {
      if (fallback == null || fallback == preferred) rethrow;
      return Directory(fallback).create(recursive: true);
    }
    if (fallback != null && fallback != preferred) {
      final source = Directory(fallback);
      if (await source.exists()) {
        try {
          final sameDirectory = await FileSystemEntity.identical(
            source.path,
            directory.path,
          );
          if (!sameDirectory) await _migrateDesktopDirectory(source, directory);
        } on FileSystemException {
          // Leave unresolved items in the fallback for the next launch.
          // The native inbox can continue to drain from its actual path.
        }
      }
    }
    return directory;
  }

  /// Clear both desktop spellings without migrating data into the active
  /// directory first. In a shared native root, leave the inbox and its lock
  /// to the native discard call so it can retire records under its own lock.
  static Future<void> wipe({bool strict = false}) async {
    final platform = currentPlatform;
    if (platform == null) return;
    if (platform == DiagnosticsPlatform.windows ||
        platform == DiagnosticsPlatform.linux) {
      final native = await _nativeDiagnosticsDir();
      await wipeDesktop(
        platform: platform,
        environment: Platform.environment,
        nativeDir: native,
      );
      return;
    }
    final path = pathFor(
      platform: platform,
      environment: Platform.environment,
      supportDirectory: (await getApplicationSupportDirectory()).path,
    );
    if (path != null) await deleteContents(Directory(path), strict: strict);
  }

  @visibleForTesting
  static Future<void> wipeDesktop({
    required DiagnosticsPlatform platform,
    required Map<String, String> environment,
    String? nativeDir,
  }) async {
    final preferred = pathFor(
      platform: platform,
      environment: environment,
      nativeDir: nativeDir,
    );
    final fallback = pathFor(platform: platform, environment: environment);
    if (preferred == null) return;
    final root = Directory(preferred);
    const nativeFiles = {'inbox', '.linux-inbox-lock', 'windows_cursor.json'};
    await deleteContents(root, preserve: nativeFiles);
    if (fallback == null || fallback == preferred) return;
    final old = Directory(fallback);
    if (!await old.exists()) return;
    final oldPath = await old.resolveSymbolicLinks();
    if (await root.exists()) {
      final rootPath = await root.resolveSymbolicLinks();
      if (oldPath == rootPath || p.isWithin(rootPath, oldPath)) return;
      // The native answer can be nested under the fallback. Keep the path
      // to that directory while deleting the fallback's other contents.
      if (p.isWithin(oldPath, rootPath)) {
        var directory = oldPath;
        for (final part in p.split(p.relative(rootPath, from: oldPath))) {
          await deleteContents(Directory(directory), preserve: {part});
          directory = p.join(directory, part);
        }
        return;
      }
    }
    await deleteContents(old);
  }

  static Future<void> deleteContents(
    Directory? root, {
    Set<String> preserve = const {},
    bool strict = false,
  }) async {
    if (root == null) return;
    FileSystemException? failure;
    try {
      await for (final entity in root.list(followLinks: false)) {
        if (preserve.contains(p.basename(entity.path))) continue;
        try {
          await entity.delete(recursive: true);
        } on FileSystemException catch (e) {
          failure ??= e;
        }
      }
    } on PathNotFoundException {
      return;
    }
    if (strict && failure != null) throw failure;
  }

  static final _migrationClaim = RegExp(r'\.migration-claim-[0-9a-f-]{36}$');

  static Future<void> _migrateDesktopDirectory(
    Directory source,
    Directory target,
  ) async {
    final resolvedSource = await source.resolveSymbolicLinks();
    final resolvedTarget = await target.resolveSymbolicLinks();
    final nested = p.isWithin(resolvedSource, resolvedTarget)
        ? p.relative(resolvedTarget, from: resolvedSource)
        : null;

    // When the target is nested inside the fallback, skip its subtree before
    // listing it. The same check works if either path resolves through a link.
    Future<List<File>> collect(Directory directory) async {
      final files = <File>[];
      await for (final entity in directory.list(followLinks: false)) {
        final relative = p.relative(entity.path, from: source.path);
        if (relative == nested) continue;
        if (entity is Directory) {
          files.addAll(await collect(entity));
        } else if (entity is File && !isAtomicTemp(entity.path)) {
          files.add(entity);
        }
      }
      return files;
    }

    final stats = PipelineStats(target);
    // Copy any fallback counters before recording the move.
    final files = await collect(source);
    String relativeOf(File file) => p.relative(
      file.path.replaceFirst(_migrationClaim, ''),
      from: source.path,
    );
    files.sort((a, b) {
      final left = relativeOf(a);
      final right = relativeOf(b);
      if (left == right) return a.path.compareTo(b.path);
      if (left == PipelineStats.fileName) return -1;
      if (right == PipelineStats.fileName) return 1;
      return left.compareTo(right);
    });
    var counted = false;
    for (final file in files) {
      final relative = relativeOf(file);
      final bytes = await file.readAsBytes();
      final digest = sha256.convert(bytes);
      final modified = await file.lastModified();
      var destination = File(p.join(target.path, relative));
      final type = await FileSystemEntity.type(
        destination.path,
        followLinks: false,
      );
      if (type == FileSystemEntityType.file) {
        if (await FileSystemEntity.identical(file.path, destination.path)) {
          continue;
        }
        if (digest != sha256.convert(await destination.readAsBytes())) {
          if (p.dirname(relative) == 'inbox') {
            // Native collectors accept a numeric suffix on a record name.
            final suffix = int.parse(
              digest.toString().substring(0, 14),
              radix: 16,
            );
            final name = p.basenameWithoutExtension(relative);
            destination = File(
              p.join(target.path, 'inbox', '$name-$suffix.json'),
            );
          } else {
            // Singleton state and outbox IDs already belong to the preferred
            // install. Preserve the conflicting bytes under their own hash.
            destination = File(
              p.join(target.path, 'migration_conflicts', '$digest', relative),
            );
          }
        }
      } else if (type != FileSystemEntityType.notFound) {
        throw FileSystemException(
          'Cannot migrate diagnostics file',
          destination.path,
        );
      }
      if (await destination.exists()) {
        if (digest != sha256.convert(await destination.readAsBytes())) {
          throw FileSystemException(
            'Conflicting diagnostics file',
            destination.path,
          );
        }
      } else {
        await destination.parent.create(recursive: true);
        await writeBytesAtomic(destination, bytes, modified: modified);
      }
      if (!counted) {
        if (!await stats.recordDirectoryMigration()) {
          throw FileSystemException(
            'Cannot count diagnostics migration',
            target.path,
          );
        }
        counted = true;
      }

      // Claim the path atomically before deleting. If a concurrent atomic
      // writer replaced it, the claim holds that replacement for the next
      // pass. A writer after the claim leaves its new file at the old path.
      final claim = _migrationClaim.hasMatch(file.path)
          ? file
          : await file.rename(
              '${file.path}.migration-claim-${const Uuid().v4()}',
            );
      if (digest == sha256.convert(await claim.readAsBytes())) {
        await claim.delete();
      }
    }
  }

  static Future<Directory?> _resolve() async {
    try {
      final platform = currentPlatform;
      if (platform == null) return null;
      if (platform == DiagnosticsPlatform.windows ||
          platform == DiagnosticsPlatform.linux) {
        return await resolveDesktop(
          platform: platform,
          environment: Platform.environment,
          nativeDir: await _nativeDiagnosticsDir(),
        );
      }
      String? support;
      if (platform == DiagnosticsPlatform.android ||
          platform == DiagnosticsPlatform.ios ||
          platform == DiagnosticsPlatform.macos) {
        support = (await getApplicationSupportDirectory()).path;
      }
      final path = pathFor(
        platform: platform,
        environment: Platform.environment,
        supportDirectory: support,
      );
      if (path == null) return null;
      final directory = Directory(path);
      await directory.create(recursive: true);
      if (platform == DiagnosticsPlatform.ios ||
          platform == DiagnosticsPlatform.macos) {
        // Principle 10: the whole directory (outbox, sessions, `install_id`,
        // the native inbox) is left out of iCloud and Time Machine backups.
        // Not awaited: the channel runs behind native `prepare()` on its
        // serial queue, and native sets it at every launch anyway.
        unawaited(_excludeFromBackup(directory.path));
      }
      return directory;
    } catch (_) {
      // Retry on the next call: the plugin may simply not be ready yet.
      _cached = null;
      return null;
    }
  }

  /// iOS/macOS: `isExcludedFromBackup` on [path] (native also sets it at
  /// every launch). No answer (a background engine has no channel) is fine.
  static Future<void> _excludeFromBackup(String path) async {
    try {
      await _channel
          .invokeMethod<bool>('excludeFromBackup', <String, Object?>{
            'path': path,
          })
          .timeout(const Duration(seconds: 2));
    } catch (_) {}
  }

  /// Steps 4 to 5b add the native method. Until then (or in an isolate with
  /// no channel) the answer is "none", never an error.
  static Future<String?> _nativeDiagnosticsDir() async {
    try {
      return await _channel
          .invokeMethod<String>('diagnosticsDir')
          .timeout(const Duration(seconds: 2));
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }
}
