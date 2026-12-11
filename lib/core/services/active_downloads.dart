/// Downloads in progress anywhere in the app, so quitting on macOS can warn
/// before cutting them off. Download calls are wrapped in [track].
abstract final class ActiveDownloads {
  static int _count = 0;

  static bool get any => _count > 0;

  static Future<T> track<T>(Future<T> Function() download) async {
    _count++;
    try {
      return await download();
    } finally {
      _count--;
    }
  }
}
