using NodaTime;

namespace Huda.PrayerTaskbar.Core;

public sealed record ReminderRule
{
    public required long Id { get; init; }
    public required string Kind { get; init; }
    public required string Style { get; init; }
    public required string Title { get; init; }
    public string Body { get; init; } = "";
    public required string Payload { get; init; }
    public required long UtcMillis { get; init; }
    public int? Hour { get; init; }
    public int? Minute { get; init; }
    public int? Weekday { get; init; }
    public int? IntervalMinutes { get; init; }
    public IReadOnlyList<string> Texts { get; init; } = [];
    public long? Color { get; init; }

    public Instant First => Instant.FromUnixTimeMilliseconds(UtcMillis);

    public void Validate()
    {
        var valid = Kind switch
        {
            "once" => true,
            "daily" => Hour is >= 0 and < 24 && Minute is >= 0 and < 60,
            "weekly" => Hour is >= 0 and < 24 && Minute is >= 0 and < 60 && Weekday is >= 1 and <= 7,
            "interval" => IntervalMinutes is >= 1 and <= 1440 && Texts.Count > 0 &&
                Texts.All(text => !string.IsNullOrWhiteSpace(text) && text.Length <= 2048),
            _ => false,
        };
        if (!valid || Id is < 0 or > int.MaxValue || Style is not ("dailyReminder" or "weeklyReminder" or "athkar" or "calendar") ||
            string.IsNullOrWhiteSpace(Title) || Title.Length > 2048 || Body.Length > 4096 || Payload.Length > 4096)
            throw new InvalidDataException("Invalid reminder rule.");
    }
}

public static class ReminderSchedule
{
    public static Instant? Next(ReminderRule rule, Instant after, DateTimeZone zone)
    {
        if (rule.First > after) return rule.First;
        switch (rule.Kind)
        {
            case "once":
                return null;
            case "interval":
                var step = Duration.FromMinutes(rule.IntervalMinutes!.Value);
                var steps = (after - rule.First).BclCompatibleTicks / step.BclCompatibleTicks + 1;
                return rule.First + step * steps;
            default:
                var start = after.InZone(zone).Date;
                for (var day = 0; day <= 8; day++)
                {
                    var date = start.PlusDays(day);
                    if (rule.Kind == "weekly" && (int)date.DayOfWeek != rule.Weekday) continue;
                    var at = zone.AtLeniently(date.At(new LocalTime(rule.Hour!.Value, rule.Minute!.Value))).ToInstant();
                    if (at > after) return at;
                }
                throw new InvalidOperationException("No weekly occurrence within eight days.");
        }
    }

    public static Duration LateWindow(ReminderRule rule) =>
        rule.Kind == "interval" ? MissedToastPolicy.Settle : MissedToastPolicy.ReminderLimit;

    public static long WindowsOccurrenceId(long reminderId, LocalDate date) =>
        430_000_000L + (date.Year * 10000L + date.Month * 100L + date.Day - 20_000_000L) * 10 + (reminderId - 1000);

    public static long? WindowsReminderOf(long id)
    {
        if (id is < 430_000_000 or >= 440_000_000) return null;
        var slot = (id - 430_000_000) % 10;
        return slot == 0 ? null : 1000 + slot;
    }

    public static bool IsAthkarId(long id) => id is > 1100 and <= 1550;
}

public sealed record ReminderToast(long Id, Instant At, string Title, string Body, string Payload);

public static class ReminderToastPlan
{
    public static readonly Duration DatedHorizon = Duration.FromDays(60);
    public static readonly Duration AthkarHorizon = Duration.FromDays(30);
    public const int AthkarLimit = 450;

    public static IReadOnlyList<ReminderToast> Additions(IEnumerable<ReminderRule> rules,
        IReadOnlyDictionary<long, Instant> queued, Instant now, DateTimeZone zone, Random random, int capacity)
    {
        var additions = new List<ReminderToast>();
        foreach (var rule in rules)
        {
            if (additions.Count >= capacity) break;
            if (rule.Kind is "daily" or "weekly")
            {
                var end = now + DatedHorizon;
                for (var at = ReminderSchedule.Next(rule, now, zone); at is { } instant && instant <= end;
                    at = ReminderSchedule.Next(rule, instant, zone))
                {
                    var id = ReminderSchedule.WindowsOccurrenceId(rule.Id, instant.InZone(zone).Date);
                    if (!queued.ContainsKey(id) && additions.Count < capacity)
                        additions.Add(new(id, instant, rule.Title, rule.Body, rule.Payload));
                }
            }
            else if (rule.Kind == "interval")
            {
                var existing = queued.Where(pair => ReminderSchedule.IsAthkarId(pair.Key) && pair.Value > now)
                    .ToDictionary(pair => pair.Key, pair => pair.Value);
                var free = Enumerable.Range(1101, AthkarLimit).Select(id => (long)id)
                    .Where(id => !existing.ContainsKey(id)).ToList();
                var times = AthkarTimes(rule, existing.Values, now, Math.Min(free.Count, capacity - additions.Count));
                for (var index = 0; index < times.Count; index++)
                    additions.Add(new(free[index], times[index], rule.Title,
                        rule.Texts[random.Next(rule.Texts.Count)], rule.Payload));
            }
        }
        return additions;
    }

    public static IReadOnlyList<Instant> AthkarTimes(ReminderRule rule, IEnumerable<Instant> existing,
        Instant now, int count)
    {
        var interval = Duration.FromMinutes(rule.IntervalMinutes!.Value);
        var end = now + AthkarHorizon;
        var future = existing.Where(time => time > now).Distinct().OrderBy(time => time).ToList();
        var missing = new List<Instant>();
        var remaining = Math.Min(count, AthkarLimit - future.Count);
        var cursor = rule.First > now ? rule.First : now + interval;
        foreach (var scheduled in future.Where(time => time < end))
        {
            while (remaining > 0 && cursor < scheduled - Duration.FromMinutes(1))
            {
                missing.Add(cursor); remaining--; cursor += interval;
            }
            cursor = scheduled + interval;
        }
        while (remaining > 0 && cursor < end)
        {
            missing.Add(cursor); remaining--; cursor += interval;
        }
        return missing;
    }
}
