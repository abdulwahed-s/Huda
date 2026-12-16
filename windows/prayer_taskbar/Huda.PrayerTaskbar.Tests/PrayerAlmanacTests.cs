using Huda.PrayerTaskbar.Core;
using NodaTime;
using Xunit;

namespace Huda.PrayerTaskbar.Tests;

/// The almanac's moments, matching `PrayerMenuSnapshot.lineKey(at:)` on the Mac.
public sealed class PrayerAlmanacTests
{
    private const string Zone = "Asia/Muscat";
    private static readonly DateTimeZone Muscat = DateTimeZoneProviders.Tzdb[Zone];
    // Wednesday 9 December 2026 in Sohar; Thursday the 10th and Friday the 11th share the times.
    private static readonly (string Key, int Hour, int Minute)[] Times =
        [("fajr", 5, 24), ("sunrise", 6, 45), ("dhuhr", 12, 10), ("asr", 15, 11), ("maghrib", 17, 26), ("isha", 18, 43)];

    private static Instant At(int day, int hour, int minute, int second = 0) =>
        new LocalDateTime(2026, 12, day, hour, minute, second).InZoneStrictly(Muscat).ToInstant();

    private static ScheduleSnapshot Snapshot(int day)
    {
        var events = new List<PrayerEvent>();
        for (var d = day - 1; d <= day + 1; d++)
            foreach (var (key, hour, minute) in Times)
                if (key != "sunrise") events.Add(new PrayerEvent(key, new LocalDate(2026, 12, d), At(d, hour, minute)));
        var daily = new DailySchedule(new LocalDate(2026, 12, day),
            Times.ToDictionary(item => item.Key, item => (Instant?)At(day, item.Hour, item.Minute)));
        return new ScheduleSnapshot(new LocalDate(2026, 12, day), daily, events.OrderBy(item => item.Time).ToArray(), null);
    }

    private static string? Line(int day, int hour, int minute, int second = 0) =>
        PrayerAlmanac.LineKey(Snapshot(day), At(day, hour, minute, second), Zone);

    [Theory]
    // Ten minutes before a prayer: wudu, up to the moment it comes in.
    [InlineData(15, 0, 59, "beforeAsr")]
    [InlineData(15, 1, 0, "wudu")]
    [InlineData(15, 10, 59, "wudu")]
    // The adhan's first four minutes, then the iqamah window (Asr: 20 minutes).
    [InlineData(15, 11, 0, "adhan")]
    [InlineData(15, 14, 59, "adhan")]
    [InlineData(15, 15, 0, "iqamah")]
    [InlineData(15, 30, 59, "iqamah")]
    [InlineData(15, 31, 0, "evening")]
    // Fajr's window is for its sunnah; then the morning, until sunrise.
    [InlineData(5, 28, 0, "fajrSunnah")]
    [InlineData(5, 49, 0, "morning")]
    [InlineData(6, 44, 59, "morning")]
    // Sunrise and twenty minutes after: nothing is suggested.
    [InlineData(6, 45, 0, null)]
    [InlineData(7, 4, 59, null)]
    [InlineData(7, 5, 0, "duha")]
    [InlineData(11, 24, 59, "duha")]
    [InlineData(11, 25, 0, "beforeDhuhr")]
    [InlineData(12, 30, 0, "middle")]
    [InlineData(14, 25, 59, "middle")]
    [InlineData(14, 26, 0, "beforeAsr")]
    [InlineData(17, 31, 0, "afterMaghrib")]
    // Two hours after Isha's iqamah: witr; then the night, its last third for duʿa.
    [InlineData(19, 3, 0, "witr")]
    [InlineData(21, 2, 59, "witr")]
    [InlineData(21, 3, 0, "kursi")]
    [InlineData(1, 0, 0, "kursi")]
    [InlineData(1, 30, 0, "lastThird")]
    [InlineData(5, 13, 59, "lastThird")]
    [InlineData(5, 14, 0, "wudu")]
    public void WednesdayLines(int hour, int minute, int second, string? expected) =>
        Assert.Equal(expected, Line(9, hour, minute, second));

    [Theory]
    [InlineData(9, 30, "kahf")]
    [InlineData(11, 30, "salawat")]
    [InlineData(13, 0, "salawat")]
    [InlineData(16, 0, "fridayHour")]
    public void FridayLines(int hour, int minute, string expected) => Assert.Equal(expected, Line(11, hour, minute));

