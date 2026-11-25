import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart' show PlatformException;

import 'dart_stack.dart';

// ---------------------------------------------------------------------------
// Vocabulary (plan sections 4.1 and 4.2)
// ---------------------------------------------------------------------------

abstract final class Mechanism {
  static const String dartZone = 'dart_zone';
  static const String flutterError = 'flutter_error';
  static const String platformDispatcher = 'platform_dispatcher';
  static const String backgroundIsolate = 'background_isolate';
  static const String handled = 'handled';

  /// A foreground session that ended with no OS record and no clean exit
  /// (the unclean-exit heuristic, plan Phase 2 item 2).
  static const String uncleanExit = 'unclean_exit';

  /// Maps the legacy `source:` strings that `main.dart` already passes.
  static String fromSource(String source) => switch (source) {
    'zone' => dartZone,
    'flutter' => flutterError,
    'platform' => platformDispatcher,
    'background' => backgroundIsolate,
    'handled' => handled,
    _ => dartZone,
  };
}

abstract final class EventKind {
  static const String nativeCrash = 'native_crash';
  static const String dotnetCrash = 'dotnet_crash';
  static const String jvmCrash = 'jvm_crash';
  static const String nsException = 'ns_exception';
  static const String anr = 'anr';
  static const String oom = 'oom';
  static const String nativeHandled = 'native_handled';
  static const String watchdog = 'watchdog';
  static const String hang = 'hang';
  static const String abnormalExit = 'abnormal_exit';
  static const String flutterUiError = 'flutter_ui_error';
  static const String dartError = 'dart_error';
  static const String backgroundError = 'background_error';
  static const String handled = 'handled';

  static const Set<String> all = {
    nativeCrash,
    dotnetCrash,
    jvmCrash,
    nsException,
    anr,
    oom,
    nativeHandled,
    watchdog,
    hang,
    abnormalExit,
    flutterUiError,
    dartError,
    backgroundError,
    handled,
  };
}

abstract final class Severity {
  static const String fatal = 'fatal';
  static const String ui = 'ui';
  static const String error = 'error';
  static const String hang = 'hang';
  static const String handled = 'handled';
  static const String benign = 'benign';

  static const Set<String> all = {fatal, ui, error, hang, handled, benign};

  /// Higher is worse. Used for eviction order and `min_severity` filtering.
  static int rank(String severity) => switch (severity) {
    fatal => 5,
    ui => 4,
    error => 3,
    hang => 2,
    handled => 1,
    _ => 0,
  };
}

abstract final class BenignTag {
  static const String lifecycleRace = 'lifecycle_race';
  static const String network = 'network';
  static const String userCancel = 'user_cancel';
}

// ---------------------------------------------------------------------------
// Scrubbing (plan section 4.4). Same rules as the server; the shared vectors in
// tools/crash/fixtures/scrub_vectors.json keep the two from drifting.
// ---------------------------------------------------------------------------

class ScrubResult {
  const ScrubResult(this.text, this.rules);
  final String text;
  final Set<String> rules;
}

class _ScrubRule {
  const _ScrubRule(this.name, this.apply);
  final String name;

  /// Returns the rewritten text. [route] is true for strings that are app
  /// routes (`/home/mushaf`), where path-looking text must be left alone.
  final String Function(String input, bool route) apply;
}

String _regexRule(String input, RegExp pattern, String replacement) =>
    input.replaceAll(pattern, replacement);

final RegExp _formatSource = RegExp(
  r'((?:^|\n)(?:\[[^\]\n]*\]\s*)?FormatException[^\n]*)(?:\n(?!#\d)(?!<asynchronous)[^\n]+)+',
);
final RegExp _jwt = RegExp(
  r'\beyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]*',
);
final RegExp _bearer = RegExp(r'\b[Bb]earer\s+[A-Za-z0-9._~+/=-]+');
// A URL scheme, starting where a run of scheme characters starts. At least
// two characters: `D://Work/x.pdf` is a drive, not a URL.
final RegExp _urlScheme = RegExp(
  r'(?<![A-Za-z0-9+.\-])[A-Za-z][A-Za-z0-9+.\-]+://',
);
final RegExp _credentialPair = RegExp(
  r'\b(apikey|api_key|access_token|refresh_token|token|key|secret|password|passwd|auth)=[^&\s"'
  "'"
  r'<>)]+',
  caseSensitive: false,
);
// `user:password@` (or `user@`) in a URL's authority. The scheme starts where
// its run of characters starts, so a long run is scanned once. A `user@` has
// no `/` or blank; a `user:password@` may have them in the password (at most
// 64 characters each), but not a port (`host:8080/a@b` keeps its host).
final RegExp _urlUserinfo = RegExp(
  r'(?<![A-Za-z0-9+.\-])([A-Za-z][A-Za-z0-9+.\-]+://)(?:[^/?#@\s"'
  "'"
  r'<>\\]+|[^/?#@\s:"'
  "'"
  r'<>\\]{1,64}:(?!\d+(?:[/?#\s]|$))[^@\n\r\t"'
  "'"
  r'<>\\]{0,64})@',
);
final RegExp _credentialJson = RegExp(
  r'"(apikey|api_key|access_token|refresh_token|token|secret|password|passwd|authorization)"\s*:\s*"[^"]*"',
  caseSensitive: false,
);
// The local part starts where its run of characters starts: without the
// lookbehind a long run with no `@` is rescanned from every position (O(n²)).
final RegExp _email = RegExp(
  r'(?<![A-Za-z0-9._%+-])[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}',
);
final RegExp _sid = RegExp(r'\bS-1-5-21(?:-\d+){3,}\b');
final RegExp _decimal = RegExp(r'(?<![\w.])-?\d+\.\d{4,}(?!\w|\.\d)');

