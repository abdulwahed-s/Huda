using System.Security;

namespace Huda.PrayerTaskbar.Core;

public static class PrayerToastContent
{
    public static string Xml(TaskbarConfiguration config, PrayerEvent prayer, string payload = "")
    {
        var format = new PrayerFormat(config.Presentation);
        var zone = config.Location?.TimeZoneId ?? "UTC";
        var name = format.PrayerName(prayer, zone);
        var title = config.Presentation.Label("prayerNotificationTitle").Replace("{prayer}", name);
        var body = config.Presentation.Label("prayerNotificationBody").Replace("{prayer}", name).TrimEnd().TrimEnd('.', '۔', '।') +
            (config.Presentation.Rtl ? format.Separator : " · ") + format.Clock(prayer.Time, zone);
        return $"<toast duration=\"long\" launch=\"{Escape(payload)}\" useButtonStyle=\"true\"><visual><binding template=\"ToastGeneric\"><text>{Escape(title)}</text><text>{Escape(body)}</text></binding></visual><audio silent=\"true\"/><actions/></toast>";
    }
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