    [Fact]
    public void TheLastThirdStartsTwoThirdsIntoTheNight()
    {
        // Maghrib 17:26 to Fajr 05:24 is 11h 58m; its last third begins at 01:24:40.
        Assert.Equal("kursi", Line(10, 1, 24, 39));
        Assert.Equal("lastThird", Line(10, 1, 24, 40));
    }

    [Fact]
    public void NoLineWithoutTimesOrWithAnError() =>
        Assert.Null(PrayerAlmanac.LineKey(Snapshot(9) with { Error = "calendarUnavailable" }, At(9, 13, 0), Zone));

    [Theory]
    [InlineData(IsoDayOfWeek.Saturday, "bone")]
    [InlineData(IsoDayOfWeek.Sunday, "bird")]
    [InlineData(IsoDayOfWeek.Monday, "tooth")]
    [InlineData(IsoDayOfWeek.Tuesday, "ceiling")]
    [InlineData(IsoDayOfWeek.Wednesday, "circles")]
    [InlineData(IsoDayOfWeek.Thursday, "sebka")]
    [InlineData(IsoDayOfWeek.Friday, "hexafoil")]
    public void WeekdayEngravings(IsoDayOfWeek day, string pattern) => Assert.Equal(pattern, PrayerAlmanac.Pattern(day));

    [Fact]
    public void TheDiamondTravelsFromThePreviousPrayer()
    {
        var snapshot = Snapshot(9);
        var now = At(9, 13, 40, 30);
        var moment = snapshot.Moment(now)!;
        // Dhuhr 12:10 to Asr 15:11 is 181 minutes; 13:40:30 is half way.
        Assert.Equal(0.5, PrayerAlmanac.Progress(snapshot, moment, now), 3);
        var current = snapshot.Moment(At(9, 15, 20))!;
        Assert.Equal(1, PrayerAlmanac.Progress(snapshot, current, At(9, 15, 20)));
    }

    private static TaskbarConfiguration Config(string style = "iconNameCountdown", bool seconds = false)
    {
        var sample = ContractsTests.Sample();
        return sample with
        {
            Location = sample.Location! with { TimeZoneId = Zone },
            Preferences = sample.Preferences with { Style = style, ShowSeconds = seconds },
            Presentation = sample.Presentation with { Use24HourClock = false, Strings = new(sample.Presentation.Strings)
            {
                ["asr"] = "Asr", ["dhuhr"] = "Dhuhr", ["jumuah"] = "Jumu'ah", ["nameCountdown"] = "{prayer} in {time}",
                ["nameElapsed"] = "{prayer} {time}", ["hourUnit"] = "h", ["minuteUnit"] = "m", ["secondUnit"] = "s",
                ["am"] = "AM", ["pm"] = "PM", ["timeWithPeriod"] = "{time} {period}",
            } },
        };
    }

    [Fact]
    public void SideTaskbarsStackTheNameOverTheTime()
    {
        var caption = PrayerAlmanac.Caption(Config(), Snapshot(9), At(9, 13, 20))!;
        var stacked = caption.Stacked.ToList();
        var split = stacked.FindIndex(piece => piece.Break);
        Assert.True(stacked[0].Name);
        Assert.Equal("Asr", stacked[0].Text);
        Assert.Equal(1, split);
        Assert.Equal("1h 51m", string.Concat(stacked.Skip(split + 1).Select(piece => piece.Text)));
        // Arriving, there is only the name.
        var arriving = PrayerAlmanac.Caption(Config(), Snapshot(9), At(9, 15, 11, 30))!;
        Assert.DoesNotContain(arriving.Stacked, piece => piece.Break);
    }

    [Fact]
    public void CaptionUsesTheAppsWording()
    {
        Assert.Equal("Asr in 1h 51m", PrayerAlmanac.Caption(Config(), Snapshot(9), At(9, 13, 20))!.Text);
        Assert.Equal("Asr in 8m", PrayerAlmanac.Caption(Config(), Snapshot(9), At(9, 15, 3))!.Text);
        Assert.Equal("Asr +12m", PrayerAlmanac.Caption(Config(), Snapshot(9), At(9, 15, 23, 40))!.Text);
        Assert.Equal("Asr 3:11 PM", PrayerAlmanac.Caption(Config("iconNameClock"), Snapshot(9), At(9, 13, 20))!.Text);
        Assert.Equal("Asr in 1h 51m 00s", PrayerAlmanac.Caption(Config(seconds: true), Snapshot(9), At(9, 13, 20))!.Text);
        Assert.Equal("Jumu'ah in 40m", PrayerAlmanac.Caption(Config(), Snapshot(11), At(11, 11, 30))!.Text);
    }