// ---------------------------------------------------------------------------
// Paths: the `app_path`, `home_path` and `user_file` rules. The same rules are
// written out in tools/crash/fixtures/README.md for the server port, and the
// shared vectors pin them.
// ---------------------------------------------------------------------------

/// Not preceded by a character that continues a word or a URL path, so
/// `example.com/Users/x` and `package:huda/Users/x.dart` are not home paths.
const String _notAfterPathChar = r'(?<![A-Za-z0-9_.\-])';

/// A separator, also JSON-escaped (`C:\\Users\\`).
const String _sep = r'(?:\\{1,2}|/)';

/// One character of a `\Users\<name>` or `/Users/<name>` folder. Spaces,
/// brackets and apostrophes are allowed (`Abdul Wahed Ali Saleh`,
/// `Sean O'Brien`); separators, line breaks, tabs and the characters Windows
/// forbids in names (`"<>|:*?`) are not. An apostrophe counts only when a
/// name character follows it, so a closing quote ends the name.
const String _userChar =
    r'''(?:[^\\/\n\r\t"<>|:*?']|'(?=[A-Za-z0-9_\u0080-\uffff]))''';

/// One character of a user name without spaces (macOS short names, Linux
/// user names).
const String _wordChar =
    r'''(?:[^ \t\n\v\f\r\\/:*?"<>|'(),;]|'(?=[A-Za-z0-9_\u0080-\uffff]))''';

final RegExp _androidAppPath = RegExp(
  r'/data/(?:user|user_de)/\d+/com\.aw\.huda/|/data/data/com\.aw\.huda/|/storage/emulated/\d+/Android/(?:data|media|obb)/com\.aw\.huda/',
);
final RegExp _iosContainerPath = RegExp(
  r'/(?:private/)?var/mobile/Containers/(?:Data/Application|Shared/AppGroup|Data/PluginKitPlugin)/[0-9A-Fa-f-]{36}/',
);

/// The iOS app bundle container. Its id changes with every install and
/// update, so left in place it would split fingerprints and tie events to one
/// install.
final RegExp _iosBundlePath = RegExp(
  r'/(?:private/)?var/containers/Bundle/Application/[0-9A-Fa-f-]{36}/',
);
final RegExp _macContainerPath = RegExp(
  '$_notAfterPathChar/Users/$_userChar{1,64}'
  r'/Library/Containers/com\.aw\.huda/Data/',
);
final RegExp _snapPath = RegExp(
  r'/home/[^/\s]+/snap/huda/(?:\d+|common|current|x\d+)/|~/snap/huda/(?:\d+|common|current|x\d+)/',
);
final RegExp _snapEnv = RegExp(r'\$\{?SNAP_USER_(?:COMMON|DATA)\}?/?');
final RegExp _windowsPackagePath = RegExp(
  r'%LOCALAPPDATA%[\\/]Packages[\\/][^\\/\s]+[\\/]'
  '|[A-Za-z]:${_sep}Users$_sep$_userChar{1,64}$_sep'
  'AppData${_sep}Local${_sep}Packages$_sep'
  r'[^\\/\s]+'
  '$_sep',
  caseSensitive: false,
);

// `C:\Users\<name>\` and `/Users/<name>/` become `~/`; a home path with
// nothing after it becomes `~`.
//
// Windows (`C:\Users\`, `\Users\` anywhere, `C:/Users/` in file URLs): the
// name runs to the separator after it when one follows within 64 name
// characters; otherwise to the first character a name can't hold, so a name
// with spaces at the end of a line is still removed whole.
//
// macOS (`/Users/`): the same when a separator follows; otherwise the name is
// one word (`Directory: /Users/aw is missing` keeps `is missing`). macOS short
// names have no spaces.
final RegExp _homePath = RegExp(
  '(?:(?:[A-Za-z]:)?'
  r'\\{1,2}Users'
  '$_sep|$_notAfterPathChar[A-Za-z]:/Users/)'
  '(?:$_userChar{1,64}($_sep)|$_userChar{1,64})'
  '|$_notAfterPathChar/Users/(?:$_userChar{1,64}($_sep)|$_wordChar+)',
  caseSensitive: false,
);

// Linux `/home/<name>/`. Not applied to routes (`/home/mushaf` in
// breadcrumbs). Linux user names have no spaces.
final RegExp _linuxHomePath = RegExp(
  '$_notAfterPathChar/home/$_wordChar+($_sep)?',
  caseSensitive: false,
);

String _homePaths(String input, bool route) {
  String swap(Match m) {
    for (var group = 1; group <= m.groupCount; group++) {
      if (m.group(group) != null) return '~/';
    }
    return '~';
  }

  final out = input.replaceAllMapped(_homePath, swap);
  return route ? out : out.replaceAllMapped(_linuxHomePath, swap);
}

// Where a path may start. Group 1: a URL scheme of two or more characters
// other than `file:` (the URL is skipped; only a `content://` document path is
// rewritten; `D://Work/x.pdf` is a drive). Group 2: a
// `file://` prefix. Group 3: a root word (`<app>`, `~`, a drive). Then a
// separator. Never inside a word, a URL, a `package:`/`dart:` URI or a `../`
// path. A colon may come right before it (`opening:/storage/...`).
final RegExp _pathScan = RegExp(
  r'(?<![A-Za-z0-9+.\-])((?![Ff][Ii][Ll][Ee]:)[A-Za-z][A-Za-z0-9+.\-]+://)'
  r'|(?<![A-Za-z0-9_.\-/\\])'
  r'([Ff][Ii][Ll][Ee]://(?:/(?=[A-Za-z]:[\\/]|~[\\/]|<app>[\\/]))?)?'
  r'(<app>|~|[A-Za-z]:)?[\\/]',
);

