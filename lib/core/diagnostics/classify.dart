import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart' show PlatformException;

import 'dart_stack.dart';

abstract final class Mechanism {
  static const String dartZone = 'dart_zone';
  static const String flutterError = 'flutter_error';
  static const String platformDispatcher = 'platform_dispatcher';
  static const String backgroundIsolate = 'background_isolate';
  static const String handled = 'handled';

  static const String uncleanExit = 'unclean_exit';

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

class ScrubResult {
  const ScrubResult(this.text, this.rules);
  final String text;
  final Set<String> rules;
}

class _ScrubRule {
  const _ScrubRule(this.name, this.apply);
  final String name;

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
final RegExp _urlScheme = RegExp(
  r'(?<![A-Za-z0-9+.\-])[A-Za-z][A-Za-z0-9+.\-]+://',
);
final RegExp _credentialPair = RegExp(
  r'\b(apikey|api_key|access_token|refresh_token|token|key|secret|password|passwd|auth)=[^&\s"'
  "'"
  r'<>)]+',
  caseSensitive: false,
);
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
final RegExp _email = RegExp(
  r'(?<![A-Za-z0-9._%+-])[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}',
);
final RegExp _sid = RegExp(r'\bS-1-5-21(?:-\d+){3,}\b');
final RegExp _decimal = RegExp(r'(?<![\w.])-?\d+\.\d{4,}(?!\w|\.\d)');

const String _notAfterPathChar = r'(?<![A-Za-z0-9_.\-])';

const String _sep = r'(?:\\{1,2}|/)';

const String _userChar =
    r'''(?:[^\\/\n\r\t"<>|:*?']|'(?=[A-Za-z0-9_\u0080-\uffff]))''';

const String _wordChar =
    r'''(?:[^ \t\n\v\f\r\\/:*?"<>|'(),;]|'(?=[A-Za-z0-9_\u0080-\uffff]))''';

final RegExp _androidAppPath = RegExp(
  r'/data/(?:user|user_de)/\d+/com\.aw\.huda/|/data/data/com\.aw\.huda/|/storage/emulated/\d+/Android/(?:data|media|obb)/com\.aw\.huda/',
);
final RegExp _iosContainerPath = RegExp(
  r'/(?:private/)?var/mobile/Containers/(?:Data/Application|Shared/AppGroup|Data/PluginKitPlugin)/[0-9A-Fa-f-]{36}/',
);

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

final RegExp _homePath = RegExp(
  '(?:(?:[A-Za-z]:)?'
  r'\\{1,2}Users'
  '$_sep|$_notAfterPathChar[A-Za-z]:/Users/)'
  '(?:$_userChar{1,64}($_sep)|$_userChar{1,64})'
  '|$_notAfterPathChar/Users/(?:$_userChar{1,64}($_sep)|$_wordChar+)',
  caseSensitive: false,
);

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

final RegExp _pathScan = RegExp(
  r'(?<![A-Za-z0-9+.\-])((?![Ff][Ii][Ll][Ee]:)[A-Za-z][A-Za-z0-9+.\-]+://)'
  r'|(?<![A-Za-z0-9_.\-/\\])'
  r'([Ff][Ii][Ll][Ee]://(?:/(?=[A-Za-z]:[\\/]|~[\\/]|<app>[\\/]))?)?'
  r'(<app>|~|[A-Za-z]:)?[\\/]',
);

final RegExp _keptLocation = RegExp(
  r'/(?:system|system_ext|apex|vendor|product|odm|proc|sys|dev|usr|lib|lib64|bin|sbin|etc|opt|snap|nix|library|applications)[\\/]'
  r'|/data/(?:app|dalvik-cache|local/tmp)/'
  r'|/(?:private/)?var/containers/bundle/'
  r'|\\\\\.\\'
  r'|[a-z]:[\\/]+(?:windows|program files|program files \(x86\)|programdata)[\\/]'
  r'|~[\\/]+(?:'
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

final RegExp _userRoot = RegExp(
  r'~[\\/]+'
  r'|[a-z]:[\\/]+'
  r'|\\\\'
  r'|/(?:storage/(?:emulated/\d+|self/primary)|data/media/\d+|mnt/sdcard'
  r'|run/user/\d+/(?:doc|gvfs)'
  r'|storage|sdcard|mnt|media|run/media|volumes|tmp|var|private|data|root|users|home)/+',
  caseSensitive: false,
);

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

const Set<String> _documentSchemes = {
  'content://',
  'smb://',
  'cifs://',
  'afp://',
  'nfs://',
};

const Set<String> _userDirsInApp = {
  'download',
  'downloads',
  'file_picker',
  'share_plus',
  'inbox',
};

final RegExp _libraryName = RegExp(
  r'\.(?:so(?:\.\d+)*|dylib|dll|exe|pdb|framework|app|apk|aab|dex|jar|a|o)$',
  caseSensitive: false,
);
final RegExp _lineColumnTail = RegExp(r'(?::\d+){1,2}$');
final RegExp _lineColumnAt = RegExp(r'(?::\d+){1,2}');

final RegExp _ownExtension = RegExp(r'\.((?=[0-9]*[A-Za-z])[A-Za-z0-9]{1,8})$');

final RegExp _nameExtension = RegExp(
  r'''\.[A-Za-z][A-Za-z0-9]{1,4}(?=$|[ \t\n\v\f\r)\]}'",;:!?>]|\.(?:$|[ \t\n\v\f\r]))''',
);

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

bool _isSpace(int c) => c == _space || (c >= _tab && c <= _return);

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
    if (prefix.isEmpty &&
        root.isEmpty &&
        start > 0 &&
        input.codeUnitAt(start - 1) == _colon &&
        input.codeUnitAt(start) == _slash &&
        body < n &&
        input.codeUnitAt(body) == _slash) {
      continue;
    }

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
      replace(start, end, '<dir>/$name');
    } else {
      replace(start, end, _fileToken(extension, name.substring(stem.length)));
    }
  }
  if (!changed) return input;
  out.write(input.substring(copied));
  return out.toString();
}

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

