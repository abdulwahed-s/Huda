using System.Globalization;
using NodaTime;

namespace Huda.PrayerTaskbar.Core;

public sealed record MissedToast(string Tag, Instant DueAt, string? PrayerKey = null);

public static class MissedToastPolicy
{
    public static readonly Duration Settle = Duration.FromMinutes(1);

    public static readonly Duration ReminderLimit = Duration.FromHours(2);

    public static readonly Duration PrayerFallback = Duration.FromHours(1);

    public static bool IsMissed(Instant dueAt, Instant now) => dueAt < now - Settle;

    public static IReadOnlyList<MissedToast> ToShow(
        IEnumerable<MissedToast> missed, Instant now, Func<MissedToast, Instant?> prayerEnd)
    {
        MissedToast? prayer = null;
        var reminders = new Dictionary<long, MissedToast>();
        foreach (var toast in missed)
        {
            if (!IsMissed(toast.DueAt, now) ||
                !long.TryParse(toast.Tag, NumberStyles.None, CultureInfo.InvariantCulture, out var id)) continue;
            if (id is >= 300_000_000 and < 400_000_000)
            {
                if (prayer is null || toast.DueAt > prayer.DueAt) prayer = toast;
            }
            else if (!ReminderSchedule.IsAthkarId(id) && now - toast.DueAt <= ReminderLimit)
            {
                var key = ReminderSchedule.WindowsReminderOf(id) ?? id;
                if (!reminders.TryGetValue(key, out var kept) || toast.DueAt > kept.DueAt) reminders[key] = toast;
            }
        }
        var shown = reminders.Values.ToList();
        if (prayer is not null && now < (prayerEnd(prayer) ?? prayer.DueAt + PrayerFallback)) shown.Add(prayer);
        return shown.OrderBy(item => item.DueAt).ToList();
    }
}