// System, install and app-owned locations keep every name: they are not
// personal and they help to read a trace. Matched at the start of the path,
// before the path's end is known, so they may hold spaces
// (`C:\Program Files (x86)\`). `(?![\w.-])` ends a folder name.
final RegExp _keptLocation = RegExp(
  r'/(?:system|system_ext|apex|vendor|product|odm|proc|sys|dev|usr|lib|lib64|bin|sbin|etc|opt|snap|nix|library|applications)[\\/]'
  r'|/data/(?:app|dalvik-cache|local/tmp)/'
  r'|/(?:private/)?var/containers/bundle/'
  r'|\\\\\.\\'
  r'|[a-z]:[\\/]+(?:windows|program files|program files \(x86\)|programdata)[\\/]'
  r'|~[\\/]+(?:'
  // Only the Library subtrees triage needs; Messages, Mail, Mobile Documents
  // (iCloud Drive), CloudStorage and the rest hold the person's files.
  r'library[\\/]+(?:'
  r'(?:caches|logs|preferences|developer|frameworks)(?![\w.\-])'
  r'|application support[\\/]+(?:[a-z0-9]{10}\.)?(?:group\.)?com\.aw\.huda(?:\.[\w\-]+)*(?![\w.\-])'
  r'|application support[\\/]+(?:[a-z0-9]{10}\.)?group\.hudahomeapp(?![\w.\-])'
  r'|containers[\\/]+com\.aw\.huda[\w.\-]*'
  r'|group containers[\\/]+[\w.\-]*huda[\w.\-]*'
  r')'
  r'|\.pub-cache[\\/]|\.gradle[\\/]'
  r'|(?:\.local[\\/]+share|\.config|\.cache)[\\/]+(?:huda|com\.aw\.huda)(?![\w.\-])'
  r'|\.var[\\/]+app[\\/]+com\.aw\.huda(?![\w.\-])'
  r'|appdata[\\/]+(?:local|roaming)[\\/]+(?:huda|com\.aw|programs[\\/]+huda)(?![\w.\-])'
  r'|documents[\\/]+(?:quran_audio|huda_audio|huda_books)(?![\w.\-])'
  r')',
  caseSensitive: false,
);

// User locations: home, a drive, a network share, Android shared storage, a
// mounted volume, temp, and the Linux document portal and GVFS mounts
// (`/run/user/<uid>/doc/`: what a strict snap's file chooser returns). Every
// name after the root is the person's (folder and file names alike). The
// roots with a fixed tail come first, so `/storage/emulated/0` itself has
// nothing personal in it.
final RegExp _userRoot = RegExp(
  r'~[\\/]+'
  r'|[a-z]:[\\/]+'
  r'|\\\\'
  r'|/(?:storage/(?:emulated/\d+|self/primary)|data/media/\d+|mnt/sdcard'
  r'|run/user/\d+/(?:doc|gvfs)'
  r'|storage|sdcard|mnt|media|run/media|volumes|tmp|var|private|data|root|users|home)/+',
  caseSensitive: false,
);

/// A user location that is just one of these folders is not a document.
const Set<String> _wellKnownFolders = {
  'download',
  'downloads',
  'documents',
  'desktop',
  'pictures',
  'dcim',
  'movies',
  'music',
  'videos',
  'library',
  'appdata',
  'public',
  'onedrive',
};

/// URL schemes whose path names the person's document or share.
const Set<String> _documentSchemes = {
  'content://',
  'smb://',
  'cifs://',
  'afp://',
  'nfs://',
};

/// Folders inside the app's own storage that hold the person's files.
/// Segments ending in `-inbox` count too (iOS document-picker copies).
const Set<String> _userDirsInApp = {
  'download',
  'downloads',
  'file_picker',
  'share_plus',
  'inbox',
};

// Native libraries and binaries keep their names for symbolication.
final RegExp _libraryName = RegExp(
  r'\.(?:so(?:\.\d+)*|dylib|dll|exe|pdb|framework|app|apk|aab|dex|jar|a|o)$',
  caseSensitive: false,
);
final RegExp _lineColumnTail = RegExp(r'(?::\d+){1,2}$');
final RegExp _lineColumnAt = RegExp(r'(?::\d+){1,2}');

/// A path's own extension: 1 to 8 letters and digits, at least one letter
/// (`.pdf`, `.mp3`, `.7z`; not `.2024`).
final RegExp _ownExtension = RegExp(r'\.((?=[0-9]*[A-Za-z])[A-Za-z0-9]{1,8})$');

/// The extension that ends an unquoted name with spaces: 2 to 5 letters and
/// digits starting with a letter (never `.5` or `.30` in `1.5 s`, `10.30 AM`),
/// then a blank, the end, closing punctuation or a sentence-ending dot.
final RegExp _nameExtension = RegExp(
  r'''\.[A-Za-z][A-Za-z0-9]{1,4}(?=$|[ \t\n\v\f\r)\]}'",;:!?>]|\.(?:$|[ \t\n\v\f\r]))''',
);

/// Another path starts here (checked after each blank in a name).
final RegExp _pathAhead = RegExp(
  r'[\\/]|~[\\/]|<app>[\\/]|[A-Za-z]:[\\/]|[Ff][Ii][Ll][Ee]:',
);
final RegExp _separator = RegExp(r'[\\/]');

const int _maxQuotedPath = 400;
const int _maxNameTail = 120;
const int _maxNameBlanks = 6;

const int _tab = 0x09;
const int _newline = 0x0A;
const int _return = 0x0D;
const int _space = 0x20;
const int _bang = 0x21;
const int _quote = 0x22;
const int _hash = 0x23;
const int _apostrophe = 0x27;
const int _leftParen = 0x28;
const int _rightParen = 0x29;
const int _star = 0x2A;
const int _comma = 0x2C;
const int _dot = 0x2E;
const int _slash = 0x2F;
const int _colon = 0x3A;
const int _semicolon = 0x3B;
const int _less = 0x3C;
const int _greater = 0x3E;
const int _questionMark = 0x3F;
const int _leftBracket = 0x5B;
const int _rightBracket = 0x5D;
const int _backtick = 0x60;
const int _leftBrace = 0x7B;
const int _pipe = 0x7C;
const int _rightBrace = 0x7D;

