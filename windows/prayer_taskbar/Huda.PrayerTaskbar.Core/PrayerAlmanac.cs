using NodaTime;

namespace Huda.PrayerTaskbar.Core;

/// One piece of a rolling number: a digit (0–9), a unit ("h", "m"), or text.
public sealed record AlmanacPiece(string Text, bool Digit = false, bool Unit = false, bool Small = false,
    bool Name = false, bool Break = false);

/// The taskbar text as pieces, so the digits can roll and the name can shine.
public sealed record AlmanacCaption(string Text, string Name, IReadOnlyList<AlmanacPiece> Pieces,
    double Progress, bool Approaching, bool Arriving, bool Elapsed)
{
    public IReadOnlyList<AlmanacPiece> Stacked { get; init; } = Pieces;
}

/// The almanac's moments, shared by the flyout, the taskbar text and Focus.
/// Ported from `PrayerMenuSnapshot` and `PrayerMenuPopover` on the Mac
/// (macos/Runner/PrayerMenuBarController.swift).
public static class PrayerAlmanac
{
    /// The prayer's name catches the light for two minutes as it comes in.
    public static readonly Duration Arrival = Duration.FromMinutes(2);
    /// The last ten minutes count seconds and the diamond beats.
    public static readonly Duration Approach = Duration.FromMinutes(10);

    /// The corner engraving for the day, as the app's `HudaPattern.forDay`.
    public static string Pattern(IsoDayOfWeek day) => day switch
    {
        IsoDayOfWeek.Saturday => "bone", IsoDayOfWeek.Sunday => "bird", IsoDayOfWeek.Monday => "tooth",
        IsoDayOfWeek.Tuesday => "ceiling", IsoDayOfWeek.Wednesday => "circles", IsoDayOfWeek.Thursday => "sebka",
        _ => "hexafoil",
    };

    public static bool IsArriving(PrayerMoment moment, Instant now) =>
        moment.IsElapsed && now - moment.Prayer.Time < Arrival;

    public static bool IsApproaching(PrayerMoment moment, Instant now) =>
        !moment.IsElapsed && moment.Prayer.Time - now <= Approach;

    /// How far the gilt diamond has travelled from the previous prayer to this
    /// one: 0 at the previous prayer, 1 when it comes in (and while it's current).
    public static double Progress(ScheduleSnapshot snapshot, PrayerMoment moment, Instant now)
    {
        if (moment.IsElapsed) return 1;
        var previous = snapshot.Events.LastOrDefault(item => item.Key != "sunrise" && item.Time <= now);
        if (previous is null) return 0;
        var span = (moment.Prayer.Time - previous.Time).TotalSeconds;
        return span <= 0 ? 1 : Math.Clamp((now - previous.Time).TotalSeconds / span, 0, 1);
    }

    /// The line from the Qur'an or Sunnah for this moment of the day (owner,
    /// 2026-12-08: only the Qur'an and authentic hadith, each with its
    /// reference). Null while the sun is rising, and when times are missing.
    public static string? LineKey(ScheduleSnapshot snapshot, Instant now, string zoneId,
        IReadOnlyDictionary<string, int>? iqamahMinutes = null)
    {
        if (snapshot.Error is not null || snapshot.Moment(now, iqamahMinutes) is not { } moment) return null;
        var zone = DateTimeZoneProviders.Tzdb[zoneId];
        var local = now.InZone(zone);
        var friday = local.DayOfWeek == IsoDayOfWeek.Friday;
        if (!moment.IsElapsed && moment.Prayer.Time - now <= Approach) return "wudu";
        if (moment.IsElapsed && now - moment.Prayer.Time < Duration.FromMinutes(4)) return "adhan";
        if (moment.IsElapsed) return moment.Prayer.Key == "fajr" ? "fajrSunnah" : "iqamah";
        Instant? On(LocalDate date, string key) => key == "sunrise"
            ? snapshot.Daily.Date == date ? snapshot.Daily.Times.GetValueOrDefault(key) : null
            : snapshot.Events.FirstOrDefault(item => item.Key == key && item.CivilDate == date)?.Time
                ?? (snapshot.Daily.Date == date ? snapshot.Daily.Times.GetValueOrDefault(key) : null);
        var today = local.Date;
        if (On(today, "fajr") is not { } fajr || On(today, "sunrise") is not { } sunrise ||
            On(today, "dhuhr") is not { } dhuhr || On(today, "asr") is not { } asr ||
            On(today, "maghrib") is not { } maghrib || On(today, "isha") is not { } isha) return null;
        Instant End(string key, Instant time) => time + PrayerIqamahWindows.Window(key, iqamahMinutes);
        bool Within(Instant start, Instant end) => now >= start && now < end;
        var minute = Duration.FromMinutes(1);
        if (Within(End("fajr", fajr), sunrise)) return "morning";
        // The sun is rising: no prayer is due, so nothing is suggested.
        if (Within(sunrise, sunrise + 20 * minute)) return null;
        if (Within(sunrise + 20 * minute, dhuhr - 45 * minute)) return friday ? "kahf" : "duha";
        if (Within(dhuhr - 45 * minute, dhuhr)) return friday ? "salawat" : "beforeDhuhr";
        if (Within(End("dhuhr", dhuhr), asr - 45 * minute)) return friday ? "salawat" : "middle";
        if (Within(asr - 45 * minute, asr)) return "beforeAsr";
        if (Within(End("asr", asr), maghrib)) return friday ? "fridayHour" : "evening";
        if (Within(End("maghrib", maghrib), isha)) return "afterMaghrib";
        var ishaEnd = End("isha", isha);
        if (Within(ishaEnd, ishaEnd + 120 * minute)) return "witr";
        // The night runs from Maghrib to Fajr; its last third is for duʿa.
        Instant start, end;
        if (now < fajr) { start = On(today.PlusDays(-1), "maghrib") ?? maghrib - Duration.FromDays(1); end = fajr; }
        else if (now >= ishaEnd) { start = maghrib; end = On(today.PlusDays(1), "fajr") ?? fajr + Duration.FromDays(1); }
        else return null;
        return now >= end - (end - start) / 3 ? "lastThird" : "kursi";
    }

