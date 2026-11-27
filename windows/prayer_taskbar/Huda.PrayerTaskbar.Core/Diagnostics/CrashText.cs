using System.Text;
using System.Text.RegularExpressions;

namespace Huda.PrayerTaskbar.Core.Diagnostics;

// Scrub before writing an exception to disk. Dart reapplies the shared
// envelope scrubber when it collects the record.
internal static class CrashText
{
    private static Regex Pattern(string pattern, RegexOptions options = RegexOptions.None) =>
        new(pattern, options | RegexOptions.CultureInvariant, TimeSpan.FromMilliseconds(25));

    private const string UrlScheme = """[A-Za-z][A-Za-z0-9+.-]+://""";
    private static readonly Regex UserInfo = Pattern(
        "(" + UrlScheme + """)[^/?#\s"<>\\]*@(?=[^/?#\s"'<>\\@])""");
    // A raw separator can disguise malformed userinfo as a host followed by prose.
    private static readonly Regex AmbiguousUserInfo = Pattern(UrlScheme +
        """(?:[^/?#@\s"<>\\]+:(?!\d+(?:[/?#\s"'<>),;]|$))[^\r\n@]*@|[^/?#@\r\n]*[\s"<>\\][^/?#@\r\n]*@|[^/?#\s"<>\\]*@)""");
    private const string UrlBeforeQuery = UrlScheme + """[^?\s"<>\\]+""";
    private static readonly Regex QuotedQuery = Pattern("(" + UrlBeforeQuery + @")\?[\s\S]*");
    private static readonly Regex PlainQuery = Pattern("(" + UrlBeforeQuery + @")\?(?<query>\S*)");
    private static readonly Regex MissingQueryBoundary = Pattern("""[\\"]""");
    private static readonly Regex Jwt = Pattern(@"\beyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]*");
    private const string CredentialName = "apikey|api_key|access_token|refresh_token|token|key|secret|password|passwd|auth|authorization";
    private static readonly Regex CredentialStart = Pattern(
        """\b(?<key>""" + CredentialName + """)\s*=\s*|(?<json>"(?:""" + CredentialName +
        """)"\s*:\s*)|(?<bearer>\bBearer\s+)""", RegexOptions.IgnoreCase);
    private static readonly Regex NextPair = Pattern(@"\G[\w.-]+\s*=");
    private static readonly Regex JsonValue = Pattern(
        """\G"(?:[^"\\\x00-\x1f]|\\(?:["\\/bfnrt]|u[0-9a-fA-F]{4}))*"(?=\s*[,}\]]|\s*$)""");
    private static readonly Regex BearerValue = Pattern(@"\G(?:<jwt>|[A-Za-z0-9._~+/=-]+)(?=[,;)]*(?:\s|$))");
    private const string EmailAtom = @"[\p{L}\p{N}.!#$%&'*+/=?^_\x60{|}~\u2019-]";
    private static readonly Regex Email = Pattern("(?<!" + EmailAtom + """)(?:"(?:[^"\\\r\n]|\\[^\r\n])*"|""" +
        EmailAtom + @"+)@[\p{L}\p{N}-]+(?:\.[\p{L}\p{N}-]+)*\.(?:xn--[\p{L}\p{N}-]+|\p{L}{2,})(?![\p{L}\p{N}-])");
    private static readonly Regex Sid = Pattern(@"\bS-1-5-21(?:-\d+){3,}\b");
    private static readonly Regex Decimal = Pattern(@"(?<![\w.])-?\d+\.\d{4,}(?!\w|\.\d)");