/// Space, tab, line feed, vertical tab, form feed, carriage return.
bool _isSpace(int c) => c == _space || (c >= _tab && c <= _return);

/// ASCII letters and digits, `_`, and everything outside ASCII (Arabic,
/// accented Latin, ...). A quote or apostrophe followed by one is inside a
/// name (`O'Brien`), not the end of a quoted path.
bool _isNameChar(int c) =>
    (c >= 0x30 && c <= 0x39) ||
    (c >= 0x41 && c <= 0x5A) ||
    (c >= 0x61 && c <= 0x7A) ||
    c == 0x5F ||
    c >= 0x80;

bool _isTrailingPunctuation(int c) =>
    c == _dot ||
    c == _comma ||
    c == _semicolon ||
    c == _colon ||
    c == _bang ||
    c == _questionMark;

/// End of an unquoted path whose text starts at [from]: the first blank,
/// line break, `"`, `<`, `>`, `|` or backtick; a `)`, `]` or `}` that closes
/// nothing opened inside the path (`scan(1).pdf` keeps its brackets,
/// `(file:///a.dart:1:2)` loses the last one); an apostrophe not followed by
/// a name character. Sentence punctuation (`.,;:!?`) at the end is dropped.
int _tokenEnd(String input, int from) {
  final n = input.length;
  var i = from;
  var depth = 0;
  while (i < n) {
    final c = input.codeUnitAt(i);
    if (_isSpace(c) ||
        c == _quote ||
        c == _less ||
        c == _greater ||
        c == _pipe ||
        c == _backtick) {
      break;
    }
    if (c == _apostrophe) {
      if (i + 1 < n && _isNameChar(input.codeUnitAt(i + 1))) {
        i += 2;
        continue;
      }
      break;
    }
    if (c == _leftParen || c == _leftBracket || c == _leftBrace) {
      depth += 1;
    } else if (c == _rightParen || c == _rightBracket || c == _rightBrace) {
      if (depth == 0) break;
      depth -= 1;
    }
    i += 1;
  }
  while (i > from && _isTrailingPunctuation(input.codeUnitAt(i - 1))) {
    i -= 1;
  }
  return i;
}

/// The closing [quote] of a quoted path: the first one before [limit] and on
/// the same line that no name character follows. -1 when there is none.
int _closingQuote(String input, int from, int quote, int limit) {
  final n = input.length;
  final stop = limit < n ? limit : n;
  for (var i = from; i < stop; i++) {
    final c = input.codeUnitAt(i);
    if (c == _newline || c == _return) return -1;
    if (c == quote && (i + 1 >= n || !_isNameChar(input.codeUnitAt(i + 1)))) {
      return i;
    }
  }
  return -1;
}

/// An unquoted name with spaces (`Tax Return 2024.pdf`): the path stopped at
/// the blank at [from]. Returns where the name really ends, or -1 to keep the
/// path as it stopped. The scan covers at most 120 characters and 6 blanks.
///
/// 1. An extension ends the name ([_nameExtension], plus a `:line:col`
///    tail): `Tax Return 2024.pdf for reading` ends after `.pdf`.
/// 2. With [toDelimiter] (a path with a personal part), a name with no
///    extension ends at the first ` (` (`Quran Notes (Is a directory)`), or
///    else where the scan stops at a `:`, a line break, the end of the text,
///    a `)`/`]`/`}` that closes nothing, or sentence punctuation before a
///    blank (`. `, `, `, `; `, `! `): `Quran Notes: open failed` ends before
///    the `:`.
///
/// Either way the scan gives up (-1, or the ` (` of rule 2) at another path
/// (`rename A to B`), at `"<>|*?` or a backtick (prose or a placeholder such
/// as `<email>` follows, not a name), at the 7th blank, or at the end of the
/// 120 characters.
int _nameEnd(String input, int from, {required bool toDelimiter}) {
  final n = input.length;
  final stop = from + _maxNameTail < n ? from + _maxNameTail : n;
  var blanks = 0;
  var depth = 0;
  var paren = -1;
  var delimiter = -1;
  var i = from;
  while (true) {
    if (i >= n) {
      delimiter = i;
      break;
    }
    if (i >= stop) break;
    final c = input.codeUnitAt(i);
    if (c == _space || c == _tab) {
      blanks += 1;
      if (blanks > _maxNameBlanks) break;
      if (_pathAhead.matchAsPrefix(input, i + 1) != null) break;
      if (paren < 0 && i + 1 < n && input.codeUnitAt(i + 1) == _leftParen) {
        paren = i;
      }
      i += 1;
      continue;
    }
    if (c == _quote ||
        c == _less ||
        c == _greater ||
        c == _pipe ||
        c == _star ||
        c == _questionMark ||
        c == _backtick) {
      break;
    }
    if (_isSpace(c) || c == _colon) {
      delimiter = i;
      break;
    }
    if (c == _leftParen || c == _leftBracket || c == _leftBrace) {
      depth += 1;
    } else if (c == _rightParen || c == _rightBracket || c == _rightBrace) {
      if (depth == 0) {
        delimiter = i;
        break;
      }
      depth -= 1;
    }
    if (c == _dot) {
      final extension = _nameExtension.matchAsPrefix(input, i);
      if (extension != null) {
        return _lineColumnAt.matchAsPrefix(input, extension.end)?.end ??
            extension.end;
      }
    }
    if ((c == _dot || c == _comma || c == _semicolon || c == _bang) &&
        (i + 1 >= n || _isSpace(input.codeUnitAt(i + 1)))) {
      delimiter = i;
      break;
    }
    i += 1;
  }
  if (!toDelimiter) return -1;
  var end = paren >= 0 ? paren : delimiter;
  while (end > from &&
      (input.codeUnitAt(end - 1) == _space ||
          input.codeUnitAt(end - 1) == _tab)) {
    end -= 1;
  }
  return end > from ? end : -1;
}

