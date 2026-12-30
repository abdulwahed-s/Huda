import 'dart:io';

/// Where the file at [path] really is, for handing it to another program.
///
/// The Store (MSIX) version's AppData is private: Windows keeps the files in
/// the package's own folder, and only Huda sees them at the usual path. The
/// video player, File Explorer and toasts need the real one. The installed
/// (EXE) version and other platforms get [path] back.
Future<String> windowsRealPath(String path) async {
  if (!Platform.isWindows) return path;
  try {
    return await File(path).resolveSymbolicLinks();
  } on FileSystemException {
    return path;
  }
}
