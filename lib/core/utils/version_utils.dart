class VersionUtils {
  static bool isNewer(String a, String b) {
    final aParts = _parse(a);
    final bParts = _parse(b);
    if (aParts == null || bParts == null) return false;
    final maxLen = aParts.length > bParts.length
        ? aParts.length
        : bParts.length;

    for (var i = 0; i < maxLen; i++) {
      final av = i < aParts.length ? aParts[i] : 0;
      final bv = i < bParts.length ? bParts[i] : 0;
      if (av > bv) return true;
      if (av < bv) return false;
    }
    return false;
  }

  static final _version = RegExp(
    r'^([0-9]+(?:\.[0-9]+)*)(?:-[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?(?:\+[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?$',
  );

  static List<int>? _parse(String version) {
    final core = _version.firstMatch(version.trim())?.group(1);
    if (core == null) return null;
    final parts = core.split('.').map(int.tryParse).toList();
    return parts.contains(null) ? null : parts.cast<int>();
  }
}
