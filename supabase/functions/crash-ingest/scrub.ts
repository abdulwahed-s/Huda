// Server-side port of the client scrubber (plan section 4.4).
//
// This is a line-by-line port of `scrubText()` / `scrubTree()` in
// `lib/core/diagnostics/classify.dart`, specified in
// `tools/crash/fixtures/README.md` and pinned by the shared vectors in
// `tools/crash/fixtures/scrub_vectors.json` (`scrub_test.ts` runs all of
// them). Change the Dart code, the README, the vectors and this file together.
//
// Dart and JavaScript regular expressions share ECMAScript semantics (no `u`
// flag here, so both work on UTF-16 code units). `matchAsPrefix(s, i)` is a
// sticky (`y`) match at `lastIndex = i`.

export interface ScrubResult {
  text: string;
  rules: Set<string>;
}

type Rule = { name: string; apply: (input: string, route: boolean) => string };

const R = String.raw;

function rx(source: string, flags = ""): RegExp {
  return new RegExp(source, flags);
}

/** Dart `pattern.matchAsPrefix(input, start)`. */
function matchAsPrefix(
  sticky: RegExp,
  input: string,
  start: number,
): RegExpExecArray | null {
  sticky.lastIndex = start;
  return sticky.exec(input);
}

function end(m: RegExpExecArray): number {
  return m.index + m[0].length;
}

function replaceAllLiteral(
  input: string,
  pattern: RegExp,
  replacement: string,
): string {
  return input.replace(pattern, () => replacement);
}

const formatSource = rx(
  R`((?:^|\n)(?:\[[^\]\n]*\]\s*)?FormatException[^\n]*)(?:\n(?!#\d)(?!<asynchronous)[^\n]+)+`,
  "g",
);
const jwt = rx(R`\beyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]*`, "g");
const bearer = rx(R`\b[Bb]earer\s+[A-Za-z0-9._~+/=-]+`, "g");
// A URL scheme, starting where a run of scheme characters starts. At least two
// characters: `D://Work/x.pdf` is a drive, not a URL.
const urlScheme = rx(R`(?<![A-Za-z0-9+.\-])[A-Za-z][A-Za-z0-9+.\-]+://`, "g");
const credentialPair = rx(
  R`\b(apikey|api_key|access_token|refresh_token|token|key|secret|password|passwd|auth)=[^&\s"` +
    "'" +
    R`<>)]+`,
  "gi",
);
// `user:password@` (or `user@`) in a URL's authority (Dart `_urlUserinfo`).
// A `user@` has no `/` or blank; a `user:password@` may have them in the
// password (at most 64 characters each), but not a port.
const urlUserinfo = rx(
  R`(?<![A-Za-z0-9+.\-])([A-Za-z][A-Za-z0-9+.\-]+://)(?:[^/?#@\s"` + "'" +
    R`<>\\]+|[^/?#@\s:"` + "'" +
    R`<>\\]{1,64}:(?!\d+(?:[/?#\s]|$))[^@\n\r\t"` + "'" +
    R`<>\\]{0,64})@`,
  "g",
);
const credentialJson = rx(
  R`"(apikey|api_key|access_token|refresh_token|token|secret|password|passwd|authorization)"\s*:\s*"[^"]*"`,
  "gi",
);
const email = rx(
  R`(?<![A-Za-z0-9._%+-])[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}`,
  "g",
);
const sid = rx(R`\bS-1-5-21(?:-\d+){3,}\b`, "g");
const decimal = rx(R`(?<![\w.])-?\d+\.\d{4,}(?!\w|\.\d)`, "g");

// ---------------------------------------------------------------------------
// Paths: `app_path`, `home_path`, `user_file`.
// ---------------------------------------------------------------------------

const notAfterPathChar = R`(?<![A-Za-z0-9_.\-])`;
const sep = R`(?:\\{1,2}|/)`;
const userChar = R`(?:[^\\/\n\r\t"<>|:*?']|'(?=[A-Za-z0-9_\u0080-\uffff]))`;
const wordChar =
  R`(?:[^ \t\n\v\f\r\\/:*?"<>|'(),;]|'(?=[A-Za-z0-9_\u0080-\uffff]))`;