/// The last non-empty segment of [path].
String _lastSegment(String path) {
  var end = path.length;
  while (end > 0 && _isSeparator(path.codeUnitAt(end - 1))) {
    end -= 1;
  }
  var start = end;
  while (start > 0 && !_isSeparator(path.codeUnitAt(start - 1))) {
    start -= 1;
  }
  return path.substring(start, end);
}

bool _isSeparator(int c) => c == _slash || c == 0x5C;

List<String> _segments(String path) => [
  for (final part in path.split(_separator))
    if (part.isNotEmpty) part,
];

String _withoutLineColumn(String name) {
  final tail = _lineColumnTail.firstMatch(name)?.group(0);
  return tail == null ? name : name.substring(0, name.length - tail.length);
}

/// `<app>/...` holds the person's file only under one of [_userDirsInApp].
bool _inUserDirOfApp(String path) {
  final parts = _segments(path);
  for (var i = 0; i < parts.length - 1; i++) {
    final lower = parts[i].toLowerCase();
    if (_userDirsInApp.contains(lower) || lower.endsWith('-inbox')) {
      return true;
    }
  }
  return false;
}

/// Whether a path in a user location names anything after its root other
/// than one well-known folder (`~/Documents`, `/storage/emulated/0/Download`).
bool _hasPersonalPart(String path) {
  final root = _userRoot.matchAsPrefix('$path/');
  final from = root == null
      ? 0
      : (root.end > path.length ? path.length : root.end);
  final parts = _segments(path.substring(from));
  if (parts.isEmpty) return false;
  if (parts.length == 1 &&
      _wellKnownFolders.contains(
        _withoutLineColumn(parts.single).toLowerCase(),
      )) {
    return false;
  }
  return true;
}

String _fileToken(String? extension, String tail) =>
    '<file>${extension == null ? '' : '.$extension'}$tail';

/// Rewrites every path to the person's own files as `<file>.<ext>` (keeping
/// a `:line:col` tail), and leaves app-owned, system and install paths,
/// routes, URLs and `package:`/`dart:` URIs alone. One left-to-right pass;
/// every scan is bounded, so the cost is linear in the input.
String _userFiles(String input, bool route) {
  if (route) return input;
  final n = input.length;
  final out = StringBuffer();
  var copied = 0;
  var changed = false;
  void replace(int from, int to, String text) {
    out
      ..write(input.substring(copied, from))
      ..write(text);
    copied = to;
    changed = true;
  }

  var last = 0;
  for (final m in _pathScan.allMatches(input)) {
    if (m.start < last) continue;

    final scheme = m.group(1);
    if (scheme != null) {
      // A URL: its path is the server's, except a `content://` document
      // (the provider's name for the person's file) and a network share
      // (`smb://nas/alice/x.docx`: folders and files on the person's share).
      var end = _tokenEnd(input, m.end);
      final lower = scheme.toLowerCase();
      if (_documentSchemes.contains(lower)) {
        var slash = m.end;
        while (slash < end && input.codeUnitAt(slash) != _slash) {
          slash += 1;
        }
        if (slash + 1 < end) {
          var name = _lastSegment(input.substring(slash + 1, end));
          var extension = _ownExtension.firstMatch(name)?.group(1);
          // A share path holds the person's folders and files: a name with
          // spaces runs on as in a user location (rule 7). A content URI's
          // path is the provider's, percent-encoded.
          if (lower != 'content://' &&
              extension == null &&
              end < n &&
              (input.codeUnitAt(end) == _space ||
                  input.codeUnitAt(end) == _tab)) {
            final nameEnd = _nameEnd(input, end, toDelimiter: true);
            if (nameEnd > end) {
              end = nameEnd;
              name = _lastSegment(input.substring(slash + 1, end));
              extension = _ownExtension.firstMatch(name)?.group(1);
            }
          }
          replace(slash + 1, end, _fileToken(extension, ''));
        }
      }
      last = end;
      continue;
    }

    final start = m.start;
    final prefix = m.group(2) ?? '';
    final root = m.group(3) ?? '';
    final pathStart = start + prefix.length;
    final body = m.end;
    // `x://` for a scheme we don't know: a colon starts a path only before a
    // single `/`.
    if (prefix.isEmpty &&
        root.isEmpty &&
        start > 0 &&
        input.codeUnitAt(start - 1) == _colon &&
        input.codeUnitAt(start) == _slash &&
        body < n &&
        input.codeUnitAt(body) == _slash) {
      continue;
    }

    // A quoted path runs to its closing quote, spaces and all.
    var end = -1;
    if (start > 0) {
      final open = input.codeUnitAt(start - 1);
      if (open == _quote || open == _apostrophe) {
        end = _closingQuote(input, body, open, start + _maxQuotedPath);
      }
    }
    final quoted = end >= 0;

    final kept = _keptLocation.matchAsPrefix(input, pathStart);
    if (kept != null && (!quoted || kept.end <= end)) {
      last = quoted ? end : _tokenEnd(input, kept.end);
      continue;
    }
    if (!quoted) end = _tokenEnd(input, body);
    if (end <= body) continue;

    var path = input.substring(pathStart, end);
    final inApp = root == '<app>';
    final inUserRoot = !inApp && _userRoot.matchAsPrefix('$path/') != null;
    var name = _lastSegment(path);
    var stem = _withoutLineColumn(name);
    var extension = _ownExtension.firstMatch(stem)?.group(1);

    // Any other root (`/api/v1/users`, `/prayerTimes`) may be a route: only a
    // quoted path, or one with an extension, of two or more segments counts.
    final bool personal;
    if (inApp) {
      personal = _inUserDirOfApp(path);
    } else if (inUserRoot) {
      personal = true;
    } else {
      personal =
          (quoted || extension != null) &&
          _segments(path).length >= 2 &&
          !_libraryName.hasMatch(stem);
    }
    if (!personal) {
      last = end;
      continue;
    }

    // An unquoted name with spaces: the path stopped at the first blank.
    if (!quoted &&
        extension == null &&
        end < n &&
        (input.codeUnitAt(end) == _space || input.codeUnitAt(end) == _tab)) {
      final nameEnd = _nameEnd(
        input,
        end,
        toDelimiter: !inUserRoot || _hasPersonalPart(path),
      );
      if (nameEnd > end) {
        end = nameEnd;
        path = input.substring(pathStart, end);
        name = _lastSegment(path);
        stem = _withoutLineColumn(name);
        extension = _ownExtension.firstMatch(stem)?.group(1);
      }
    }
    last = end;
    if (inUserRoot && !_hasPersonalPart(path)) continue;
    if (_libraryName.hasMatch(stem)) {
      // Symbolication needs the module name, not the person's folders.
      replace(start, end, '<dir>/$name');
    } else {
      replace(start, end, _fileToken(extension, name.substring(stem.length)));
    }
  }
  if (!changed) return input;
  out.write(input.substring(copied));
  return out.toString();
}

