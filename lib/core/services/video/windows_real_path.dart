import 'dart:io';

Future<String> windowsRealPath(String path) async {
  if (!Platform.isWindows) return path;
  try {
    return await File(path).resolveSymbolicLinks();
  } on FileSystemException {
    return path;
  }
}
