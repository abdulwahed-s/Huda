using System.Globalization;
using System.Text.RegularExpressions;
using NodaTime;

namespace Huda.PrayerTaskbar.Core;

/// Times, numbers, dates and prayer names the way the app shows them: the
/// Numerals and Time format settings (Settings › Appearance) and Huda's own
/// AM/PM words, all sent by Flutter. Mirrors `HudaFormat` in
/// lib/core/theme/huda_format.dart and `MacPrayerFormat` on the Mac; no
/// surface uses the culture's digits, day periods or 12/24-hour choice.
public sealed partial class PrayerFormat(Presentation presentation)
{
    /// The wire names. "arabic" is Arabic-Indic and "easternArabic" the Urdu
    /// digits, as older builds named them; "bengali" arrives in `digitSystem`.
    public static readonly string[] DigitSystems = ["western", "arabic", "easternArabic", "bengali"];

    private static readonly Dictionary<string, char> Zeros = new()
    {
        ["arabic"] = '\u0660', ["easternArabic"] = '\u06F0', ["bengali"] = '\u09E6',
    };

    public Presentation Presentation { get; } = presentation;

    /// The digits drawn: the newer `digitSystem` when sent, else `numerals`.
    public string DigitSystem => Presentation.DigitSystem ?? Presentation.Numerals;

    private string Language => Presentation.Locale.Split('_', '-')[0];

    /// Arabic-script digits in a left-to-right language: bidi swaps two numbers
    /// with only punctuation between them ("December ١١, ٢٠٢٦" reads
    /// "٢٠٢٦ ,١١"), so each number gets a left-to-right mark after it.
    public bool MarksNumbers => DigitSystem is "arabic" or "easternArabic" &&
        Language is not ("ar" or "ur" or "fa" or "he");

    [GeneratedRegex("[\u0660-\u0669\u06F0-\u06F9]+(?:[:.,\u066B\u066C/][\u0660-\u0669\u06F0-\u06F9]+)*")]
    private static partial Regex ArabicScriptNumber();

    /// Western digits in [text] to the chosen digits; the rest passes through.
    /// [marked] false leaves out the bidi marks, for a number set on its own.
    public string Digits(string text, bool marked = true)
    {
        var mapped = MapDigits(text, DigitSystem);
        return marked && MarksNumbers
            ? ArabicScriptNumber().Replace(mapped, match =>
                match.Index + match.Length < mapped.Length && mapped[match.Index + match.Length] == '\u200E'
                    ? match.Value : match.Value + "\u200E")
            : mapped;
    }

    /// Translated text whose digits may already be localized ("أبو داود ١٠٤٧"):
    /// any digits to the chosen system, like Dart's `DigitSystem.localize`.
    public string Localize(string text, bool marked = true) => Digits(ToAscii(text), marked);

    /// Western digits to [system]'s, without bidi marks.
    public static string MapDigits(string text, string system) => Zeros.TryGetValue(system, out var zero)
        ? string.Concat(text.Select(c => c is >= '0' and <= '9' ? (char)(zero + c - '0') : c)) : text;

    /// An integer without grouping, at least [minimumDigits] long.
    public string Number(long value, int minimumDigits = 1, bool marked = true) =>
        Digits((value < 0 ? "-" : "") + Math.Abs(value).ToString(CultureInfo.InvariantCulture)
            .PadLeft(minimumDigits, '0'), marked);

    /// Between a number and neighbouring text: in Amiri a middle dot beside
    /// Arabic-script digits reads as the digit zero (٠).
    public string Separator => DigitSystem is "arabic" or "easternArabic" ? "، " : " · ";

    /// The clock and its day period: ("5:10", "PM") or ("17:10", null).
    public (string Time, string? Period) ClockParts(LocalTime time)
    {
        var mm = time.Minute.ToString("00", CultureInfo.InvariantCulture);
        if (Presentation.Use24HourClock)
            return (Digits(time.Hour.ToString("00", CultureInfo.InvariantCulture) + ":" + mm, false), null);
        var twelve = time.Hour % 12 == 0 ? 12 : time.Hour % 12;
        return (Digits(twelve.ToString(CultureInfo.InvariantCulture) + ":" + mm, false),
            Presentation.Label(time.Hour < 12 ? "am" : "pm"));
    }

    public (string Time, string? Period) ClockParts(Instant instant, string zoneId) =>
        ClockParts(instant.InZone(DateTimeZoneProviders.Tzdb[zoneId]).TimeOfDay);

    /// "17:10", "5:10 PM", "٥:١٠ م", "ÖS 5:10".
    public string Clock(LocalTime time)
    {
        var (clock, period) = ClockParts(time);
        var text = period is null ? clock : Presentation.Label("timeWithPeriod")
            .Replace("{time}", clock).Replace("{period}", period);
        return Digits(text);
    }

    public string Clock(Instant instant, string zoneId) =>
        Clock(instant.InZone(DateTimeZoneProviders.Tzdb[zoneId]).TimeOfDay);

    /// The app language's culture on the civil (Gregorian) calendar: some
    /// Arabic cultures default to Umm al-Qura.
    public CultureInfo Culture
    {
        get
        {
            CultureInfo culture;
            try { culture = (CultureInfo)CultureInfo.GetCultureInfo(Presentation.Locale.Replace('_', '-')).Clone(); }
            catch (CultureNotFoundException) { culture = (CultureInfo)CultureInfo.InvariantCulture.Clone(); }
            if (culture.DateTimeFormat.Calendar is not GregorianCalendar)
                culture.DateTimeFormat.Calendar = new GregorianCalendar();
            return culture;
        }
    }

    /// A date in a .NET pattern ("dddd d MMMM") in the app language, with the
    /// chosen digits.
    public string Date(LocalDate date, string pattern) =>
        Digits(ToAscii(date.ToDateTimeUnspecified().ToString(pattern, Culture)));

    /// Arabic-Indic, Urdu/Persian and Bengali digits to ASCII.
    public static string ToAscii(string text) => string.Concat(text.Select(c => c switch
    {
        >= '\u0660' and <= '\u0669' => (char)(c - '\u0660' + '0'),
        >= '\u06F0' and <= '\u06F9' => (char)(c - '\u06F0' + '0'),
        >= '\u09E6' and <= '\u09EF' => (char)(c - '\u09E6' + '0'),
        _ => c,
    }));

    /// Dhuhr is Jumu'ah on Fridays, judged in the prayer's own time zone.
    public static string PrayerKey(string key, Instant instant, string zoneId) =>
        key == "dhuhr" && DateTimeZoneProviders.Tzdb.GetZoneOrNull(zoneId) is { } zone &&
            instant.InZone(zone).DayOfWeek == IsoDayOfWeek.Friday ? "jumuah" : key;

    /// The prayer's name on that day: "Jumu'ah" for a Friday Dhuhr, "Dhuhr"
    /// when an older presentation has no Jumu'ah label.
    public string PrayerName(string key, Instant instant, string zoneId)
    {
        var dayKey = PrayerKey(key, instant, zoneId);
        return Presentation.Strings.TryGetValue(dayKey, out var name) && !string.IsNullOrWhiteSpace(name)
            ? name : Presentation.Label(key);
    }

    public string PrayerName(PrayerEvent prayer, string? zoneId) =>
        zoneId is null ? Presentation.Label(prayer.Key) : PrayerName(prayer.Key, prayer.Time, zoneId);
}