const androidAppPath = rx(
  R`/data/(?:user|user_de)/\d+/com\.aw\.huda/|/data/data/com\.aw\.huda/|/storage/emulated/\d+/Android/(?:data|media|obb)/com\.aw\.huda/`,
  "g",
);
const iosContainerPath = rx(
  R`/(?:private/)?var/mobile/Containers/(?:Data/Application|Shared/AppGroup|Data/PluginKitPlugin)/[0-9A-Fa-f-]{36}/`,
  "g",
);
// The iOS app bundle container (its id changes with every install/update).
const iosBundlePath = rx(
  R`/(?:private/)?var/containers/Bundle/Application/[0-9A-Fa-f-]{36}/`,
  "g",
);
const macContainerPath = rx(
  `${notAfterPathChar}/Users/${userChar}{1,64}` +
    R`/Library/Containers/com\.aw\.huda/Data/`,
  "g",
);
const snapPath = rx(
  R`/home/[^/\s]+/snap/huda/(?:\d+|common|current|x\d+)/|~/snap/huda/(?:\d+|common|current|x\d+)/`,
  "g",
);
const snapEnv = rx(R`\$\{?SNAP_USER_(?:COMMON|DATA)\}?/?`, "g");
const windowsPackagePath = rx(
  R`%LOCALAPPDATA%[\\/]Packages[\\/][^\\/\s]+[\\/]` +
    `|[A-Za-z]:${sep}Users${sep}${userChar}{1,64}${sep}` +
    `AppData${sep}Local${sep}Packages${sep}` +
    R`[^\\/\s]+` +
    sep,
  "gi",
);

const homePath = rx(
  "(?:(?:[A-Za-z]:)?" +
    R`\\{1,2}Users` +
    `${sep}|${notAfterPathChar}[A-Za-z]:/Users/)` +
    `(?:${userChar}{1,64}(${sep})|${userChar}{1,64})` +
    `|${notAfterPathChar}/Users/(?:${userChar}{1,64}(${sep})|${wordChar}+)`,
  "gi",
);
const linuxHomePath = rx(
  `${notAfterPathChar}/home/${wordChar}+(${sep})?`,
  "gi",
);

function homePaths(input: string, route: boolean): string {
  // deno-lint-ignore no-explicit-any
  const swap = (...args: any[]): string => {
    // args: match, g1, g2, ..., offset, string
    const groups = args.slice(1, args.length - 2);
    for (const g of groups) {
      if (g !== undefined) return "~/";
    }
    return "~";
  };
  const out = input.replace(homePath, swap);
  return route ? out : out.replace(linuxHomePath, swap);
}

const pathScan = rx(
  R`(?<![A-Za-z0-9+.\-])((?![Ff][Ii][Ll][Ee]:)[A-Za-z][A-Za-z0-9+.\-]+://)` +
    R`|(?<![A-Za-z0-9_.\-/\\])` +
    R`([Ff][Ii][Ll][Ee]://(?:/(?=[A-Za-z]:[\\/]|~[\\/]|<app>[\\/]))?)?` +
    R`(<app>|~|[A-Za-z]:)?[\\/]`,
  "g",
);

