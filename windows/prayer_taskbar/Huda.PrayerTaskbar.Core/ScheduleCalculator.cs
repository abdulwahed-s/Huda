using NodaTime;
using PrayerTimePlus;

namespace Huda.PrayerTaskbar.Core;

public sealed record PrayerEvent(string Key, LocalDate CivilDate, Instant Time);
public sealed record PrayerMoment(PrayerEvent Prayer, bool IsElapsed, Instant StateEnd);
public sealed record DailySchedule(LocalDate Date, IReadOnlyDictionary<string, Instant?> Times);
public sealed record ScheduleSnapshot(LocalDate Today, DailySchedule Daily,
    IReadOnlyList<PrayerEvent> Events, string? Error)
{
    public PrayerEvent? Next(Instant now) => Events.FirstOrDefault(item => item.Key != "sunrise" && item.Time > now);

    // Match the Prayer Times page's per-prayer Iqamah windows at exact boundaries.
    public PrayerMoment? Moment(Instant now, IReadOnlyDictionary<string, int>? iqamahMinutes = null)
    {
        var started = Events.LastOrDefault(item => item.Key != "sunrise" && item.Time <= now);
        if (started is not null && now < started.Time + PrayerIqamahWindows.Window(started.Key, iqamahMinutes))
            return new PrayerMoment(started, true, started.Time + PrayerIqamahWindows.Window(started.Key, iqamahMinutes));
        return Next(now) is { } next ? new PrayerMoment(next, false, next.Time) : null;
    }
}

public sealed class ScheduleCalculator(RamadanCalendar calendar)
{
    public DailySchedule Calculate(TaskbarConfiguration config, LocalDate date)
    {
        var location = config.Location ?? throw new InvalidDataException("Prayer location missing.");
        var settings = config.Calculation ?? throw new InvalidDataException("Calculation settings missing.");
        var zone = DateTimeZoneProviders.Tzdb[location.TimeZoneId];
        var offset = zone.GetUtcOffset(LocationClock.Resolve(date.At(new LocalTime(12, 0)), zone));
        var method = CalculationMethods.FromKey(settings.MethodKey)!.Value;
        var ramadan = settings.MethodKey == "makkah" && calendar.IsRamadan(date);
        var parameters = method.GetParameters() with
        {
            Madhab = settings.Madhab == "hanafi" ? Madhab.Hanafi : Madhab.Shafi,
            HighLatitudeRule = settings.HighLatitudeRule switch
            {
                "middle_of_night" => HighLatitudeRule.MiddleOfTheNight,
                "seventh_of_night" => HighLatitudeRule.SeventhOfTheNight,
                "twilight_angle" => HighLatitudeRule.TwilightAngle,
                "none" => HighLatitudeRule.None,
                _ => HighLatitudeRule.TwilightAngle,
            },
            FajrAngle = settings.FajrAngle,
            MaghribIsInterval = settings.MaghribIsInterval,
            MaghribValue = settings.MaghribValue,
            IshaIsInterval = settings.IshaIsInterval,
            IshaValue = ramadan && location.CountryCode != "SA" ? 120 : settings.IshaValue,
            IsRamadan = ramadan,
        };
        var utcOffset = TimeSpan.FromSeconds(offset.Seconds);
        CivilDay Solve(LocalDate day)
        {
            var components = new DateComponents(day.Year, day.Month, day.Day);
            PrayerTimes Solar(double latitude) => new(new Coordinates(latitude, location.Longitude, location.Altitude),
                components, parameters, utcOffset, countryCode: location.CountryCode);
            var raw = Solar(location.Latitude);
            var values = CivilTimes(raw);
            var allowMissingTwilight = parameters.HighLatitudeRule == HighLatitudeRule.None;
            var polarTwilightTie = Math.Abs(location.Latitude) >= 60 &&
                ((values[0] is not null && values[0] == values[1]) || (values[5] is not null && values[5] == values[4]));
            if (raw.Sunrise is not null && raw.Sunset is not null &&
                raw.Dhuhr is { } dhuhr && raw.Asr is { } asr && asr > dhuhr && !polarTwilightTie)
                return new(values, false);
            var direction = Math.Sign(location.Latitude);
            var latitude = Math.Abs(location.Latitude);
            while (latitude > 0)
            {
                latitude = Math.Max(0, latitude - 0.5);
                var candidate = Solar(latitude * direction);
                var candidateTimes = CivilTimes(candidate);
                if (candidate.Sunset is not null && Ordered(candidateTimes, allowMissingTwilight))
                    return new(candidateTimes, true);
            }
            return new(values, false);
        }

        var center = Solve(date);
        var values = center.Estimated || Math.Abs(location.Latitude) >= 60
            ? BlendPolarDays(date, center, Solve, utcOffset) : center.Times;
        var times = new Dictionary<string, Instant?>();
        for (var index = 0; index < values.Length; index++)
        {
            var key = TaskbarConfiguration.PrayerKeys[index];
            // Resolve wall components in the location zone before applying manual offsets.
            times[key] = values[index] is { } wall
                ? LocationClock.Resolve(LocalDateTime.FromDateTime(wall.DateTime), zone) +
                    Duration.FromMinutes(settings.ManualOffsets[key])
                : null;
        }
        return new DailySchedule(date, times);
    }