    private static readonly Regex AppPath = Pattern(
        """(?:(?:~|/home/[^/\\\r\n"<>|]+)/snap/huda/(?:\d+|x\d+|common|current)/|\$\{?SNAP_USER_(?:COMMON|DATA)\}?/?|(?:%LOCALAPPDATA%|[A-Z]:[/\\]+Users[/\\]+[^/\\\r\n"<>|:*?]+[/\\]+AppData[/\\]+Local)[/\\]+Packages[/\\]+[^/\\\s]+[/\\]+)""",
        RegexOptions.IgnoreCase);
    // Repeated leading slashes may begin a local path, except at a URL authority.
    private const string PosixHomeRoot = """(?:/|(?<!:)/{2,})(?:home|Users)/+""";
    // Match the entire name up to its native separator or the end of this span.
    private static readonly Regex HomePath = Pattern(
        """(?<![\w./-])(?:(?:file://(?:localhost)?)?""" + PosixHomeRoot + """(?<name>[^/]+)(?<sep>/+)?|""" +
        """(?:(?:file://(?:localhost)?/?)?[A-Z]:[/\\]+|\\Device\\[^\\]+\\|[/\\]+)Users[/\\]+(?<name>[^/\\]+)(?<sep>[/\\]+)?)""",
        RegexOptions.IgnoreCase);
    private const string PathRoot =
        """(?:file://[^/\s]*/?|(?:smb|afp|nfs)://[^/\s]+|[A-Z]:|~|<app>(?=[/\\](?:tmp|Documents[/\\]Inbox|cache[/\\]file_picker)[/\\])|(?=/(?:tmp|var/tmp|private/tmp|Volumes|media|mnt|storage/emulated/\d+|run/user/\d+/(?:doc|gvfs))[/\\])|(?=\\\\(?!\.[/\\])[^\\]|\\Device\\))[/\\]+""";
    private const string PersonalPathStart =
        """(?<![\w./])""" + PathRoot +
        """(?!(?:AppData[/\\]Local[/\\]Huda|\.local/share/(?:huda|com\.aw\.huda)|Library/(?:Logs|Caches)|Program Files(?: \(x86\))?[/\\]Huda)(?:[/\\]|$))""";
    private static readonly Regex QuotedStart = Pattern(
        """['"](?=""" + PathRoot + "|" + UrlScheme +
        "|" + PosixHomeRoot + """|\$\{?SNAP_USER_(?:COMMON|DATA)|%LOCALAPPDATA%[/\\])""", RegexOptions.IgnoreCase);
    private static readonly Regex QuotedPath = Pattern(PersonalPathStart, RegexOptions.IgnoreCase);
    private static readonly Regex PersonalPath = Pattern(PersonalPathStart +
        """(?<path>(?:[^"'<>\r\n|]|'(?=[\w\u0080-\uffff/\\]))*)(?=$|["<>\r\n|]|'(?![\w\u0080-\uffff/\\]))""",
        RegexOptions.IgnoreCase);
    private static readonly Regex FileExtension = Pattern(
        @"\.([A-Za-z][A-Za-z0-9]{0,7})(?=\s|:|[),;]|$)", RegexOptions.RightToLeft);
    private static readonly Regex Identifier = Pattern(@"^[\p{L}\p{N}_.$+<>\x60-]+\z");

    public static string? Message(string? value, HashSet<string> rules, ref bool truncated)
    {
        if (value is null) return null;
        // Avoid expensive unbounded processing and retaining a sliced credential.
        if (value.Length > 16 * 1024)
        {
            truncated = true;
            return null;
        }
        try
        {
            value = ScrubLocations(value, rules);
            if (value is not null)
                value = ScrubCredentials(Replace(Jwt, value, "<jwt>", "jwt", rules), rules);
            if (value is not null)
            {
                value = Replace(Email, value, "<email>", "email", rules);
                value = Replace(Sid, value, "<sid>", "sid", rules);
                value = Replace(Decimal, value, "<num>", "coordinate", rules);
                if (value.Length <= 1000) return value;
                truncated = true;
                var end = char.IsHighSurrogate(value[998]) ? 998 : 999;
                return value[..end] + "…";
            }
        }
        catch (RegexMatchTimeoutException) { /* Keep the crash metadata and scrubbed stack. */ }
        truncated = true;
        return null;
    }