const keptLocation = rx(
  R`/(?:system|system_ext|apex|vendor|product|odm|proc|sys|dev|usr|lib|lib64|bin|sbin|etc|opt|snap|nix|library|applications)[\\/]` +
    R`|/data/(?:app|dalvik-cache|local/tmp)/` +
    R`|/(?:private/)?var/containers/bundle/` +
    R`|\\\\\.\\` +
    R`|[a-z]:[\\/]+(?:windows|program files|program files \(x86\)|programdata)[\\/]` +
    R`|~[\\/]+(?:` +
    R`library[\\/]+(?:` +
    R`(?:caches|logs|preferences|developer|frameworks)(?![\w.\-])` +
    R`|application support[\\/]+(?:[a-z0-9]{10}\.)?(?:group\.)?com\.aw\.huda(?:\.[\w\-]+)*(?![\w.\-])` +
    R`|application support[\\/]+(?:[a-z0-9]{10}\.)?group\.hudahomeapp(?![\w.\-])` +
    R`|containers[\\/]+com\.aw\.huda[\w.\-]*` +
    R`|group containers[\\/]+[\w.\-]*huda[\w.\-]*` +
    R`)` +
    R`|\.pub-cache[\\/]|\.gradle[\\/]` +
    R`|(?:\.local[\\/]+share|\.config|\.cache)[\\/]+(?:huda|com\.aw\.huda)(?![\w.\-])` +
    R`|\.var[\\/]+app[\\/]+com\.aw\.huda(?![\w.\-])` +
    R`|appdata[\\/]+(?:local|roaming)[\\/]+(?:huda|com\.aw|programs[\\/]+huda)(?![\w.\-])` +
    R`|documents[\\/]+(?:quran_audio|huda_audio|huda_books)(?![\w.\-])` +
    R`)`,
  "iy",
);

const userRoot = rx(
  R`~[\\/]+` +
    R`|[a-z]:[\\/]+` +
    R`|\\\\` +
    R`|/(?:storage/(?:emulated/\d+|self/primary)|data/media/\d+|mnt/sdcard` +
    R`|run/user/\d+/(?:doc|gvfs)` +
    R`|storage|sdcard|mnt|media|run/media|volumes|tmp|var|private|data|root|users|home)/+`,
  "iy",
);

const wellKnownFolders = new Set([
  "download",
  "downloads",
  "documents",
  "desktop",
  "pictures",
  "dcim",
  "movies",
  "music",
  "videos",
  "library",
  "appdata",
  "public",
  "onedrive",
]);

/** URL schemes whose path names the person's document or share. */
const documentSchemes = new Set([
  "content://",
  "smb://",
  "cifs://",
  "afp://",
  "nfs://",
]);

const userDirsInApp = new Set([
  "download",
  "downloads",
  "file_picker",
  "share_plus",
  "inbox",
]);

const libraryName = rx(
  R`\.(?:so(?:\.\d+)*|dylib|dll|exe|pdb|framework|app|apk|aab|dex|jar|a|o)$`,
  "i",
);
const lineColumnTail = rx(R`(?::\d+){1,2}$`);
const lineColumnAt = rx(R`(?::\d+){1,2}`, "y");
const ownExtension = rx(R`\.((?=[0-9]*[A-Za-z])[A-Za-z0-9]{1,8})$`);
const nameExtension = rx(
  R`\.[A-Za-z][A-Za-z0-9]{1,4}(?=$|[ \t\n\v\f\r)\]}'",;:!?>]|\.(?:$|[ \t\n\v\f\r]))`,
  "y",
);
const pathAhead = rx(
  R`[\\/]|~[\\/]|<app>[\\/]|[A-Za-z]:[\\/]|[Ff][Ii][Ll][Ee]:`,
  "y",
);
const separator = /[\\/]/;

const maxQuotedPath = 400;
const maxNameTail = 120;
const maxNameBlanks = 6;

const TAB = 0x09;
const NEWLINE = 0x0a;
const RETURN = 0x0d;
const SPACE = 0x20;
const BANG = 0x21;
const QUOTE = 0x22;
const HASH = 0x23;
const APOSTROPHE = 0x27;
const LEFT_PAREN = 0x28;
const RIGHT_PAREN = 0x29;
const STAR = 0x2a;
const COMMA = 0x2c;
const DOT = 0x2e;
const SLASH = 0x2f;
const COLON = 0x3a;
const SEMICOLON = 0x3b;
const LESS = 0x3c;
const GREATER = 0x3e;
const QUESTION = 0x3f;
const LEFT_BRACKET = 0x5b;
const RIGHT_BRACKET = 0x5d;
const BACKTICK = 0x60;
const LEFT_BRACE = 0x7b;
const PIPE = 0x7c;
const RIGHT_BRACE = 0x7d;

function isSpace(c: number): boolean {
  return c === SPACE || (c >= TAB && c <= RETURN);
}

