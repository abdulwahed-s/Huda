using System.Security;

namespace Huda.PrayerTaskbar.Core;

/// Scheduled reminders and previews share content; playback remains independent.
public static class PrayerToastContent
{
    /// Each toast is about its own prayer only; nothing else is added to the body.
    public static string Xml(TaskbarConfiguration config, PrayerEvent prayer, string payload = "")
    {
        // Built when the toast is scheduled: the prayer's own date decides Jumu'ah.
        var format = new PrayerFormat(config.Presentation);
        var zone = config.Location?.TimeZoneId ?? "UTC";
        var name = format.PrayerName(prayer, zone);
        var title = config.Presentation.Label("prayerNotificationTitle").Replace("{prayer}", name);
        // The time follows the sentence, so its full stop goes ("صلاتكم، ٣:٠١ م", not ".،").
        // Toasts are set in Segoe UI, where the middle dot beside Arabic-script
        // digits reads fine; only right-to-left text takes its own comma.
        var body = config.Presentation.Label("prayerNotificationBody").Replace("{prayer}", name).TrimEnd().TrimEnd('.', '۔', '।') +
            (config.Presentation.Rtl ? format.Separator : " · ") + format.Clock(prayer.Time, zone);
        return $"<toast duration=\"long\" launch=\"{Escape(payload)}\" useButtonStyle=\"true\"><visual><binding template=\"ToastGeneric\"><text>{Escape(title)}</text><text>{Escape(body)}</text></binding></visual><audio silent=\"true\"/><actions/></toast>";
    }
    /// A reminder some minutes before a prayer, shown while Huda runs.
    public static string AdvanceXml(TaskbarConfiguration config, PrayerEvent prayer, int minutes)
    {
        var format = new PrayerFormat(config.Presentation);
        var name = format.PrayerName(prayer, config.Location?.TimeZoneId ?? "UTC");
        var body = config.Presentation.Label("prayerAdvanceBody").Replace("{prayer}", name)
            .Replace("{minutes}", format.Number(minutes));
        return $"<toast><visual><binding template=\"ToastGeneric\"><text>{Escape(name)}</text><text>{Escape(body)}</text></binding></visual><audio silent=\"true\"/></toast>";
    }
    private static string Escape(string value) => SecurityElement.Escape(value)!;
}