    private static string? ScrubLocations(string value, HashSet<string> rules)
    {
        var match = QuotedStart.Match(value);
        if (!match.Success) return ScrubLocation(value, quoted: false, rules);

        var output = new StringBuilder(value.Length);
        var offset = 0;
        while (match.Success)
        {
            var quote = match.Index;
            var plain = ScrubLocation(value[offset..quote], quoted: false, rules);
            if (plain is null) return null;
            var end = ClosingQuote(value, quote);
            if (end < 0) return null;
            var quoted = ScrubLocation(value[(quote + 1)..end], quoted: true, rules);
            if (quoted is null) return null;
            output.Append(plain).Append(value[quote]).Append(quoted).Append(value[end]);
            offset = end + 1;
            match = QuotedStart.Match(value, offset);
        }

        var tail = ScrubLocation(value[offset..], quoted: false, rules);
        return tail is null ? null : output.Append(tail).ToString();
    }

    private static string? ScrubLocation(string value, bool quoted, HashSet<string> rules)
    {
        value = Replace(UserInfo, value, "$1", "credential", rules);
        if (AmbiguousUserInfo.IsMatch(value)) return null;
        if (quoted) value = Replace(QuotedQuery, value, "$1", "query_string", rules);
        else
        {
            var ambiguousQuery = false;
            value = PlainQuery.Replace(value, match =>
            {
                var query = match.Groups["query"].Value;
                // A raw quote or escape in an unenclosed query can hide a suffix.
                ambiguousQuery |= MissingQueryBoundary.IsMatch(query) ||
                    (match.Index + match.Length < value.Length && query.EndsWith('\''));
                rules.Add("query_string");
                return match.Groups[1].Value;
            });
            if (ambiguousQuery) return null;
        }
        value = Replace(AppPath, value, "<app>/", "app_path", rules);
        var ambiguousHome = false;
        value = HomePath.Replace(value, match =>
        {
            rules.Add("home_path");
            // In unquoted prose a delimiter in the component can hide another field.
            ambiguousHome |= !quoted && match.Groups["name"].ValueSpan.IndexOfAny("\"<>|\\\r\n") >= 0;
            return match.Groups["sep"].Success ? "~/" : "~";
        });
        if (ambiguousHome) return null;

        if (quoted)
        {
            var path = QuotedPath.Match(value);
            if (!path.Success || path.Index != 0) return value;
            return FilePlaceholder(value[path.Length..], rules);
        }

        var ambiguousPath = false;
        var output = PersonalPath.Replace(value, match =>
        {
            ambiguousPath |= IsPathDelimiter(value, match.Index + match.Length);
            return FilePlaceholder(match.Groups["path"].Value, rules);
        });
        return ambiguousPath ? null : output;
    }

    private static bool IsPathDelimiter(string value, int index) =>
        index < value.Length && value[index] is '\'' or '"' or '<' or '>' or '|';

    private static string FilePlaceholder(string path, HashSet<string> rules)
    {
        rules.Add("user_file");
        var extension = FileExtension.Match(path);
        return extension.Success ? $"<file>.{extension.Groups[1].Value}" : "<file>";
    }

    private static int ClosingQuote(string value, int start)
    {
        var quote = value[start];
        for (var index = start + 1; index < value.Length; index++)
        {
            // A backslash can escape a quote or another backslash. In file
            // names both remain part of the span that is being removed.
            if (value[index] == '\\' && index + 1 < value.Length && (value[index + 1] == quote || value[index + 1] == '\\'))
            {
                index++;
                continue;
            }
            if (value[index] != quote) continue;
            var after = index + 1;
            while (after < value.Length && IsQuotePunctuation(value[after])) after++;
            if (after < value.Length && !char.IsWhiteSpace(value[after]) &&
                !(value[after] == '&' && NextPair.IsMatch(value, after + 1)))
            {
                if (quote == '\'') continue; // O'Brien and Customers'/file
                return -1;
            }

            // A second plausible closing delimiter can make the text between
            // them part of the secret. Drop the field rather than guessing.
            for (var next = value.IndexOf(quote, index + 1); next >= 0; next = value.IndexOf(quote, next + 1))
                if (quote == '"' || !char.IsLetterOrDigit(value[next - 1]) ||
                    next + 1 == value.Length || !char.IsLetterOrDigit(value[next + 1])) return -1;
            return index;
        }
        return -1;
    }