/// Drops the query string of every URL: from a `?` in `scheme://...` up to a
/// `#`, a blank, `"`, `'`, `<`, `>`, `)` or the end, keeping scheme, host,
/// path and fragment. The part before the `?` holds none of those nor `#` (a
/// `?` after a `#` is part of the fragment). A scan rather than a regex, so a
/// long line full of `x://` stays linear: when no `?` ends a URL's path, no
/// scheme inside that path can have one either.
String _dropQueries(String input, bool route) {
  final n = input.length;
  final out = StringBuffer();
  var copied = 0;
  var last = 0;
  for (final m in _urlScheme.allMatches(input)) {
    if (m.start < last) continue;
    var i = m.end;
    while (i < n &&
        !_endsUrl(input.codeUnitAt(i)) &&
        input.codeUnitAt(i) != _hash &&
        input.codeUnitAt(i) != _questionMark) {
      i += 1;
    }
    if (i >= n || input.codeUnitAt(i) != _questionMark) {
      last = i;
      continue;
    }
    var j = i + 1;
    while (j < n &&
        !_endsUrl(input.codeUnitAt(j)) &&
        input.codeUnitAt(j) != _hash) {
      j += 1;
    }
    out.write(input.substring(copied, i));
    copied = j;
    last = j;
  }
  if (copied == 0) return input;
  out.write(input.substring(copied));
  return out.toString();
}

bool _endsUrl(int c) =>
    _isSpace(c) ||
    c == _quote ||
    c == _apostrophe ||
    c == _less ||
    c == _greater ||
    c == _rightParen;

final List<_ScrubRule> _scrubRules = <_ScrubRule>[
  _ScrubRule(
    'format_source',
    (s, _) => s.replaceAllMapped(_formatSource, (m) => m.group(1)!),
  ),
  _ScrubRule('jwt', (s, _) => _regexRule(s, _jwt, '<jwt>')),
  _ScrubRule('bearer', (s, _) => _regexRule(s, _bearer, 'Bearer <redacted>')),
  const _ScrubRule('query_string', _dropQueries),
  _ScrubRule('credential', (s, _) {
    final pairs = s.replaceAllMapped(
      _credentialPair,
      (m) => '${m.group(1)}=<redacted>',
    );
    return pairs
        .replaceAllMapped(
          _credentialJson,
          (m) => '"${m.group(1)}":"<redacted>"',
        )
        .replaceAllMapped(_urlUserinfo, (m) => m.group(1)!);
  }),
  _ScrubRule('email', (s, _) => _regexRule(s, _email, '<email>')),
  _ScrubRule('sid', (s, _) => _regexRule(s, _sid, '<sid>')),
  _ScrubRule('app_path', (s, _) {
    var out = s;
    for (final pattern in [
      _androidAppPath,
      _iosContainerPath,
      _iosBundlePath,
      _macContainerPath,
      _snapPath,
      _windowsPackagePath,
    ]) {
      out = out.replaceAll(pattern, '<app>/');
    }
    return out.replaceAll(_snapEnv, '<app>/');
  }),
  const _ScrubRule('home_path', _homePaths),
  const _ScrubRule('user_file', _userFiles),
  _ScrubRule('decimal', (s, _) => _regexRule(s, _decimal, '<num>')),
];

/// The longest text [scrubText] looks at; longer input is cut first (with
/// `…`). Every field it feeds is capped well below this after scrubbing (plan
/// 4.5: stack 32K, message 1,000, breadcrumbs 200), and it bounds the time a
/// huge `toString()` can take on the main isolate.
const int kMaxScrubInputChars = 64 * 1024;

/// Applies every rule in order and reports which ones changed the text.
///
/// [route] marks an app route or a navigation breadcrumb: `/home/mushaf` is
/// not a Linux home directory, and user-file rewriting is skipped.
ScrubResult scrubText(String input, {bool route = false}) {
  if (input.isEmpty) return const ScrubResult('', {});
  var text = input.length > kMaxScrubInputChars
      ? capText(input, kMaxScrubInputChars)
      : input;
  final fired = <String>{};
  for (final rule in _scrubRules) {
    final next = rule.apply(text, route);
    if (next != text) {
      fired.add(rule.name);
      text = next;
    }
  }
  return ScrubResult(text, fired);
}

/// Keys whose values are identifiers or timestamps, never free text.
const Set<String> _unscrubbedKeys = {
  'event_id',
  'fingerprint',
  'fingerprint_prev',
  'install_id',
  'session_id',
  'occurred_at',
  'captured_at',
  'build_id',
  'batch_seq',
  'feedback_id',
};