const int kMaxScrubInputChars = 64 * 1024;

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

const Set<String> _routeKeys = {'route', 'route_stack'};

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

class ErrorDescription {
  const ErrorDescription({
    required this.type,
    required this.message,
    this.platformCode,
  });

  final String type;

  final String message;
  final String? platformCode;

  String get firstLine {
    final index = message.indexOf('\n');
    return (index < 0 ? message : message.substring(0, index)).trim();
  }
}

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

String? benignTagFor({
  required ErrorDescription error,
  required List<DiagnosticFrame> frames,
  String? flutterLibrary,
}) {
  final message = error.message;

  if (error.type == 'StateError' &&
      message.startsWith('Cannot emit new states after calling close')) {
    return BenignTag.lifecycleRace;
  }

  if (error.type == 'FlutterError' &&
      message.contains('setState() called after dispose()')) {
    return BenignTag.lifecycleRace;
  }

  if ((_networkTypes.contains(error.type) || _dioNetwork.hasMatch(message)) &&
      _networkStackMatches(frames)) {
    return BenignTag.network;
  }

  if (error.type == 'NetworkImageLoadException') return BenignTag.network;
  if (flutterLibrary != null &&
      flutterLibrary.contains('image resource service') &&
      RegExp(r'https?://').hasMatch(message)) {
    return BenignTag.network;
  }

  final code = error.platformCode?.toLowerCase();
  if (code != null && _userCancelCodes.contains(code)) {
    return BenignTag.userCancel;
  }

  if (error.type == 'PlayerInterruptedException') return BenignTag.userCancel;

  return null;
}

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

String normalizeMessage(String message) {
  var line = message;
  final newline = line.indexOf('\n');
  if (newline >= 0) line = line.substring(0, newline);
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

List<String> fingerprintFrames(List<DiagnosticFrame> frames) {
  final inApp = frames.where((f) => f.inApp).take(3).toList();
  final chosen = inApp.isNotEmpty ? inApp : frames.take(3).toList();
  return [for (final frame in chosen) frame.fingerprintKey];
}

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

String quickDedupKey(Object? error, StackTrace? stack) {
  String type;
  String first;
  try {
    type = error.runtimeType.toString();
    final text = error.toString();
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