    private static bool IsQuotePunctuation(char c) => c is '.' or ',' or ':' or ';' or ')' or ']' or '}';

    private static string? ScrubCredentials(string value, HashSet<string> rules)
    {
        var match = CredentialStart.Match(value);
        if (!match.Success) return value;

        var output = new StringBuilder(value.Length);
        var offset = 0;
        while (match.Success)
        {
            rules.Add("credential");
            var start = match.Index + match.Length;
            if (start == value.Length) return null;
            if (!match.Groups["json"].Success && match.Index > 0 && value[match.Index - 1] is '\'' or '"')
                return null;
            output.Append(value, offset, match.Index - offset);
            int end;
            if (match.Groups["json"].Success)
            {
                var json = JsonValue.Match(value, start);
                if (!json.Success) return null;
                end = start + json.Length;
                output.Append(match.Value).Append("\"<redacted>\"");
            }
            else if (match.Groups["bearer"].Success)
            {
                var bearer = BearerValue.Match(value, start);
                if (!bearer.Success) return null;
                end = start + bearer.Length;
                output.Append(bearer.Value == "<jwt>" ? "Bearer <jwt>" : "Bearer <redacted>");
            }
            else
            {
                end = AssignmentEnd(value, start);
                if (end <= start) return null;
                output.Append(match.Groups["key"].Value).Append("=<redacted>");
            }
            offset = end;
            match = CredentialStart.Match(value, offset);
        }
        return output.Append(value, offset, value.Length - offset).ToString();
    }

    private static int AssignmentEnd(string value, int start)
    {
        if (value[start] is '\'' or '"')
        {
            var closing = ClosingQuote(value, start);
            if (closing < 0) return -1;
            var tail = closing + 1;
            while (tail < value.Length && (char.IsWhiteSpace(value[tail]) || IsQuotePunctuation(value[tail]))) tail++;
            var nextCredential = CredentialStart.Match(value, tail);
            return tail == value.Length || (value[tail] == '&' && NextPair.IsMatch(value, tail + 1)) ||
                (nextCredential.Success && nextCredential.Index == tail) ? closing + 1 : -1;
        }
        var end = start;
        while (end < value.Length && !char.IsWhiteSpace(value[end]))
        {
            if (value[end] is '\\' or '\'' or '"' or '<' or '>' or '|') return -1;
            if (value[end] == '&' && NextPair.IsMatch(value, end + 1)) break;
            end++;
        }
        return end;
    }

    public static string? Stack(string? value, int maxFrames, ref bool truncated)
    {
        if (value is null) return null;
        if (value.Length > 64 * 1024)
        {
            value = value[..(64 * 1024)];
            truncated = true;
        }
        var frames = new StringBuilder();
        var count = 0;
        using var reader = new StringReader(value);
        while (reader.ReadLine() is { } line)
        {
            var frame = line.AsSpan().Trim();
            if (!frame.StartsWith("at ", StringComparison.Ordinal)) continue;
            frame = frame[3..];
            int arguments = frame.IndexOf('(');
            if (arguments < 0 || arguments > 256) continue;
            // Keep managed symbols. Drop file paths, parameter names and source lines.
            var name = ManagedSymbol(frame[..arguments].ToString());
            if (name is null) continue;
            if (count == maxFrames)
            {
                truncated = true;
                break;
            }
            if (count++ > 0) frames.Append('\n');
            frames.Append("at ").Append(name).Append("()");
        }
        return frames.Length == 0 ? null : frames.ToString();
    }

    public static string? ManagedSymbol(string? value) =>
        value is { Length: > 0 and <= 256 } && Identifier.IsMatch(value) ? value : null;

    private static string Replace(Regex pattern, string input, string replacement, string rule, HashSet<string> rules)
    {
        var output = pattern.Replace(input, replacement);
        if (!ReferenceEquals(input, output)) rules.Add(rule);
        return output;
    }
}