/// Keys that hold app routes (see [scrubText]'s `route`).
const Set<String> _routeKeys = {'route', 'route_stack'};

/// Scrubs every string in a JSON-like tree, except identifier keys.
/// Returns the new tree; [fired] collects the rule names.
Object? scrubTree(Object? value, Set<String> fired, {String? key}) {
  if (value is String) {
    if (key != null && _unscrubbedKeys.contains(key)) return value;
    final result = scrubText(
      value,
      route: key != null && _routeKeys.contains(key),
    );
    fired.addAll(result.rules);
    return result.text;
  }
  if (value is Map) {
    return <String, Object?>{
      for (final entry in value.entries)
        entry.key.toString(): scrubTree(
          entry.value,
          fired,
          key: entry.key.toString(),
        ),
    };
  }
  if (value is List) {
    return <Object?>[
      for (final item in value) scrubTree(item, fired, key: key),
    ];
  }
  return value;
}

String capText(String text, int max) =>
    text.length <= max ? text : '${text.substring(0, max - 1)}…';

// ---------------------------------------------------------------------------
// Describing an arbitrary thrown object
// ---------------------------------------------------------------------------

class ErrorDescription {
  const ErrorDescription({
    required this.type,
    required this.message,
    this.platformCode,
  });

  final String type;

  /// May be multi-line. Not yet scrubbed.
  final String message;
  final String? platformCode;

  String get firstLine {
    final index = message.indexOf('\n');
    return (index < 0 ? message : message.substring(0, index)).trim();
  }
}

/// Never throws. `throw 'a string'`, `throw null`, records and objects with a
/// failing `toString()` all produce a description.
ErrorDescription describeError(Object? error) {
  String type;
  try {
    type = error.runtimeType.toString();
  } catch (_) {
    type = 'Object';
  }
  String message;
  String? code;
  try {
    if (error is FormatException) {
      // `toString()` embeds the parsed source; keep message and offset only.
      final offset = error.offset;
      message = error.message.isEmpty
          ? 'FormatException'
          : '${error.message}${offset == null ? '' : ' (at offset $offset)'}';
    } else if (error is StateError) {
      message = error.message;
    } else if (error is PlatformException) {
      code = error.code;
      message = '${error.code}: ${error.message ?? ''}'.trimRight();
    } else {
      message = error.toString();
    }
  } catch (_) {
    message = '<$type.toString() failed>';
  }
  return ErrorDescription(type: type, message: message, platformCode: code);
}

// ---------------------------------------------------------------------------
// Benign rules (plan section 4.2). A rule downgrades severity and adds a tag;
// it never drops the event. Add rules only with a one-line reason and a test.
// ---------------------------------------------------------------------------

const Set<String> _userCancelCodes = {
  'cancelled',
  'canceled',
  'user_cancelled',
  'user_canceled',
};

const List<String> _networkFrameMarkers = [
  'dart:_http',
  'package:http/',
  'package:dio/',
  'package:supabase',
  'package:postgrest/',
  'package:gotrue/',
  'package:functions_client/',
];
const List<String> _networkInAppMarkers = [
  '${kAppPackagePrefix}core/services/',
  '${kAppPackagePrefix}data/',
];
const Set<String> _networkTypes = {
  'SocketException',
  'HandshakeException',
  'HttpException',
  'ClientException',
  'TimeoutException',
  '_ClientSocketException',
};
final RegExp _dioNetwork = RegExp(
  r'DioException \[(?:connection timeout|send timeout|receive timeout|connection error)\]',
);

bool _networkStackMatches(List<DiagnosticFrame> frames) {
  for (final frame in frames) {
    final module = frame.module ?? '';
    for (final marker in _networkFrameMarkers) {
      if (module.startsWith(marker)) return true;
    }
    for (final marker in _networkInAppMarkers) {
      if (module.startsWith(marker)) return true;
    }
  }
  return false;
}

/// The benign tag for this error, or `null` when it is a real error.
String? benignTagFor({
  required ErrorDescription error,
  required List<DiagnosticFrame> frames,
  String? flutterLibrary,
}) {
  final message = error.message;

  // Bloc/Cubit emitting after close: a lifecycle race, harmless on its own.
  if (error.type == 'StateError' &&
      message.startsWith('Cannot emit new states after calling close')) {
    return BenignTag.lifecycleRace;
  }

  // Same class of bug: a late setState on a disposed State.
  if (error.type == 'FlutterError' &&
      message.contains('setState() called after dispose()')) {
    return BenignTag.lifecycleRace;
  }

  // Connectivity failures are expected on phones. Only when the stack shows
  // they came from a network layer; elsewhere they are missing error handling.
  if ((_networkTypes.contains(error.type) || _dioNetwork.hasMatch(message)) &&
      _networkStackMatches(frames)) {
    return BenignTag.network;
  }

  // Remote image fetch failures (offline, 404 on a CDN).
  if (error.type == 'NetworkImageLoadException') return BenignTag.network;
  if (flutterLibrary != null &&
      flutterLibrary.contains('image resource service') &&
      RegExp(r'https?://').hasMatch(message)) {
    return BenignTag.network;
  }

  // The person dismissed a system dialog.
  final code = error.platformCode?.toLowerCase();
  if (code != null && _userCancelCodes.contains(code)) {
    return BenignTag.userCancel;
  }

  // just_audio: a source was replaced while it was still loading.
  if (error.type == 'PlayerInterruptedException') return BenignTag.userCancel;

  return null;
}

// ---------------------------------------------------------------------------
// Kind and severity
// ---------------------------------------------------------------------------

class Classification {
  const Classification({
    required this.kind,
    required this.severity,
    required this.tags,
  });

  final String kind;
  final String severity;
  final List<String> tags;
}