function isNameChar(c: number): boolean {
  return (c >= 0x30 && c <= 0x39) ||
    (c >= 0x41 && c <= 0x5a) ||
    (c >= 0x61 && c <= 0x7a) ||
    c === 0x5f ||
    c >= 0x80;
}

function isTrailingPunctuation(c: number): boolean {
  return c === DOT || c === COMMA || c === SEMICOLON || c === COLON ||
    c === BANG || c === QUESTION;
}

function tokenEnd(input: string, from: number): number {
  const n = input.length;
  let i = from;
  let depth = 0;
  while (i < n) {
    const c = input.charCodeAt(i);
    if (
      isSpace(c) || c === QUOTE || c === LESS || c === GREATER || c === PIPE ||
      c === BACKTICK
    ) {
      break;
    }
    if (c === APOSTROPHE) {
      if (i + 1 < n && isNameChar(input.charCodeAt(i + 1))) {
        i += 2;
        continue;
      }
      break;
    }
    if (c === LEFT_PAREN || c === LEFT_BRACKET || c === LEFT_BRACE) {
      depth += 1;
    } else if (c === RIGHT_PAREN || c === RIGHT_BRACKET || c === RIGHT_BRACE) {
      if (depth === 0) break;
      depth -= 1;
    }
    i += 1;
  }
  while (i > from && isTrailingPunctuation(input.charCodeAt(i - 1))) {
    i -= 1;
  }
  return i;
}

function closingQuote(
  input: string,
  from: number,
  quote: number,
  limit: number,
): number {
  const n = input.length;
  const stop = limit < n ? limit : n;
  for (let i = from; i < stop; i++) {
    const c = input.charCodeAt(i);
    if (c === NEWLINE || c === RETURN) return -1;
    if (c === quote && (i + 1 >= n || !isNameChar(input.charCodeAt(i + 1)))) {
      return i;
    }
  }
  return -1;
}

function nameEnd(input: string, from: number, toDelimiter: boolean): number {
  const n = input.length;
  const stop = from + maxNameTail < n ? from + maxNameTail : n;
  let blanks = 0;
  let depth = 0;
  let paren = -1;
  let delimiter = -1;
  let i = from;
  while (true) {
    if (i >= n) {
      delimiter = i;
      break;
    }
    if (i >= stop) break;
    const c = input.charCodeAt(i);
    if (c === SPACE || c === TAB) {
      blanks += 1;
      if (blanks > maxNameBlanks) break;
      if (matchAsPrefix(pathAhead, input, i + 1) !== null) break;
      if (paren < 0 && i + 1 < n && input.charCodeAt(i + 1) === LEFT_PAREN) {
        paren = i;
      }
      i += 1;
      continue;
    }
    if (
      c === QUOTE || c === LESS || c === GREATER || c === PIPE || c === STAR ||
      c === QUESTION || c === BACKTICK
    ) {
      break;
    }
    if (isSpace(c) || c === COLON) {
      delimiter = i;
      break;
    }
    if (c === LEFT_PAREN || c === LEFT_BRACKET || c === LEFT_BRACE) {
      depth += 1;
    } else if (c === RIGHT_PAREN || c === RIGHT_BRACKET || c === RIGHT_BRACE) {
      if (depth === 0) {
        delimiter = i;
        break;
      }
      depth -= 1;
    }
    if (c === DOT) {
      const extension = matchAsPrefix(nameExtension, input, i);
      if (extension !== null) {
        const tail = matchAsPrefix(lineColumnAt, input, end(extension));
        return tail !== null ? end(tail) : end(extension);
      }
    }
    if (
      (c === DOT || c === COMMA || c === SEMICOLON || c === BANG) &&
      (i + 1 >= n || isSpace(input.charCodeAt(i + 1)))
    ) {
      delimiter = i;
      break;
    }
    i += 1;
  }
  if (!toDelimiter) return -1;
  let stopAt = paren >= 0 ? paren : delimiter;
  while (
    stopAt > from &&
    (input.charCodeAt(stopAt - 1) === SPACE ||
      input.charCodeAt(stopAt - 1) === TAB)
  ) {
    stopAt -= 1;
  }
  return stopAt > from ? stopAt : -1;
}

