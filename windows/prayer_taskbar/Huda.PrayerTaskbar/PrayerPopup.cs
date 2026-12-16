using System.Runtime.InteropServices;
using Huda.PrayerTaskbar.Core;
using Microsoft.UI.Composition.SystemBackdrops;
using Microsoft.UI.Windowing;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Automation.Peers;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Documents;
using Microsoft.UI.Xaml.Input;
using Microsoft.UI.Xaml.Media;
using Microsoft.UI.Xaml.Media.Imaging;
using Microsoft.UI.Xaml.Shapes;
using NodaTime;
using Windows.Graphics;
using Windows.Storage.Streams;
using Windows.UI;
using Windows.UI.ViewManagement;

namespace Huda.PrayerTaskbar;

/// The almanac (direction A, owner 2026-12-09): the Mac page as a Windows 11
/// flyout. The headline counts down to the next prayer, one line from the
/// Qur'an or Sunnah fits the moment, and a contents page lists the day's
/// prayers with a gilt diamond travelling toward the next. It opens from the
/// taskbar's edge, on acrylic tinted with the user's palette.
internal sealed class PrayerPopup
{
    public Window Window { get; } = new();
    private const double PopupWidth = 360;
    private static readonly bool Windows11 = Environment.OSVersion.Version.Build >= 22000;
    private readonly ContentControl _host = new() { IsTabStop = true, UseSystemFocusVisuals = false,
        HorizontalContentAlignment = HorizontalAlignment.Stretch, VerticalContentAlignment = VerticalAlignment.Stretch };
    private readonly Grid _root = new() { Width = PopupWidth, XYFocusKeyboardNavigation = XYFocusKeyboardNavigationMode.Enabled };
    private readonly Border _tint = new(), _glow = new();
    private readonly Grid _page = new() { Padding = new Thickness(20, 18, 20, 14) };
    private readonly Image _engraving = new() { Width = 120, Height = 120, IsHitTestVisible = false,
        VerticalAlignment = VerticalAlignment.Bottom, HorizontalAlignment = HorizontalAlignment.Right,
        Margin = new Thickness(0, 0, -56, -56) };
    private readonly Border _status = new() { BorderThickness = new Thickness(0, 0, 0, 1),
        Padding = new Thickness(0, 0, 0, 10), Margin = new Thickness(0, -2, 0, 12) };
    private readonly StackPanel _statusLines = new() { Spacing = 8 };
    private readonly StackPanel _main = new();
    private readonly TextBlock _eyebrow = new() { TextTrimming = TextTrimming.CharacterEllipsis, MaxLines = 1 };
    private readonly Grid _headline = new() { Height = 64, Margin = new Thickness(0, 4, 0, 0) };
    private readonly Odometer _odometer = new();
    private readonly TextBlock _arrival = new() { VerticalAlignment = VerticalAlignment.Bottom, MaxLines = 1 };
    private readonly TextBlock _subline = new() { TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 6, 0, 0) };
    private readonly StackPanel _voice = new() { Margin = new Thickness(0, 6, 0, 0) };
    private readonly TextBlock _line = new() { TextWrapping = TextWrapping.Wrap };
    private readonly TextBlock _source = new() { Margin = new Thickness(0, 1, 0, 0) };
    private readonly StackPanel _contents = new() { Margin = new Thickness(0, 10, 0, 0) };
    private readonly TextBlock _place = new() { TextTrimming = TextTrimming.CharacterEllipsis, MaxLines = 1, Margin = new Thickness(0, 6, 0, 0) };
    private readonly StackPanel _setup = new() { Visibility = Visibility.Collapsed };
    private readonly TextBlock _setupTitle = new(), _setupMessage = new() { TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 8, 0, 4) };
    private readonly Grid _footer = new() { Height = 46, Padding = new Thickness(12, 0, 12, 0), BorderThickness = new Thickness(0, 1, 0, 0) };
    private readonly Button _settings = Quiet(), _open = Quiet();
    private readonly TextBlock _settingsLabel = new(), _openLabel = new(), _settingsKey = new() { Text = "Ctrl+," };
    private readonly Border _settingsKeyFrame = new() { BorderThickness = new Thickness(1), CornerRadius = new CornerRadius(4),
        Padding = new Thickness(4, 0, 4, 1), Margin = new Thickness(7, 0, 0, 0), VerticalAlignment = VerticalAlignment.Center,
        FlowDirection = FlowDirection.LeftToRight };
    private readonly List<Row> _rows = [];
    private readonly Dictionary<Color, SolidColorBrush> _brushes = [];
    public event Action? StopAdhan;
    public event Action? DismissFocus;
    private readonly AccessibilitySettings _accessibility = new();
    private readonly Microsoft.UI.Dispatching.DispatcherQueue _dispatcher = Microsoft.UI.Dispatching.DispatcherQueue.GetForCurrentThread();
    private NativeMethods.Rect? _anchor;
    private bool _closing, _audio, _focus;
    private TaskbarConfiguration? _config;
    private ScheduleSnapshot? _schedule;
    private Instant _now;
    private string? _peek, _lineKey, _arrived, _backdrop;
    private DateTime _openedAt = DateTime.MinValue;
    private AlmanacColors? _colors;
    public bool Visible => Window.AppWindow.IsVisible;

    private sealed record Row(string Key, ContentControl Host, Grid Grid, TextBlock Mark, TextBlock Name, Leader Leader,
        TextBlock Time, TextBlock Period);

    public PrayerPopup(Func<bool> pointerOverTrigger)
    {
        _root.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        _root.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        Grid.SetRowSpan(_tint, 2); Grid.SetRowSpan(_glow, 2);
        _root.Children.Add(_tint); _root.Children.Add(_glow);
        _engraving.RenderTransform = new TranslateTransform();
        _page.Children.Add(_engraving);
        var content = new StackPanel();
        _page.Children.Add(content);
        _page.SizeChanged += (_, args) => _page.Clip = new RectangleGeometry
            { Rect = new Windows.Foundation.Rect(0, 0, args.NewSize.Width, args.NewSize.Height) };
        _root.Children.Add(_page);

        _status.Child = _statusLines;
        content.Children.Add(_status);
        _headline.Children.Add(_odometer.Panel); _headline.Children.Add(_arrival);
        _odometer.Panel.VerticalAlignment = VerticalAlignment.Bottom;
        AutomationProperties.SetLiveSetting(_odometer.Panel, AutomationLiveSetting.Off);
        _voice.Children.Add(_line); _voice.Children.Add(_source);
        _contents.Background = new SolidColorBrush(Microsoft.UI.Colors.Transparent);
        _contents.PointerExited += (_, _) => Settle();
        foreach (var child in new UIElement[] { _eyebrow, _headline, _subline, _voice, _contents, _place })
            _main.Children.Add(child);
        content.Children.Add(_main);
        // The way to fix it is the footer's Prayer Settings.
        _setup.Children.Add(_setupTitle); _setup.Children.Add(_setupMessage);
        content.Children.Add(_setup);
        AutomationProperties.SetAccessibilityView(_engraving, AccessibilityView.Raw);

        foreach (var key in TaskbarConfiguration.PrayerKeys)
        {
            var grid = new Grid { ColumnSpacing = 0, CornerRadius = new CornerRadius(4),
                Background = new SolidColorBrush(Microsoft.UI.Colors.Transparent) };
            foreach (var width in new[] { new GridLength(16), GridLength.Auto, new GridLength(1, GridUnitType.Star), GridLength.Auto, GridLength.Auto })
                grid.ColumnDefinitions.Add(new ColumnDefinition { Width = width });
            var mark = new TextBlock { Text = "◆", FontSize = 9, VerticalAlignment = VerticalAlignment.Center, Opacity = 0 };
            var name = new TextBlock { VerticalAlignment = VerticalAlignment.Center, TextTrimming = TextTrimming.CharacterEllipsis };
            var leader = new Leader();
            leader.Root.Margin = new Thickness(6, 2, 6, 0);
            var time = new TextBlock { VerticalAlignment = VerticalAlignment.Center, FlowDirection = FlowDirection.LeftToRight };
            var period = new TextBlock { VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(4, 2, 0, 0) };
            AutomationProperties.SetAccessibilityView(mark, AccessibilityView.Raw);
            Grid.SetColumn(name, 1); Grid.SetColumn(leader.Root, 2); Grid.SetColumn(time, 3); Grid.SetColumn(period, 4);
            foreach (var child in new UIElement[] { mark, name, leader.Root, time, period }) grid.Children.Add(child);
            var host = new ContentControl { Content = grid, IsTabStop = true, UseSystemFocusVisuals = true,
                HorizontalContentAlignment = HorizontalAlignment.Stretch, CornerRadius = new CornerRadius(4),
                Padding = new Thickness(0), Height = 30 };
            var row = new Row(key, host, grid, mark, name, leader, time, period);
            // The whole row answers the pointer, not just its words; moving
            // between rows changes the peek without falling back in between.
            host.PointerEntered += (_, _) => Peek(key, true);
            host.GotFocus += (_, _) => Peek(key, true);
            // Focus moving to the next row arrives after this; settle once it has.
            host.LostFocus += (_, _) => _dispatcher.TryEnqueue(Settle);
            _contents.Children.Add(host);
            _rows.Add(row);
        }

        var settings = new StackPanel { Orientation = Orientation.Horizontal };
        _settingsKeyFrame.Child = _settingsKey;
        settings.Children.Add(_settingsLabel); settings.Children.Add(_settingsKeyFrame);
        _settings.Content = settings; _open.Content = _openLabel;
        _open.HorizontalAlignment = HorizontalAlignment.Right;
        _settings.HorizontalAlignment = HorizontalAlignment.Left;
        _footer.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        _footer.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        Grid.SetColumn(_open, 1);
        _footer.Children.Add(_settings); _footer.Children.Add(_open);
        Grid.SetRow(_footer, 1);
        _root.Children.Add(_footer);
        _settings.Click += (_, _) => { Hide(); HudaActivation.Open(true); };
        _open.Click += (_, _) => { Hide(); HudaActivation.Open("home"); };
        var accelerator = new KeyboardAccelerator { Key = (Windows.System.VirtualKey)188, Modifiers = Windows.System.VirtualKeyModifiers.Control };
        accelerator.Invoked += (_, args) => { args.Handled = true; Hide(); HudaActivation.Open(true); };
        _root.KeyboardAccelerators.Add(accelerator);
        _root.KeyboardAcceleratorPlacementMode = KeyboardAcceleratorPlacementMode.Hidden;

        _host.Content = _root;
        Window.Content = _host;
        Window.Title = "Huda";
        Window.AppWindow.IsShownInSwitchers = false;
        var presenter = OverlappedPresenter.CreateForDialog();
        presenter.SetBorderAndTitleBar(true, false);
        presenter.IsAlwaysOnTop = true; presenter.IsResizable = false;
        presenter.IsMaximizable = false; presenter.IsMinimizable = false;
        Window.AppWindow.SetPresenter(presenter);
        _host.KeyDown += (_, args) => {
            if (args.Key == Windows.System.VirtualKey.Escape) { args.Handled = true; Hide(); }
            // Windows' flyouts move through their items with the arrow keys.
            if (args.Key is Windows.System.VirtualKey.Down or Windows.System.VirtualKey.Up)
            {
                // The rows in order, then the footer; from the page itself, the first row.
                Control[] stops = [.. _main.Visibility == Visibility.Visible ? _rows.Select(row => (Control)row.Host) : [],
                    _settings, _open];
                var focused = FocusManager.GetFocusedElement(_root.XamlRoot) as Control;
                var index = Array.IndexOf(stops, focused);
                var down = args.Key == Windows.System.VirtualKey.Down;
                var next = index < 0 ? (down ? 0 : stops.Length - 1) : Math.Clamp(index + (down ? 1 : -1), 0, stops.Length - 1);
                args.Handled = stops[next].Focus(FocusState.Keyboard);
            }
        };
        Window.Activated += (_, args) => {
            // Explorer takes focus before Button.Click / tray mouse-up. Keep the
            // visible state until that trigger's toggle can close the popup.
            if (args.WindowActivationState == WindowActivationState.Deactivated && !pointerOverTrigger()) Hide();
        };
        Window.AppWindow.Closing += (_, args) => { if (!_closing) { args.Cancel = true; Hide(); } };
    }

    /// The pointer has left the rows or focus has moved: peek the focused row, if any.
    private void Settle()
    {
        if (_root.XamlRoot is null) return;
        var focused = FocusManager.GetFocusedElement(_root.XamlRoot);
        // Only keyboard focus holds a peek; a clicked row lets go with the pointer.
        var row = _rows.FirstOrDefault(row => ReferenceEquals(row.Host, focused) && row.Host.FocusState == FocusState.Keyboard);
        if (row is not null) Peek(row.Key, true);
        else if (_peek is { } key) Peek(key, false);
    }

    private void Peek(string key, bool on)
    {
        if (on && _peek == key) return;
        if (on) _peek = key;
        else if (_peek == key) _peek = null;
        else return;
        if (_config is not null) Update(_config, _schedule, _now);
    }

    public void Update(TaskbarConfiguration config, ScheduleSnapshot? schedule, Instant now)
    {
        _config = config; _schedule = schedule; _now = now;
        var p = config.Presentation;
        var format = new PrayerFormat(p);
        var theme = TaskbarSurface.Theme(p.ThemeMode);
        var dark = theme == ElementTheme.Dark;
        var highContrast = _accessibility.HighContrast;
        var acrylic = Windows11 && !highContrast;
        var c = AlmanacColors.Resolve(p, dark, highContrast, acrylic);
        _colors = c;
        _root.RequestedTheme = theme;
        _root.FlowDirection = p.Rtl ? FlowDirection.RightToLeft : FlowDirection.LeftToRight;
        ApplySurface(c, p.Rtl, acrylic);
        var zone = config.Location?.TimeZoneId;
        var moment = config.Location is not null && schedule?.Error is null ? schedule?.Moment(now, config.Preferences.IqamahMinutes) : null;
        UpdateStatus(config, format, moment, c);
        var opening = (DateTime.UtcNow - _openedAt).TotalSeconds < 0.62;

        // No prayer to show: a short page that says why, with the way to fix it.
        if (moment is null || zone is null || schedule is null)
        {
            _main.Visibility = Visibility.Collapsed; _setup.Visibility = Visibility.Visible;
            Style(_setupTitle, p, 10.5, c.Ornament, bold: true, eyebrow: true);
            _setupTitle.Text = Eyebrow(p, p.Label("prayerTimes"));
            Style(_setupMessage, p, 16, c.Soft, line: 1.35);
            _setupMessage.Text = config.Location is null ? p.Label("needsSetup")
                : schedule?.Error is { } error ? p.Label(error) : p.Label("noNextPrayer");
            UpdateFooter(p, c);
            Engrave(p, c, now, zone);
            Relayout();
            return;
        }
        _main.Visibility = Visibility.Visible; _setup.Visibility = Visibility.Collapsed;
        var today = schedule.Daily.Times;
        Instant? peekTime = _peek is { } peeked ? today.GetValueOrDefault(peeked) : null;
        if (peekTime is null) _peek = null;
        string Name(string key, Instant at) => format.PrayerName(key, at, zone);

        // The eyebrow: what the headline counts, and the day.
        var label = _peek is { } peekKey && peekTime is { } peekAt ? Name(peekKey, peekAt)
            : p.Label(moment.IsElapsed ? "now" : "nextPrayer");
        var day = now.InZone(DateTimeZoneProviders.Tzdb[zone]).Date;
        Style(_eyebrow, p, p.Rtl ? 13 : 10.5, c.Ornament, bold: true, eyebrow: true);
        Set(_eyebrow, Eyebrow(p, label + format.Separator + format.Date(day, "dddd d MMMM")));

        // The headline: the countdown rolls; the name shines as it comes in.
        var pieces = PrayerAlmanac.Headline(moment, now, format, peekTime);
        var font = PresentationAssets.AlmanacFont(p);
        var amiri = p.FontFamily == "Amiri";
        _odometer.Font = font; _odometer.DigitSystem = format.DigitSystem;
        _odometer.Size = amiri ? 56 : 48; _odometer.UnitSize = amiri ? 22 : 19; _odometer.SmallUnitSize = amiri ? 18 : 15;
        _odometer.Foreground = Brush(c.Strong);
        _odometer.UnitForeground = Brush(c.HighContrast ? c.Soft : AlmanacColors.Mix(c.Strong, c.Soft, 0.6));
        if (pieces is null)
        {
            _odometer.Panel.Visibility = Visibility.Collapsed; _arrival.Visibility = Visibility.Visible;
            var name = Name(moment.Prayer.Key, moment.Prayer.Time);
            Style(_arrival, p, 58, c.Strong, line: 1.1);
            Set(_arrival, name);
            var arrival = moment.Prayer.Key + moment.Prayer.Time;
            if (_arrived != arrival)
            {
                _arrived = arrival;
                if (!c.HighContrast) Shine.Run(_arrival, c.Strong, c.Shine, p.Rtl, _dispatcher);
            }
            AutomationProperties.SetName(_headline, name);
        }
        else
        {
            _odometer.Panel.Visibility = Visibility.Visible; _arrival.Visibility = Visibility.Collapsed;
            // Opening: set to zero at once, then roll up to the time.
            var zero = opening && Motion.Enabled && (DateTime.UtcNow - _openedAt).TotalSeconds < 0.14;
            _odometer.Set(zero
                ? pieces.Select(piece => piece.Digit ? piece with { Text = format.Number(0, 1, false) } : piece).ToArray()
                : pieces, Visible && !zero);
            AutomationProperties.SetName(_headline, string.Concat(pieces.Select(piece => piece.Text)));
        }

        // The subline: what the headline means, the prayer set bold.
        string template, time;
        string prayerName;
        if (_peek is { } k && peekTime is { } at)
        {
            template = p.Label(at > now ? "until" : "since"); prayerName = Name(k, at); time = format.Clock(at, zone);
        }
        else if (PrayerAlmanac.IsArriving(moment, now))
        {
            template = p.Label("arrived"); prayerName = Name(moment.Prayer.Key, moment.Prayer.Time);
            time = PrayerAlmanac.Countdown(moment.StateEnd - now, format);
        }
        else if (moment.IsElapsed)
        {
            template = p.Label("untilIqamah"); prayerName = Name(moment.Prayer.Key, moment.Prayer.Time);
            time = PrayerAlmanac.Since(now - moment.Prayer.Time, format);
        }
        else
        {
            template = p.Label("until"); prayerName = Name(moment.Prayer.Key, moment.Prayer.Time);
            time = format.Clock(moment.Prayer.Time, zone);
        }
        if (format.Separator != " · ") template = template.Replace(" · ", format.Separator);
        Style(_subline, p, 16, c.Soft);
        var subline = AlmanacFill(template, prayerName, time);
        if (_subline.Tag as string != subline)
        {
            _subline.Tag = subline;
            _subline.Inlines.Clear();
            foreach (var (text, prayer) in PrayerAlmanac.Fill(template, prayerName, time))
                _subline.Inlines.Add(prayer
                    ? new Run { Text = text, FontWeight = Microsoft.UI.Text.FontWeights.Bold, Foreground = Brush(c.Strong),
                        FontFamily = PresentationAssets.AlmanacFont(p, bold: true) }
                    : new Run { Text = text });
        }

        // The line for this moment of the day, with its reference.
        var lineKey = PrayerAlmanac.LineKey(schedule, now, zone, config.Preferences.IqamahMinutes);
        // An app from before the almanac sends no lines: the page goes without one.
        if (lineKey is not null && !(p.Strings.ContainsKey("line." + lineKey) && p.Strings.ContainsKey("source." + lineKey)))
            lineKey = null;
        Style(_line, p, p.Rtl ? 15.5 : 14.5, c.Ornament, line: p.Rtl ? 1.6 : 1.35, italic: true);
        Style(_source, p, p.Rtl ? 12 : 11, c.Soft, line: 1.5);
        _source.CharacterSpacing = p.Rtl ? 0 : 40;
        if (lineKey != _lineKey)
        {
            var swap = _lineKey is not null && lineKey is not null && Visible && !opening && Motion.Enabled;
            _lineKey = lineKey;
            void Apply()
            {
                _voice.Visibility = lineKey is null ? Visibility.Collapsed : Visibility.Visible;
                if (lineKey is null) return;
                Set(_line, format.Localize(p.Label("line." + lineKey)));
                Set(_source, format.Localize(p.Label("source." + lineKey)).Replace(" · ", format.Separator));
                Relayout();
            }
            if (!swap) Apply();
            else
            {
                Motion.Animate(_voice, "Opacity", 0, 0.3);
                var timer = _dispatcher.CreateTimer();
                timer.Interval = TimeSpan.FromMilliseconds(300); timer.IsRepeating = false;
                timer.Tick += (_, _) => { Apply(); Motion.Animate(_voice, "Opacity", 1, 0.35); };
                timer.Start();
            }
        }

        // The contents page.
        var progress = PrayerAlmanac.Progress(schedule, moment, now);
        var approaching = PrayerAlmanac.IsApproaching(moment, now);
        var periodFirst = p.Label("timeWithPeriod").IndexOf("{period}", StringComparison.Ordinal) <
            p.Label("timeWithPeriod").IndexOf("{time}", StringComparison.Ordinal);
        foreach (var row in _rows)
        {
            var instant = today.GetValueOrDefault(row.Key);
            // Tomorrow's Fajr must not make today's completed Fajr look upcoming.
            var isNext = instant is { } value && row.Key == moment.Prayer.Key && value == moment.Prayer.Time;
            var past = !isNext && instant is { } then && then <= now;
            var sunrise = row.Key == "sunrise";
            var hovered = _peek == row.Key;
            var tone = isNext || hovered ? c.Strong : sunrise || past ? c.Soft : c.OnSurface;
            var highlighted = isNext && c.HighContrast;
            if (highlighted) tone = c.HighlightText;
            Style(row.Name, p, sunrise ? 14 : 15.5, tone, line: 1.4, bold: isNext, italic: sunrise);
            Style(row.Time, p, sunrise ? 14 : 15.5, tone, line: 1.4, bold: isNext);
            Style(row.Period, p, 12, highlighted ? c.HighlightText : c.Soft, line: 1.4);
            row.Name.Opacity = row.Time.Opacity = row.Period.Opacity = past ? 0.55 : 1;
            Style(row.Mark, p, 9, highlighted ? c.HighlightText : c.Ornament, line: 1);
            row.Mark.FontFamily = new FontFamily("Segoe UI Symbol");
            row.Mark.Opacity = isNext ? 1 : 0;
            Set(row.Name, instant is { } on ? Name(row.Key, on) : p.Label(row.Key));
            var (clock, period) = instant is { } t ? format.ClockParts(t, zone) : ("—", null);
            Set(row.Time, clock); Set(row.Period, period ?? "");
            row.Period.Visibility = period is null ? Visibility.Collapsed : Visibility.Visible;
            Grid.SetColumn(row.Time, periodFirst ? 4 : 3); Grid.SetColumn(row.Period, periodFirst ? 3 : 4);
            row.Period.Margin = periodFirst ? new Thickness(0, 2, 4, 0) : new Thickness(4, 2, 0, 0);
            // On the grid: the host's template draws no background, and a clear
            // one is what lets the whole row, not just its words, take the pointer.
            row.Grid.Background = Brush(highlighted ? c.Highlight : Color.FromArgb(0, 0, 0, 0));
            row.Leader.Colors(Brush(hovered ? c.Strong : AlmanacColors.WithAlpha(c.Soft, c.HighContrast ? 1 : 0.45)),
                Brush(highlighted ? c.HighlightText : c.Ornament));
            if (!opening) row.Leader.Set(isNext ? progress : -1, true, isNext && approaching, Visible);
            else if (!isNext) row.Leader.Set(-1, true, false, false);
            AutomationProperties.SetName(row.Host, row.Name.Text + " " + (instant is { } a2 ? format.Clock(a2, zone) : "—"));
        }

        // The place; the method is left out (it often names the same country).
        var place = config.Location is { } location
            ? string.Join(p.Rtl ? "، " : ", ", new[] { location.Locality, location.CountryName }.Where(v => !string.IsNullOrEmpty(v)))
            : "";
        Style(_place, p, 12.5, c.Soft, line: 1.4);
        Set(_place, string.IsNullOrEmpty(place) ? zone : place);
        UpdateFooter(p, c);
        Engrave(p, c, now, zone);
        Relayout();
    }

    private static string AlmanacFill(string template, string prayer, string time) => template + "|" + prayer + "|" + time;

    private static string Eyebrow(Presentation p, string text) => p.Rtl ? text
        : text.ToUpper(new PrayerFormat(p).Culture);

    private void UpdateStatus(TaskbarConfiguration config, PrayerFormat format, PrayerMoment? moment, AlmanacColors c)
    {
        var p = config.Presentation;
        var lines = new List<(string Text, bool Pulse, bool Error, (string Label, Action Act)[] Links)>();
        var name = moment is { } m && config.Location is { } location
            ? format.PrayerName(m.Prayer, location.TimeZoneId) : "";
        if (_audio || _focus)
            lines.Add((_audio ? p.Label("adhanPlaying").Replace("{prayer}", name) : p.Label("now") + format.Separator + name,
                _audio, false, [.. _audio ? new[] { (p.Label("stop"), (Action)(() => StopAdhan?.Invoke())) } : [],
                    .. _focus ? new[] { (p.Label("prayerDismissFocus"), (Action)(() => DismissFocus?.Invoke())) } : []]));
        if (_schedule?.Error is { } error && config.Location is not null)
            lines.Add((p.Label(error), false, true, [(p.Label("openSettings"), () => { Hide(); HudaActivation.Open(true); })]));
        else if (config.Location is { Verified: false })
            lines.Add((p.Label("verifyLocation"), false, false, [(p.Label("openSettings"), () => { Hide(); HudaActivation.Open(true); })]));
        var key = string.Join("|", lines.Select(line => line.Text + line.Pulse + line.Error + string.Join(",", line.Links.Select(l => l.Label)))) +
            c.Strong + c.Dark + c.HighContrast + p.FontFamily;
        _status.Visibility = lines.Count == 0 ? Visibility.Collapsed : Visibility.Visible;
        _status.BorderBrush = Brush(c.Rule);
        if (_status.Tag as string == key) return;
        _status.Tag = key;
        _statusLines.Children.Clear();
        foreach (var line in lines)
        {
            var grid = new Grid { ColumnSpacing = 8 };
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(13) });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            var tone = line.Error ? c.Error : c.Ornament;
            var dot = new Grid { Width = 13, Height = 13, VerticalAlignment = VerticalAlignment.Center };
            var ring = new Ellipse { Width = 13, Height = 13, Fill = Brush(AlmanacColors.WithAlpha(tone, 0.22)),
                RenderTransformOrigin = new Windows.Foundation.Point(0.5, 0.5), RenderTransform = new ScaleTransform() };
            dot.Children.Add(ring);
            dot.Children.Add(new Ellipse { Width = 7, Height = 7, Fill = Brush(tone) });
            AutomationProperties.SetAccessibilityView(dot, AccessibilityView.Raw);
            if (line.Pulse && Motion.Enabled)
            {
                // The adhan is playing: the lamp breathes.
                var board = new Microsoft.UI.Xaml.Media.Animation.Storyboard
                    { RepeatBehavior = Microsoft.UI.Xaml.Media.Animation.RepeatBehavior.Forever, AutoReverse = true };
                foreach (var axis in new[] { "ScaleX", "ScaleY" })
                {
                    var grow = new Microsoft.UI.Xaml.Media.Animation.DoubleAnimation { From = 0.6, To = 1.2,
                        Duration = TimeSpan.FromSeconds(0.8), EasingFunction = new Microsoft.UI.Xaml.Media.Animation.SineEase() };
                    Microsoft.UI.Xaml.Media.Animation.Storyboard.SetTarget(grow, ring.RenderTransform);
                    Microsoft.UI.Xaml.Media.Animation.Storyboard.SetTargetProperty(grow, axis);
                    board.Children.Add(grow);
                }
                ring.Loaded += (_, _) => board.Begin();
            }
            var text = new TextBlock { Text = line.Text, TextWrapping = TextWrapping.Wrap, MaxLines = 2, VerticalAlignment = VerticalAlignment.Center };
            Style(text, p, 14, c.OnSurface);
            var links = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 10, VerticalAlignment = VerticalAlignment.Center };
            foreach (var (label, act) in line.Links)
            {
                var link = Link();
                LinkText(link, label, p, c, 14);
                link.Click += (_, _) => act();
                links.Children.Add(link);
            }
            Grid.SetColumn(text, 1); Grid.SetColumn(links, 2);
            grid.Children.Add(dot); grid.Children.Add(text); grid.Children.Add(links);
            _statusLines.Children.Add(grid);
        }
    }

    private void UpdateFooter(Presentation p, AlmanacColors c)
    {
        _footer.BorderBrush = Brush(c.Rule);
        _footer.Background = Brush(c.Footer);
        Style(_settingsLabel, p, 13.5, c.Soft, line: 1.3);
        Style(_openLabel, p, 13.5, c.Soft, line: 1.3);
        Set(_settingsLabel, p.Label("prayerSettings"));
        Set(_openLabel, p.Label("openHuda"));
        // Key hints are Windows' own type, whatever the app font.
        _settingsKey.FontFamily = new FontFamily("Segoe UI Variable Small, Segoe UI");
        _settingsKey.FontSize = 10;
        _settingsKey.Foreground = Brush(c.Soft);
        _settingsKeyFrame.BorderBrush = Brush(AlmanacColors.WithAlpha(c.Soft, 0.4));
        foreach (var button in new[] { _settings, _open }) Tone(button, c);
        AutomationProperties.SetName(_settings, p.Label("prayerSettings"));
        AutomationProperties.SetAcceleratorKey(_settings, "Control+Comma");
        AutomationProperties.SetName(_open, p.Label("openHuda"));
    }

    private void ApplySurface(AlmanacColors c, bool rtl, bool acrylic)
    {
        _tint.Background = Brush(c.Surface);
        _glow.Background = c.HighContrast ? null : new RadialGradientBrush
        {
            Center = new Windows.Foundation.Point(rtl ? 0.12 : 0.88, -0.06),
            GradientOrigin = new Windows.Foundation.Point(rtl ? 0.12 : 0.88, -0.06),
            RadiusX = 1.2, RadiusY = 0.55,
            GradientStops = { new GradientStop { Color = c.Glow, Offset = 0 },
                new GradientStop { Color = AlmanacColors.WithAlpha(c.Glow, 0), Offset = 0.72 } },
        };
        var backdrop = acrylic ? "acrylic" : "solid";
        if (_backdrop == backdrop) return;
        _backdrop = backdrop;
        Window.SystemBackdrop = acrylic && DesktopAcrylicController.IsSupported() ? new DesktopAcrylicBackdrop() : null;
    }

    private void Engrave(Presentation p, AlmanacColors c, Instant now, string? zone)
    {
        if (c.HighContrast) { _engraving.Source = null; return; }
        var day = zone is null ? IsoDayOfWeek.Friday : now.InZone(DateTimeZoneProviders.Tzdb[zone]).DayOfWeek;
        _engraving.Source = Engraving.Image(PrayerAlmanac.Pattern(day), 58,
            AlmanacColors.WithAlpha(c.Ornament, c.Dark ? 0.24 : 0.2));
        _engraving.HorizontalAlignment = HorizontalAlignment.Right;
    }

    public void Show(NativeMethods.Rect? anchor)
    {
        _anchor = anchor;
        _peek = null;
        _openedAt = DateTime.UtcNow;
        if (_config is not null) Update(_config, _schedule, _now);
        var (destination, edge, scale) = Place(anchor, false);
        if (!Motion.Enabled)
        {
            Motion.Stop(_host, "Opacity");
            _host.Opacity = 1;
            Window.AppWindow.Show(); Window.Activate();
            _host.Focus(FocusState.Programmatic);
            return;
        }
        var (dx, dy) = FlyoutPlacement.Entrance(edge, (int)Math.Round(16 * scale));
        // Windows keeps a hidden window's last picture and shows it again on
        // the next open. Open cloaked with the page blank, let it draw, then
        // uncloak, so nothing appears before the entrance starts.
        var handle = WinRT.Interop.WindowNative.GetWindowHandle(Window);
        Motion.Stop(_host, "Opacity");
        _host.Opacity = 0;
        Cloak(handle, true);
        Window.AppWindow.Move(new PointInt32(destination.X + dx, destination.Y + dy));
        Window.AppWindow.Show(); Window.Activate();
        _host.Focus(FocusState.Programmatic);
        var wait = _dispatcher.CreateTimer();
        wait.Interval = TimeSpan.FromMilliseconds(50); wait.IsRepeating = false;
        wait.Tick += (_, _) =>
        {
            Cloak(handle, false);
            if (!Visible) return;
            _openedAt = DateTime.UtcNow;
            if (_config is not null) Update(_config, _schedule, _now);
            Enter(destination, dx, dy);
        };
        wait.Start();
    }

    private static void Cloak(nint handle, bool on)
    {
        var value = on ? 1 : 0;
        NativeMethods.DwmSetWindowAttribute(handle, 13, ref value, sizeof(int)); // DWMWA_CLOAK
    }

    /// Windows' flyout entrance: in from the taskbar's edge, decelerating, as the page is set.
    private void Enter(RectInt32 destination, int dx, int dy)
    {
        var started = DateTime.UtcNow;
        var timer = _dispatcher.CreateTimer();
        timer.Interval = TimeSpan.FromMilliseconds(8);
        timer.Tick += (_, _) =>
        {
            var t = Math.Min(1, (DateTime.UtcNow - started).TotalSeconds / 0.26);
            var eased = 1 - Math.Pow(1 - t, 5);
            Window.AppWindow.Move(new PointInt32(destination.X + (int)Math.Round(dx * (1 - eased)),
                destination.Y + (int)Math.Round(dy * (1 - eased))));
            if (t >= 1) timer.Stop();
        };
        timer.Start();
        Motion.Animate(_host, "Opacity", 1, 0.18, null, 0, 0);
        Open();
    }

    /// The page is set as it opens: the lines rise in turn, the leaders are
    /// laid, the headline rolls up from zero and the engraving appears.
    private void Open()
    {
        Motion.Rise(_eyebrow, 0.1); Motion.Rise(_subline, 0.3); Motion.Rise(_voice, 0.46);
        Motion.Rise(_place, 0.86); Motion.Rise(_footer, 0.9); Motion.Rise(_setup, 0.1);
        for (var i = 0; i < _rows.Count; i++)
        {
            Motion.Rise(_rows[i].Grid, 0.36 + i * 0.065, 0.4);
            _rows[i].Leader.Reset();
            _rows[i].Leader.Lay(0.4 + i * 0.065);
        }
        Motion.Stop(_engraving, "Opacity");
        _engraving.Opacity = 0;
        Motion.Animate(_engraving, "Opacity", 1, 1.6, new Microsoft.UI.Xaml.Media.Animation.CubicEase(), 0.45, 0);
        foreach (var delay in new[] { 150, 640 })
        {
            var timer = _dispatcher.CreateTimer();
            timer.Interval = TimeSpan.FromMilliseconds(delay); timer.IsRepeating = false;
            timer.Tick += (_, _) => { if (_config is not null && Visible) Update(_config, _schedule, _now); };
            timer.Start();
        }
    }

    public void UpdatePlayback(TaskbarConfiguration config, bool audioPlaying, bool focusActive)
    {
        _audio = audioPlaying; _focus = focusActive;
        if (_config is not null) Update(config, _schedule, _now);
    }

    private void Relayout() { if (Visible && (DateTime.UtcNow - _openedAt).TotalSeconds > 0.3) Place(_anchor, true); }

    /// Beside the anchor on the taskbar's edge, inside the work area of its display.
    private (RectInt32 Bounds, TaskbarEdge Edge, double Scale) Place(NativeMethods.Rect? anchor, bool move)
    {
        NativeMethods.GetCursorPos(out var cursor);
        var point = anchor is { } bounds
            ? new NativeMethods.Point { X = bounds.Left + bounds.Width / 2, Y = bounds.Top + bounds.Height / 2 }
            : cursor;
        var monitor = NativeMethods.MonitorFromPoint(point, 2);
        var info = new NativeMethods.MonitorInfo { Size = Marshal.SizeOf<NativeMethods.MonitorInfo>() };
        NativeMethods.GetMonitorInfo(monitor, ref info);
        // A hidden popup can retain the DPI of the monitor where it last
        // opened. Measure against its destination before moving it there.
        var dpi = NativeMethods.GetDpiForMonitor(monitor, 0, out var monitorDpi, out _) == 0
            ? monitorDpi : NativeMethods.GetDpiForWindow(WinRT.Interop.WindowNative.GetWindowHandle(Window));
        if (dpi == 0) dpi = 96;
        var handle = WinRT.Interop.WindowNative.GetWindowHandle(Window);
        NativeMethods.GetWindowRect(handle, out var outer);
        NativeMethods.GetClientRect(handle, out var client);
        var windowDpi = NativeMethods.GetDpiForWindow(handle);
        if (windowDpi == 0) windowDpi = 96;
        var frameWidth = Math.Max(0, outer.Width - client.Width) * (double)dpi / windowDpi;
        var frameHeight = Math.Max(0, outer.Height - client.Height) * (double)dpi / windowDpi;
        var width = (int)Math.Ceiling(PopupWidth * dpi / 96 + frameWidth);
        _root.Measure(new Windows.Foundation.Size(PopupWidth, double.PositiveInfinity));
        var height = (int)Math.Ceiling(_root.DesiredSize.Height * dpi / 96 + frameHeight);
        var work = new PixelRect(info.Work.Left, info.Work.Top, info.Work.Right, info.Work.Bottom);
        var screen = new PixelRect(info.Monitor.Left, info.Monitor.Top, info.Monitor.Right, info.Monitor.Bottom);
        // The taskbar's edge decides the side; without one, the work area's.
        var edge = TaskbarEdgeOn(screen) ?? (work.Top > screen.Top ? TaskbarEdge.Top : work.Left > screen.Left
            ? TaskbarEdge.Left : work.Right < screen.Right ? TaskbarEdge.Right : TaskbarEdge.Bottom);
        var target = anchor is { } a ? new PixelRect(a.Left, a.Top, a.Right, a.Bottom)
            : new PixelRect(cursor.X, cursor.Y, cursor.X + 1, cursor.Y + 1);
        var placed = FlyoutPlacement.Place(target, work, edge, width, height, (int)Math.Round(12 * dpi / 96.0));
        var destination = new RectInt32(placed.Left, placed.Top, placed.Width, placed.Height);
        if (move || outer.Width != destination.Width || outer.Height != destination.Height)
        {
            if (outer.Left != destination.X || outer.Top != destination.Y ||
                outer.Width != destination.Width || outer.Height != destination.Height)
                Window.AppWindow.MoveAndResize(destination);
        }
        return (destination, edge, dpi / 96.0);
    }

    private static TaskbarEdge? TaskbarEdgeOn(PixelRect monitor)
    {
        var taskbar = NativeMethods.FindWindow("Shell_TrayWnd", null);
        if (taskbar == 0 || !NativeMethods.GetWindowRect(taskbar, out var rect)) return null;
        var bounds = new PixelRect(rect.Left, rect.Top, rect.Right, rect.Bottom);
        if (bounds.Right <= monitor.Left || bounds.Left >= monitor.Right ||
            bounds.Bottom <= monitor.Top || bounds.Top >= monitor.Bottom) return null;
        return FlyoutPlacement.Edge(bounds, monitor);
    }

    public void Hide() { if (Visible) { _peek = null; Window.AppWindow.Hide(); } }
    public void Close() { _closing = true; Window.Close(); }
    public Task Export(string path) => ExportElement(_root, path);
    internal static async Task ExportElement(FrameworkElement element, string path)
    {
        var renderer = new RenderTargetBitmap();
        await renderer.RenderAsync(element);
        var buffer = await renderer.GetPixelsAsync();
        var bytes = new byte[buffer.Length];
        using (var reader = DataReader.FromBuffer(buffer)) reader.ReadBytes(bytes);
        using var bitmap = new System.Drawing.Bitmap(renderer.PixelWidth, renderer.PixelHeight,
            System.Drawing.Imaging.PixelFormat.Format32bppArgb);
        var data = bitmap.LockBits(new System.Drawing.Rectangle(0, 0, bitmap.Width, bitmap.Height),
            System.Drawing.Imaging.ImageLockMode.WriteOnly, bitmap.PixelFormat);
        try { Marshal.Copy(bytes, 0, data.Scan0, bytes.Length); }
        finally { bitmap.UnlockBits(data); }
        bitmap.Save(path, System.Drawing.Imaging.ImageFormat.Png);
    }

    private static void Set(TextBlock block, string text) { if (block.Text != text) block.Text = text; }

    private SolidColorBrush Brush(Color color)
    {
        if (!_brushes.TryGetValue(color, out var brush)) _brushes[color] = brush = new SolidColorBrush(color);
        return brush;
    }

    private void Style(TextBlock block, Presentation p, double size, Color color, double line = 1.3,
        bool bold = false, bool italic = false, bool eyebrow = false)
    {
        PresentationAssets.Almanac(block, p, size, line, bold, italic);
        block.Foreground = Brush(color);
        // The Latin eyebrow is set in tracked capitals; Arabic never is.
        block.CharacterSpacing = eyebrow && !p.Rtl ? 180 : 0;
    }

    private static Button Quiet() => new()
    {
        Background = new SolidColorBrush(Microsoft.UI.Colors.Transparent), BorderThickness = new Thickness(0),
        Padding = new Thickness(8, 4, 8, 4), CornerRadius = new CornerRadius(4), VerticalAlignment = VerticalAlignment.Center,
    };

    private static Button Link()
    {
        var button = Quiet();
        button.Padding = new Thickness(2, 0, 2, 0);
        button.Content = new TextBlock { TextDecorations = Windows.UI.Text.TextDecorations.Underline };
        return button;
    }

    private void LinkText(Button button, string text, Presentation p, AlmanacColors c, double size)
    {
        var block = (TextBlock)button.Content;
        Style(block, p, size, c.Link, bold: true);
        Set(block, text);
        Tone(button, c);
        AutomationProperties.SetName(button, text);
    }

    /// Quiet text buttons: no fill until hovered, as Windows' own footers.
    private void Tone(Button button, AlmanacColors c)
    {
        var hover = c.HighContrast ? c.Highlight : AlmanacColors.WithAlpha(c.OnSurface, 0.06);
        var press = c.HighContrast ? c.Highlight : AlmanacColors.WithAlpha(c.OnSurface, 0.1);
        button.Resources["ButtonBackground"] = Brush(Color.FromArgb(0, 0, 0, 0));
        button.Resources["ButtonBackgroundPointerOver"] = Brush(hover);
        button.Resources["ButtonBackgroundPressed"] = Brush(press);
        button.Resources["ButtonBorderBrushPointerOver"] = Brush(Color.FromArgb(0, 0, 0, 0));
        button.Resources["ButtonBorderBrushPressed"] = Brush(Color.FromArgb(0, 0, 0, 0));
        button.Resources["ButtonForegroundPointerOver"] = Brush(c.HighContrast ? c.HighlightText : c.OnSurface);
    }
}