/// FlutterError libraries whose errors mean a broken screen (plan 4.2).
bool isUiLibrary(String? library) {
  if (library == null) return false;
  final lower = library.toLowerCase();
  return lower.startsWith('widgets') ||
      lower.startsWith('rendering') ||
      lower.startsWith('painting');
}

Classification classify({
  required String mechanism,
  required ErrorDescription error,
  required List<DiagnosticFrame> frames,
  String? flutterLibrary,
  List<String> extraTags = const [],
}) {
  String kind;
  String severity;
  switch (mechanism) {
    case Mechanism.flutterError:
      if (isUiLibrary(flutterLibrary)) {
        kind = EventKind.flutterUiError;
        severity = Severity.ui;
      } else {
        kind = EventKind.dartError;
        severity = Severity.error;
      }
    case Mechanism.backgroundIsolate:
      kind = EventKind.backgroundError;
      severity = Severity.error;
    case Mechanism.handled:
      kind = EventKind.handled;
      severity = Severity.handled;
    default:
      kind = EventKind.dartError;
      severity = Severity.error;
  }
  final tags = <String>{...extraTags};
  final benign = benignTagFor(
    error: error,
    frames: frames,
    flutterLibrary: flutterLibrary,
  );
  if (benign != null) {
    tags.add(benign);
    severity = Severity.benign;
  }
  return Classification(kind: kind, severity: severity, tags: tags.toList());
}

// ---------------------------------------------------------------------------
// Fingerprint (plan section 4.3)
// ---------------------------------------------------------------------------

const int kFingerprintVersion = 1;

final RegExp _urlToken = RegExp(r'[A-Za-z][A-Za-z0-9+.-]*://\S+');
final RegExp _uuidToken = RegExp(
  r'[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}',
);
final RegExp _hexToken = RegExp(r'0[xX][0-9a-fA-F]+');
final RegExp _quotedToken = RegExp('"[^"]*"|\'[^\']*\'');
final RegExp _pathBasename = RegExp(
  r'''(?<![\w:/])(?:<app>|~|[A-Za-z]:)?[\\/](?:[^\s\\/'"<>]+[\\/])*([^\s\\/'"<>]+)''',
);
final RegExp _numberToken = RegExp(r'(?<![\w<])\d+(?:\.\d+)?(?![\w>])');
const int _maxNormalizedInput = 1000;

/// First line only; ids, numbers, quoted text, URLs and paths replaced so the
/// same error with different values groups together. Capped at 200 chars.
String normalizeMessage(String message) {
  var line = message;
  final newline = line.indexOf('\n');
  if (newline >= 0) line = line.substring(0, newline);
  // The result is capped at 200 chars; looking at more than 1,000 only costs
  // time (`_urlToken` is quadratic on a long run of letters).
  if (line.length > _maxNormalizedInput) {
    line = line.substring(0, _maxNormalizedInput);
  }
  line = line
      .replaceAll(_urlToken, '<url>')
      .replaceAll(_uuidToken, '<uuid>')
      .replaceAll(_hexToken, '<hex>')
      .replaceAll(_quotedToken, '<s>')
      .replaceAllMapped(_pathBasename, (m) => m.group(1)!)
      .replaceAll('<num>', '<n>')
      .replaceAll(_numberToken, '<n>')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return capText(line, 200);
}

/// The first three in-app frames, or the first three overall, as
/// `file.dart:function` (no line numbers).
List<String> fingerprintFrames(List<DiagnosticFrame> frames) {
  final inApp = frames.where((f) => f.inApp).take(3).toList();
  final chosen = inApp.isNotEmpty ? inApp : frames.take(3).toList();
  return [for (final frame in chosen) frame.fingerprintKey];
}

/// All Dart kinds share one family, so one Dart bug is one issue across
/// platforms and mechanisms.
String kindFamily(String kind) => switch (kind) {
  EventKind.flutterUiError ||
  EventKind.dartError ||
  EventKind.backgroundError ||
  EventKind.handled => 'dart',
  _ => kind,
};

String computeFingerprint({
  required String kind,
  required String type,
  required String message,
  required List<DiagnosticFrame> frames,
  String? flutterLibrary,
  int version = kFingerprintVersion,
}) {
  final parts = <String>[
    '$version',
    kindFamily(kind),
    type,
    normalizeMessage(message),
    fingerprintFrames(frames).join(','),
    if (kind == EventKind.flutterUiError && flutterLibrary != null)
      flutterLibrary,
  ];
  return sha1.convert(utf8.encode(parts.join('|'))).toString();
}

/// Cheap in-session key for the synchronous part of `report()`: runtime type,
/// first message line, first three stack lines. No parsing.
String quickDedupKey(Object? error, StackTrace? stack) {
  String type;
  String first;
  try {
    type = error.runtimeType.toString();
    final text = error.toString();
    // Only the first line matters: don't scan or copy a huge message.
    final newline = text.indexOf('\n');
    final cut = newline < 0 ? text.length : newline;
    first = text.substring(0, cut > 200 ? 200 : cut);
  } catch (_) {
    type = 'Object';
    first = '';
  }
  var top = '';
  if (stack != null) {
    try {
      // The first three non-empty lines, found without splitting the whole
      // (possibly very deep) trace. `toString()` itself is capped.
      final text = stack.toString();
      final limit = text.length > 2000 ? 2000 : text.length;
      var from = 0;
      var found = 0;
      final buffer = StringBuffer();
      while (from < limit && found < 3) {
        var to = text.indexOf('\n', from);
        if (to < 0 || to > limit) to = limit;
        if (to > from && text.substring(from, to).trim().isNotEmpty) {
          buffer
            ..write('|')
            ..write(text.substring(from, to));
          found += 1;
        }
        from = to + 1;
      }
      top = buffer.toString();
    } catch (_) {}
  }
  return '$type|$first$top';
}