function isSeparator(c: number): boolean {
  return c === SLASH || c === 0x5c;
}

function lastSegment(path: string): string {
  let stop = path.length;
  while (stop > 0 && isSeparator(path.charCodeAt(stop - 1))) stop -= 1;
  let start = stop;
  while (start > 0 && !isSeparator(path.charCodeAt(start - 1))) start -= 1;
  return path.substring(start, stop);
}

function segments(path: string): string[] {
  return path.split(separator).filter((part) => part.length > 0);
}

function withoutLineColumn(name: string): string {
  const tail = lineColumnTail.exec(name)?.[0];
  return tail === undefined
    ? name
    : name.substring(0, name.length - tail.length);
}

function inUserDirOfApp(path: string): boolean {
  const parts = segments(path);
  for (let i = 0; i < parts.length - 1; i++) {
    const lower = parts[i].toLowerCase();
    if (userDirsInApp.has(lower) || lower.endsWith("-inbox")) return true;
  }
  return false;
}

function hasPersonalPart(path: string): boolean {
  const root = matchAsPrefix(userRoot, `${path}/`, 0);
  const from = root === null
    ? 0
    : (end(root) > path.length ? path.length : end(root));
  const parts = segments(path.substring(from));
  if (parts.length === 0) return false;
  if (
    parts.length === 1 &&
    wellKnownFolders.has(withoutLineColumn(parts[0]).toLowerCase())
  ) {
    return false;
  }
  return true;
}

function fileToken(extension: string | undefined, tail: string): string {
  return `<file>${extension === undefined ? "" : `.${extension}`}${tail}`;
}

function userFiles(input: string, route: boolean): string {
  if (route) return input;
  const n = input.length;
  const out: string[] = [];
  let copied = 0;
  let changed = false;
  const replace = (from: number, to: number, text: string) => {
    out.push(input.substring(copied, from), text);
    copied = to;
    changed = true;
  };

  let last = 0;
  for (const m of input.matchAll(pathScan)) {
    const start = m.index!;
    if (start < last) continue;
    const mEnd = start + m[0].length;

    const scheme = m[1];
    if (scheme !== undefined) {
      let stop = tokenEnd(input, mEnd);
      const lower = scheme.toLowerCase();
      if (documentSchemes.has(lower)) {
        let slash = mEnd;
        while (slash < stop && input.charCodeAt(slash) !== SLASH) slash += 1;
        if (slash + 1 < stop) {
          let name = lastSegment(input.substring(slash + 1, stop));
          let extension = ownExtension.exec(name)?.[1];
          // A share path: a name with spaces runs on as in a user location
          // (rule 7). A content URI's path is percent-encoded.
          if (
            lower !== "content://" && extension === undefined && stop < n &&
            (input.charCodeAt(stop) === SPACE || input.charCodeAt(stop) === TAB)
          ) {
            const nameStop = nameEnd(input, stop, true);
            if (nameStop > stop) {
              stop = nameStop;
              name = lastSegment(input.substring(slash + 1, stop));
              extension = ownExtension.exec(name)?.[1];
            }
          }
          replace(slash + 1, stop, fileToken(extension, ""));
        }
      }
      last = stop;
      continue;
    }

    const prefix = m[2] ?? "";
    const root = m[3] ?? "";
    const pathStart = start + prefix.length;
    const body = mEnd;
    if (
      prefix.length === 0 &&
      root.length === 0 &&
      start > 0 &&
      input.charCodeAt(start - 1) === COLON &&
      input.charCodeAt(start) === SLASH &&
      body < n &&
      input.charCodeAt(body) === SLASH
    ) {
      continue;
    }

    let stop = -1;
    if (start > 0) {
      const open = input.charCodeAt(start - 1);
      if (open === QUOTE || open === APOSTROPHE) {
        stop = closingQuote(input, body, open, start + maxQuotedPath);
      }
    }
    const quoted = stop >= 0;

    const kept = matchAsPrefix(keptLocation, input, pathStart);
    if (kept !== null && (!quoted || end(kept) <= stop)) {
      last = quoted ? stop : tokenEnd(input, end(kept));
      continue;
    }
    if (!quoted) stop = tokenEnd(input, body);
    if (stop <= body) continue;

    let path = input.substring(pathStart, stop);
    const inApp = root === "<app>";
    const inUserRoot = !inApp &&
      matchAsPrefix(userRoot, `${path}/`, 0) !== null;
    let name = lastSegment(path);
    let stem = withoutLineColumn(name);
    let extension = ownExtension.exec(stem)?.[1];

    let personal: boolean;
    if (inApp) {
      personal = inUserDirOfApp(path);
    } else if (inUserRoot) {
      personal = true;
    } else {
      personal = (quoted || extension !== undefined) &&
        segments(path).length >= 2 &&
        !libraryName.test(stem);
    }
    if (!personal) {
      last = stop;
      continue;
    }

    if (
      !quoted &&
      extension === undefined &&
      stop < n &&
      (input.charCodeAt(stop) === SPACE || input.charCodeAt(stop) === TAB)
    ) {
      const nameStop = nameEnd(
        input,
        stop,
        !inUserRoot || hasPersonalPart(path),
      );
      if (nameStop > stop) {
        stop = nameStop;
        path = input.substring(pathStart, stop);
        name = lastSegment(path);
        stem = withoutLineColumn(name);
        extension = ownExtension.exec(stem)?.[1];
      }
    }
    last = stop;
    if (inUserRoot && !hasPersonalPart(path)) continue;
    if (libraryName.test(stem)) {
      replace(start, stop, `<dir>/${name}`);
    } else {
      replace(start, stop, fileToken(extension, name.substring(stem.length)));
    }
  }
  if (!changed) return input;
  out.push(input.substring(copied));
  return out.join("");
}

