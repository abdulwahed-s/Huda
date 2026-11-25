import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// FOSS serializes each file mutation with withdrawal and checks that it
/// still belongs to the same grant. Other stores run the operation directly.
typedef StorageMutation = Future<T?> Function<T>(FutureOr<T> Function());

Future<T?> mutateStorage<T>(
  StorageMutation? guard,
  FutureOr<T> Function() action,
) async => guard == null ? await action() : guard(action);

final Random _random = Random.secure();

String _suffix() =>
    '$pid-${DateTime.now().microsecondsSinceEpoch}-${_random.nextInt(1 << 32)}';

/// Writes [bytes] to a unique temp file next to [target], flushes it, then
/// renames over [target]. Readers see the old or the new file, never half of
/// one. Unique temp names make concurrent writers in other isolates or
/// processes safe (the last rename wins).
Future<void> writeBytesAtomic(
  File target,
  List<int> bytes, {
  DateTime? modified,
}) async {
  final temp = File('${target.path}.tmp-${_suffix()}');
  try {
    await temp.writeAsBytes(bytes, flush: true);
    if (modified != null) await temp.setLastModified(modified);
    await temp.rename(target.path);
  } catch (_) {
    try {
      if (await temp.exists()) await temp.delete();
    } catch (_) {}
    rethrow;
  }
}

Future<void> writeStringAtomic(File target, String text) =>
    writeBytesAtomic(target, utf8.encode(text));

Future<void> writeJsonAtomic(File target, Object? json) =>
    writeStringAtomic(target, jsonEncode(json));

/// Reads a JSON object, or `null` when the file is absent or unreadable.
Future<Map<String, Object?>?> readJsonObject(File file) async {
  try {
    final decoded = jsonDecode(await file.readAsString());
    if (decoded is Map) return Map<String, Object?>.from(decoded);
  } catch (_) {}
  return null;
}

/// Whether [name] is one of our temp files.
bool isAtomicTemp(String name) => name.contains('.tmp-');