    /// "1h 51m", "8m": minutes rounded up, as the Mac menu bar counts.
    public static string Countdown(Duration left, PrayerFormat format)
    {
        var minutes = Math.Max(0, (long)Math.Ceiling(left.TotalMinutes - 1e-9));
        var p = format.Presentation;
        var rest = format.Number(minutes % 60) + p.Label("minuteUnit");
        return minutes >= 60 ? format.Number(minutes / 60) + p.Label("hourUnit") + " " + rest : rest;
    }

    /// Time since a prayer began, in whole minutes: "12m".
    public static string Since(Duration elapsed, PrayerFormat format) =>
        Countdown(Duration.FromMinutes(Math.Max(0, Math.Floor(elapsed.TotalMinutes))), format);

    /// Hours and minutes (minutes rounded up) as rolling pieces.
    public static IReadOnlyList<AlmanacPiece> HoursMinutes(Duration span, PrayerFormat format)
    {
        var minutes = Math.Max(0, (long)Math.Ceiling(span.TotalMinutes - 1e-9));
        var pieces = new List<AlmanacPiece>();
        if (minutes >= 60) { Digits(pieces, minutes / 60, 1, format); pieces.Add(Unit(format, "hourUnit")); }
        Digits(pieces, minutes % 60, 1, format); pieces.Add(Unit(format, "minuteUnit"));
        return pieces;
    }

    /// The flyout's headline: what's left until the next prayer (minutes and
    /// seconds in the last ten), until iqamah while a prayer is current, or the
    /// time to or since a peeked prayer. Null while the name is shown instead.
    public static IReadOnlyList<AlmanacPiece>? Headline(PrayerMoment moment, Instant now, PrayerFormat format,
        Instant? peek = null)
    {
        if (peek is { } at) return HoursMinutes(at > now ? at - now : now - at, format);
        if (IsArriving(moment, now)) return null;
        var left = (moment.IsElapsed ? moment.StateEnd : moment.Prayer.Time) - now;
        if (moment.IsElapsed || left > Approach) return HoursMinutes(left, format);
        var seconds = Math.Max(0, (long)Math.Ceiling(left.TotalSeconds - 1e-9));
        var pieces = new List<AlmanacPiece>();
        Digits(pieces, seconds / 60, 1, format); pieces.Add(Unit(format, "minuteUnit"));
        Digits(pieces, seconds % 60, 2, format); pieces.Add(Unit(format, "secondUnit") with { Small = true });
        return pieces;
    }