function endsUrl(c: number): boolean {
  return isSpace(c) || c === QUOTE || c === APOSTROPHE || c === LESS ||
    c === GREATER || c === RIGHT_PAREN;
}

function dropQueries(input: string, _route: boolean): string {
  const n = input.length;
  const out: string[] = [];
  let copied = 0;
  let last = 0;
  for (const m of input.matchAll(urlScheme)) {
    const start = m.index!;
    if (start < last) continue;
    let i = start + m[0].length;
    while (
      i < n &&
      !endsUrl(input.charCodeAt(i)) &&
      input.charCodeAt(i) !== HASH &&
      input.charCodeAt(i) !== QUESTION
    ) {
      i += 1;
    }
    if (i >= n || input.charCodeAt(i) !== QUESTION) {
      last = i;
      continue;
    }
    let j = i + 1;
    while (
      j < n && !endsUrl(input.charCodeAt(j)) && input.charCodeAt(j) !== HASH
    ) {
      j += 1;
    }
    out.push(input.substring(copied, i));
    copied = j;
    last = j;
  }
  if (copied === 0) return input;
  out.push(input.substring(copied));
  return out.join("");
}

const rules: Rule[] = [
  {
    name: "format_source",
    apply: (s) => s.replace(formatSource, (_m, g1: string) => g1),
  },
  { name: "jwt", apply: (s) => replaceAllLiteral(s, jwt, "<jwt>") },
  {
    name: "bearer",
    apply: (s) => replaceAllLiteral(s, bearer, "Bearer <redacted>"),
  },
  { name: "query_string", apply: dropQueries },
  {
    name: "credential",
    apply: (s) => {
      const pairs = s.replace(
        credentialPair,
        (_m, g1: string) => `${g1}=<redacted>`,
      );
      return pairs
        .replace(credentialJson, (_m, g1: string) => `"${g1}":"<redacted>"`)
        .replace(urlUserinfo, (_m, g1: string) => g1);
    },
  },
  { name: "email", apply: (s) => replaceAllLiteral(s, email, "<email>") },
  { name: "sid", apply: (s) => replaceAllLiteral(s, sid, "<sid>") },
  {
    name: "app_path",
    apply: (s) => {
      let out = s;
      for (
        const pattern of [
          androidAppPath,
          iosContainerPath,
          iosBundlePath,
          macContainerPath,
          snapPath,
          windowsPackagePath,
        ]
      ) {
        out = replaceAllLiteral(out, pattern, "<app>/");
      }
      return replaceAllLiteral(out, snapEnv, "<app>/");
    },
  },
  { name: "home_path", apply: homePaths },
  { name: "user_file", apply: userFiles },
  { name: "decimal", apply: (s) => replaceAllLiteral(s, decimal, "<num>") },
];

