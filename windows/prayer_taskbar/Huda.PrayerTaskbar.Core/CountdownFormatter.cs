using NodaTime;

namespace Huda.PrayerTaskbar.Core;

public static class CountdownFormatter
{
    public static string Countdown(Instant target, Instant now, bool seconds)
    {
        var total = Math.Max(0, (long)(target - now).TotalSeconds);
        return seconds ? $"{total / 3600:00}:{total / 60 % 60:00}:{total % 60:00}"
            : $"{total / 3600:00}:{total / 60 % 60:00}";
    }

    public static string Counter(PrayerMoment moment, Instant now, bool seconds) => moment.IsElapsed
        ? "+" + Countdown(now, moment.Prayer.Time, seconds)
        : Countdown(moment.Prayer.Time, now, seconds);

    public static string Clock(Instant? instant, string zoneId, Presentation presentation) =>
        instant is null ? "—" : new PrayerFormat(presentation).Clock(instant.Value, zoneId);

    public static string Text(TaskbarConfiguration config, ScheduleSnapshot? snapshot, Instant now)
    {
        var p = config.Presentation;
        if (config.Location is null) return p.Label("needsSetup");
        if (snapshot?.Error is { } error) return p.Label(error);
        if (snapshot?.Moment(now, config.Preferences.IqamahMinutes) is not { } moment) return p.Label("noNextPrayer");
        var format = new PrayerFormat(p);
        var time = config.Preferences.Style == "iconNameClock"
            ? format.Clock(moment.Prayer.Time, config.Location.TimeZoneId)
            : format.Digits(Counter(moment, now, config.Preferences.ShowSeconds), false);
        // Direction isolates keep the timer's ordering in an RTL prayer label.
        var caption = $"{format.PrayerName(moment.Prayer, config.Location.TimeZoneId)}{format.Separator}\u2066{time}\u2069";
        return config.Location.Verified ? caption : "⚠ " + caption;
    }

    public static string Digits(string value, Presentation presentation) => new PrayerFormat(presentation).Digits(value);

    public static string Digits(string value, string numerals) => PrayerFormat.MapDigits(value, numerals);
}