    /// The taskbar text: "Asr in 1h 51m" (the app's wording), "Asr +12m"
    /// while it's current, the name alone as it comes in, or "Asr 3:11 PM".
    public static AlmanacCaption? Caption(TaskbarConfiguration config, ScheduleSnapshot snapshot, Instant now)
    {
        if (config.Location is not { } location || snapshot.Error is not null ||
            snapshot.Moment(now, config.Preferences.IqamahMinutes) is not { } moment) return null;
        var format = new PrayerFormat(config.Presentation);
        var p = config.Presentation;
        var name = format.PrayerName(moment.Prayer, location.TimeZoneId);
        var arriving = IsArriving(moment, now);
        var time = new List<AlmanacPiece>();
        if (config.Preferences.Style == "iconNameClock")
            time.Add(new AlmanacPiece(format.Clock(moment.Prayer.Time, location.TimeZoneId)));
        else if (moment.IsElapsed)
        {
            time.Add(new AlmanacPiece("+"));
            time.AddRange(HoursMinutes(Duration.FromMinutes(Math.Floor((now - moment.Prayer.Time).TotalMinutes)), format));
        }
        else if (config.Preferences.ShowSeconds)
        {
            var seconds = Math.Max(0, (long)Math.Ceiling((moment.Prayer.Time - now).TotalSeconds - 1e-9));
            if (seconds >= 3600) { Digits(time, seconds / 3600, 1, format); time.Add(Unit(format, "hourUnit")); }
            Digits(time, seconds / 60 % 60, 1, format); time.Add(Unit(format, "minuteUnit"));
            Digits(time, seconds % 60, 2, format); time.Add(Unit(format, "secondUnit"));
        }
        else time.AddRange(HoursMinutes(moment.Prayer.Time - now, format));
        // A space after each unit but the last: "1h 51m".
        var spaced = new List<AlmanacPiece>();
        for (var i = 0; i < time.Count; i++)
        {
            spaced.Add(time[i]);
            if (time[i].Unit && i < time.Count - 1) spaced.Add(new AlmanacPiece(" "));
        }
        var pieces = new List<AlmanacPiece>();
        if (arriving) pieces.Add(new AlmanacPiece(name, Name: true));
        else
        {
            var template = config.Preferences.Style == "iconNameClock" ? "{prayer} {time}"
                : p.Label(moment.IsElapsed ? "nameElapsed" : "nameCountdown");
            var rest = template;
            while (rest.Length > 0)
            {
                var prayer = rest.IndexOf("{prayer}", StringComparison.Ordinal);
                var clock = rest.IndexOf("{time}", StringComparison.Ordinal);
                var next = prayer < 0 ? clock : clock < 0 ? prayer : Math.Min(prayer, clock);
                if (next < 0) { pieces.Add(new AlmanacPiece(rest)); break; }
                if (next > 0) pieces.Add(new AlmanacPiece(rest[..next]));
                if (next == prayer) { pieces.Add(new AlmanacPiece(name, Name: true)); rest = rest[(next + 8)..]; }
                else { pieces.AddRange(spaced); rest = rest[(next + 6)..]; }
            }
        }
        var text = string.Concat(pieces.Select(piece => piece.Text));
        // On a side taskbar: the name, then the time below it.
        IReadOnlyList<AlmanacPiece> stacked = arriving ? pieces
            : [new AlmanacPiece(name, Name: true), new AlmanacPiece("", Break: true), .. spaced];
        return new AlmanacCaption(text, name, pieces, Progress(snapshot, moment, now),
            IsApproaching(moment, now), arriving, moment.IsElapsed) { Stacked = stacked };
    }

    private static AlmanacPiece Unit(PrayerFormat format, string key) =>
        new(format.Presentation.Label(key), Unit: true);

    private static void Digits(List<AlmanacPiece> pieces, long value, int minimum, PrayerFormat format)
    {
        foreach (var digit in format.Number(value, minimum, false))
            pieces.Add(new AlmanacPiece(digit.ToString(), Digit: true));
    }

    /// Fills "{prayer} … {time}" templates: the text before, the prayer, between, the time, after.
    public static IReadOnlyList<(string Text, bool Prayer)> Fill(string template, string prayer, string time)
    {
        var parts = new List<(string, bool)>();
        var rest = template;
        while (rest.Length > 0)
        {
            var a = rest.IndexOf("{prayer}", StringComparison.Ordinal);
            var b = rest.IndexOf("{time}", StringComparison.Ordinal);
            var next = a < 0 ? b : b < 0 ? a : Math.Min(a, b);
            if (next < 0) { parts.Add((rest, false)); break; }
            if (next > 0) parts.Add((rest[..next], false));
            // Isolates keep a time's own order inside a right-to-left sentence.
            if (next == a) { parts.Add((prayer, true)); rest = rest[(next + 8)..]; }
            else { parts.Add(("⁨" + time + "⁩", false)); rest = rest[(next + 6)..]; }
        }
        return parts;
    }
}