/** Same as Dart `kMaxScrubInputChars`. */
export const MAX_SCRUB_INPUT_CHARS = 64 * 1024;

export function capText(text: string, max: number): string {
  return text.length <= max ? text : `${text.substring(0, max - 1)}…`;
}

/** Applies every rule in order and reports which ones changed the text. */
export function scrubText(input: string, route = false): ScrubResult {
  if (input.length === 0) return { text: "", rules: new Set() };
  let text = input.length > MAX_SCRUB_INPUT_CHARS
    ? capText(input, MAX_SCRUB_INPUT_CHARS)
    : input;
  const fired = new Set<string>();
  for (const rule of rules) {
    const next = rule.apply(text, route);
    if (next !== text) {
      fired.add(rule.name);
      text = next;
    }
  }
  return { text, rules: fired };
}

/** Keys whose values are identifiers or timestamps, never free text. */
const unscrubbedKeys = new Set([
  "event_id",
  "fingerprint",
  "fingerprint_prev",
  "install_id",
  "session_id",
  "occurred_at",
  "captured_at",
  "build_id",
  "batch_seq",
  "feedback_id",
]);

/** Keys that hold app routes (`scrubText` route mode). */
const routeKeys = new Set(["route", "route_stack"]);

/** Deeper values are replaced; no client builds them (the request is refused earlier). */
export const MAX_TREE_DEPTH = 32;

/**
 * Scrubs every string in a JSON tree, except identifier keys. Same as Dart
 * `scrubTree`, plus the README's breadcrumb rule: the `msg` of a breadcrumb
 * whose `cat` is `nav` is a route (the Dart client applies it when the crumb is
 * recorded, `breadcrumbs.dart`).
 */
export function scrubTree(
  value: unknown,
  fired: Set<string>,
  key: string | null = null,
  depth = 0,
): unknown {
  if (typeof value === "string") {
    if (key !== null && unscrubbedKeys.has(key)) return value;
    const result = scrubText(value, key !== null && routeKeys.has(key));
    for (const rule of result.rules) fired.add(rule);
    return result.text;
  }
  if (depth >= MAX_TREE_DEPTH && value !== null && typeof value === "object") {
    return null;
  }
  if (Array.isArray(value)) {
    return value.map((item) => {
      if (key === "breadcrumbs" && isNavCrumb(item)) {
        return scrubNavCrumb(item as Record<string, unknown>, fired, depth + 1);
      }
      return scrubTree(item, fired, key, depth + 1);
    });
  }
  if (value !== null && typeof value === "object") {
    const out: Record<string, unknown> = {};
    for (const [k, v] of Object.entries(value as Record<string, unknown>)) {
      out[k] = scrubTree(v, fired, k, depth + 1);
    }
    return out;
  }
  return value;
}

function isNavCrumb(item: unknown): boolean {
  return item !== null && typeof item === "object" && !Array.isArray(item) &&
    (item as Record<string, unknown>).cat === "nav";
}

function scrubNavCrumb(
  crumb: Record<string, unknown>,
  fired: Set<string>,
  depth: number,
): Record<string, unknown> {
  const out: Record<string, unknown> = {};
  for (const [k, v] of Object.entries(crumb)) {
    if (k === "msg" && typeof v === "string") {
      const result = scrubText(v, true);
      for (const rule of result.rules) fired.add(rule);
      out[k] = result.text;
    } else {
      out[k] = scrubTree(v, fired, k, depth + 1);
    }
  }
  return out;
}