    [Fact]
    public void AsAPrayerComesInOnlyItsNameShows()
    {
        var caption = PrayerAlmanac.Caption(Config(), Snapshot(9), At(9, 15, 12))!;
        Assert.True(caption.Arriving);
        Assert.Equal("Asr", caption.Text);
        Assert.False(PrayerAlmanac.Caption(Config(), Snapshot(9), At(9, 15, 13))!.Arriving);
        Assert.True(PrayerAlmanac.Caption(Config(), Snapshot(9), At(9, 15, 3))!.Approaching);
    }

    [Fact]
    public void HeadlineCountsSecondsInTheLastTenMinutes()
    {
        var format = new PrayerFormat(Config().Presentation);
        var snapshot = Snapshot(9);
        string Text(Instant now) => string.Concat(PrayerAlmanac.Headline(snapshot.Moment(now)!, now, format)!.Select(p => p.Text));
        Assert.Equal("1h51m", Text(At(9, 13, 20)));
        Assert.Equal("8m05s", Text(At(9, 15, 2, 55)));
        // Until iqamah while Asr is current (after the two-minute arrival).
        Assert.Equal("8m", Text(At(9, 15, 23)));
        Assert.Null(PrayerAlmanac.Headline(snapshot.Moment(At(9, 15, 11, 30))!, At(9, 15, 11, 30), format));
    }

    [Theory]
    [InlineData(TaskbarEdge.Bottom, 860, 288, 1220, 548)]
    [InlineData(TaskbarEdge.Top, 860, 60, 1220, 320)]
    [InlineData(TaskbarEdge.Left, 74, 240, 434, 500)]
    [InlineData(TaskbarEdge.Right, 1486, 240, 1846, 500)]
    public void TheFlyoutOpensFromTheTaskbarsEdge(TaskbarEdge edge, int left, int top, int right, int bottom)
    {
        var anchor = edge switch
        {
            TaskbarEdge.Bottom => new PixelRect(1000, 560, 1080, 608),
            TaskbarEdge.Top => new PixelRect(1000, 0, 1080, 48),
            TaskbarEdge.Left => new PixelRect(0, 340, 62, 400),
            _ => new PixelRect(1858, 340, 1920, 400),
        };
        var work = edge switch
        {
            TaskbarEdge.Bottom => new PixelRect(0, 0, 1920, 560),
            TaskbarEdge.Top => new PixelRect(0, 48, 1920, 1080),
            TaskbarEdge.Left => new PixelRect(62, 0, 1920, 1080),
            _ => new PixelRect(0, 0, 1858, 1080),
        };
        Assert.Equal(new PixelRect(left, top, right, bottom), FlyoutPlacement.Place(anchor, work, edge, 360, 260, 12));
    }

    [Fact]
    public void TheFlyoutStaysInsideTheWorkArea()
    {
        var placed = FlyoutPlacement.Place(new PixelRect(1880, 1032, 1920, 1080), new PixelRect(0, 0, 1920, 1032),
            TaskbarEdge.Bottom, 360, 2000, 12);
        Assert.Equal(new PixelRect(1548, 12, 1908, 1020), placed);
    }

    [Theory]
    [InlineData(0, 1032, 1920, 1080, TaskbarEdge.Bottom)]
    [InlineData(0, 0, 1920, 48, TaskbarEdge.Top)]
    [InlineData(0, 0, 62, 1080, TaskbarEdge.Left)]
    [InlineData(1858, 0, 1920, 1080, TaskbarEdge.Right)]
    public void EdgeOfTheTaskbar(int left, int top, int right, int bottom, TaskbarEdge edge) =>
        Assert.Equal(edge, FlyoutPlacement.Edge(new PixelRect(left, top, right, bottom), new PixelRect(0, 0, 1920, 1080)));
}