    private sealed record CivilDay(DateTimeOffset?[] Times, bool Estimated);

    private static bool Ordered(DateTimeOffset?[] times, bool allowMissingTwilight)
    {
        DateTimeOffset? previous = null;
        for (var index = 0; index < times.Length; index++)
        {
            if (times[index] is not { } time)
            {
                if (allowMissingTwilight && (index == 0 || index == times.Length - 1)) continue;
                return false;
            }
            if (previous is { } earlier && time <= earlier) return false;
            previous = time;
        }
        return true;
    }

    private static DateTimeOffset?[] BlendPolarDays(LocalDate date, CivilDay center,
        Func<LocalDate, CivilDay> solve, TimeSpan utcOffset)
    {
        // Symmetric seven-day blend, using the center's offset and method parameters.
        const int radius = 3;
        var samples = Enumerable.Range(-radius, 2 * radius + 1).Select(delta =>
        {
            var day = date.PlusDays(delta);
            return (Weight: radius + 1 - Math.Abs(delta), Midnight: day.AtMidnight().ToDateTimeUnspecified(),
                Sample: delta == 0 ? center : solve(day));
        }).ToArray();
        if (!samples.Any(sample => sample.Sample.Estimated)) return center.Times;

        var midnight = new DateTimeOffset(date.AtMidnight().ToDateTimeUnspecified(), utcOffset);
        var blended = new DateTimeOffset?[center.Times.Length];
        for (var index = 0; index < blended.Length; index++)
        {
            if (center.Times[index] is null) continue;
            var minutes = 0.0;
            var weights = 0;
            foreach (var (weight, sampleMidnight, sample) in samples)
            {
                if (sample.Times[index] is not { } time) continue;
                minutes += (time.DateTime - sampleMidnight).TotalMinutes * weight;
                weights += weight;
            }
            blended[index] = midnight.AddMinutes(Math.Floor(minutes / weights + 0.5));
        }
        return blended;
    }

    private static DateTimeOffset?[] CivilTimes(PrayerTimes raw)
    {
        // PrayerTimePlus wraps night prayer minutes onto the input civil date.
        var halfDay = TimeSpan.FromHours(12);
        var fajr = raw.Fajr;
        if (fajr is { } dawn && raw.Sunrise is { } sunrise && dawn - sunrise > halfDay)
            fajr = dawn.AddDays(-1);
        var isha = raw.Isha;
        if (isha is { } night && (raw.Maghrib ?? raw.Sunset) is { } sunset && sunset - night > halfDay)
            isha = night.AddDays(1);
        var eveningDays = (raw.Asr ?? raw.Dhuhr) is { } afternoon &&
            (raw.Maghrib ?? raw.Sunset) is { } dusk && afternoon - dusk > TimeSpan.FromHours(6)
            ? 1 : 0;
        return [fajr, raw.Sunrise, raw.Dhuhr, raw.Asr, raw.Maghrib?.AddDays(eveningDays), isha?.AddDays(eveningDays)];
    }

    public ScheduleSnapshot Snapshot(TaskbarConfiguration config, Instant now)
    {
        var zone = DateTimeZoneProviders.Tzdb[config.Location!.TimeZoneId];
        var today = now.InZone(zone).Date;
        var events = new List<PrayerEvent>();
        DailySchedule? daily = null;
        string? error = null;
        // Huda allows manual offsets up to seven days. Include enough civil days to
        // preserve yesterday/tomorrow selection even at those offset limits.
        var reach = 1 + (int)Math.Ceiling(config.Calculation!.ManualOffsets.Values
            .Max(value => Math.Abs((long)value)) / 1440.0);
        for (var offset = -reach; offset <= reach; offset++)
        {
            try
            {
                var schedule = Calculate(config, today.PlusDays(offset));
                if (offset == 0) daily = schedule;
                foreach (var (key, time) in schedule.Times)
                    if (key != "sunrise" && time is { } instant)
                        events.Add(new PrayerEvent(key, schedule.Date, instant));
            }
            catch (CalendarCoverageException) { error = "calendarUnavailable"; }
        }
        return new ScheduleSnapshot(today, daily ?? new DailySchedule(today,
            TaskbarConfiguration.PrayerKeys.ToDictionary(key => key, _ => (Instant?)null)),
            events.OrderBy(item => item.Time).ThenBy(item =>
                Array.IndexOf(TaskbarConfiguration.PrayerKeys, item.Key)).ToArray(), error);
    }
}
