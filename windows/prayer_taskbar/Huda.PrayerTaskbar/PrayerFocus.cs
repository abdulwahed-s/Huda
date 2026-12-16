using System.Diagnostics;
using System.Numerics;
using System.Runtime.InteropServices;
using Huda.PrayerTaskbar.Core;
using Microsoft.UI.Dispatching;
using Microsoft.UI.Composition;
using Microsoft.UI.Windowing;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Automation.Peers;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Hosting;
using Microsoft.UI.Xaml.Media;
using Microsoft.UI.Xaml.Shapes;
using Windows.Foundation;
using Windows.UI.ViewManagement;
using NodaTime;

namespace Huda.PrayerTaskbar;

internal sealed class PrayerFocus : IDisposable
{
    private readonly List<FocusWindow> _windows = [];
    private readonly Stopwatch _elapsed = new();
    private int _duration;
    private PrayerFocusPolicy _policy;
    public bool CanDismiss => !Visible || _policy.CanDismiss;
    private TaskbarConfiguration? _config;
    private string _prayer = "prayerTimes";
    private Instant _time;
    private nint _exitWindow;
    public bool EscapeRegistered { get; private set; }
    private PrayerCloseShortcut? _closeShortcut;
    public bool CloseShortcutRegistered => _closeShortcut?.Installed == true;
    public void UseExitWindow(nint window) => _exitWindow = window;
    public string? SessionId { get; private set; }
    public bool Visible => SessionId is not null;
    public int WindowCount => _windows.Count;
    public IReadOnlyList<long> Handles => _windows.Select(window => window.Handle.ToInt64()).ToArray();
    public int RemainingSeconds => Math.Max(0, _duration - (int)_elapsed.Elapsed.TotalSeconds);
    /// Focus takes the keyboard at prayer time, possibly mid-typing: Return
    /// and Escape meant for the user's own app are ignored for 1.5 s.
    public bool KeysReady => _elapsed.Elapsed.TotalSeconds >= 1.5;
    public event Action<string>? Ended;
    public event Action<string>? StopAudio;

    public bool Start(TaskbarConfiguration config, string prayer, Instant time, string sessionId, bool preview = false)
    {
        End();
        if (!InteractiveDesktop()) return false;
        _config = config; _prayer = prayer; _time = time; SessionId = sessionId;
        _policy = new PrayerFocusPolicy(config.PrayerExperience!.FocusPreventEarlyExit, preview);
        _duration = preview ? Math.Min(15, config.PrayerExperience!.FocusDurationSeconds)
            : config.PrayerExperience!.FocusDurationSeconds;
        // Windows can deny foreground activation for a background reminder.
        // Register Escape only while Focus is visible so exit remains immediate.
        EscapeRegistered = _exitWindow != 0 && NativeMethods.RegisterHotKey(_exitWindow, 0x4855, 0x4000, 0x1B);
        var dispatcher = DispatcherQueue.GetForCurrentThread();
        _closeShortcut = new PrayerCloseShortcut(() => !CanDismiss ||
            dispatcher.TryEnqueue(() => TryDismiss(sessionId)));
        _elapsed.Restart(); RebuildDisplays(); Update(config, false); return true;
    }

    public void Update(TaskbarConfiguration config, bool audioPlaying)
    {
        if (!Visible) return;
        if (!InteractiveDesktop() || RemainingSeconds == 0) { End(); return; }
        _config = config;
        foreach (var window in _windows) window.Update(config, _prayer, _time, RemainingSeconds, audioPlaying, CanDismiss);
    }

    public void RebuildDisplays()
    {
        if (!Visible || _config is null) return;
        var bounds = new List<NativeMethods.Rect>();
        NativeMethods.MonitorEnumeration callback = (nint monitor, nint dc, ref NativeMethods.Rect rect, nint data) => {
            bounds.Add(rect); return true;
        };
        NativeMethods.EnumDisplayMonitors(0, 0, callback, 0);
        if (bounds.Count == _windows.Count && bounds.Select((rect, i) => Same(rect, _windows[i].Bounds)).All(equal => equal)) return;
        foreach (var window in _windows) window.Close();
        _windows.Clear();
        var sessionId = SessionId!;
        foreach (var rect in bounds) {
            var window = new FocusWindow(rect, () => TryDismiss(sessionId), () => EmergencyExit(sessionId),
                () => StopAudio?.Invoke(sessionId), () => KeysReady, _elapsed, _duration);
            _windows.Add(window);
            window.Update(_config, _prayer, _time, RemainingSeconds, false, CanDismiss);
            window.Show();
        }
        if (_windows.Count == 0) End(sessionId);
    }
    private static bool Same(NativeMethods.Rect a, NativeMethods.Rect b) =>
        a.Left == b.Left && a.Top == b.Top && a.Right == b.Right && a.Bottom == b.Bottom;

    public bool TryDismiss(string? sessionId = null)
    {
        if (!CanDismiss || (sessionId is not null && sessionId != SessionId)) return false;
        End(sessionId); return true;
    }

    /// Escape: always a way out, even when Focus can't be dismissed early (as on the Mac).
    public bool EmergencyExit(string? sessionId = null)
    {
        if (!Visible || !KeysReady || (sessionId is not null && sessionId != SessionId)) return false;
        End(sessionId); return true;
    }

    public void End(string? sessionId = null)
    {
        if (sessionId is not null && sessionId != SessionId) return;
        var ended = SessionId; SessionId = null; _elapsed.Stop();
        if (EscapeRegistered) NativeMethods.UnregisterHotKey(_exitWindow, 0x4855);
        _closeShortcut?.Dispose(); _closeShortcut = null;
        EscapeRegistered = false;
        foreach (var window in _windows) window.Close();
        _windows.Clear();
        if (ended is not null) Ended?.Invoke(ended);
    }
    public static bool InteractiveDesktop() => DesktopName().Equals("Default", StringComparison.OrdinalIgnoreCase);
    internal static string DesktopName()
    {
        // Query the input desktop's name without requesting object access.
        var desktop = NativeMethods.OpenInputDesktop(0, false, 0);
        if (desktop == 0) return "unavailable:" + Marshal.GetLastWin32Error();
        try {
            var name = new System.Text.StringBuilder(128);
            return NativeMethods.GetUserObjectInformation(desktop, 2, name, 256, out _)
                ? name.ToString() : "unavailable:" + Marshal.GetLastWin32Error();
        } finally { NativeMethods.CloseDesktop(desktop); }
    }
    public Task Export(string path, int displayIndex = 0) => displayIndex >= 0 && displayIndex < _windows.Count
        ? _windows[displayIndex].Export(path) : Task.CompletedTask;
    public void Dispose() => End();
}

/// Focus, Deep (owner 2026-12-09): the almanac grown to the whole screen,
/// in the palette's chrome with gilt. "Now · date", the prayer's name as the
/// headline, An-Nisa 4:103, and the time left as a contents-page leader whose
/// diamond travels toward a rolling timer (beating while Focus is committed).
/// Engravings sit at two corners and the lantern glow breathes slowly.
internal sealed class FocusWindow
{
    // The closing passage of An-Nisa 4:103, from Huda's bundled Quran text (older apps send none).
    private const string PrayerVerse = "﴿ إِنَّ ٱلصَّلَوٰةَ كَانَتۡ عَلَى ٱلۡمُؤۡمِنِينَ كِتَٰبٗا مَّوۡقُوتٗا ﴾";
    private readonly Window _window = new();
    private readonly Grid _root = new();
    private readonly Border _glow = new() { IsHitTestVisible = false }, _breath = new() { IsHitTestVisible = false };
    private readonly Image _cornerStart = Corner(), _cornerEnd = Corner();
    private readonly StackPanel _column = new() { HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center };
    private readonly TextBlock _eyebrow = new() { TextTrimming = TextTrimming.CharacterEllipsis, MaxLines = 1 };
    private readonly Grid _nameRow = new() { Margin = new Thickness(0, 4, 0, 0) };
    private readonly TextBlock _name = new() { MaxLines = 1, TextTrimming = TextTrimming.CharacterEllipsis };
    private readonly TextBlock _clock = new() { VerticalAlignment = VerticalAlignment.Bottom };
    private readonly TextBlock _message = new() { TextWrapping = TextWrapping.Wrap };
    private readonly Border _verseBlock = new() { BorderThickness = new Thickness(0, 1, 0, 0), FlowDirection = FlowDirection.RightToLeft };
    private readonly TextBlock _verse = new() { TextWrapping = TextWrapping.Wrap, TextAlignment = TextAlignment.Start, Language = "ar" };
    private readonly TextBlock _reference = new() { HorizontalAlignment = HorizontalAlignment.Left };
    private readonly Grid _timer = new() { ColumnSpacing = 12 };
    private readonly TextBlock _remainingLabel = new() { VerticalAlignment = VerticalAlignment.Bottom };
    private readonly Leader _leader = new();
    private readonly Odometer _counter = new();
    private readonly StackPanel _status = new() { Orientation = Orientation.Horizontal, Spacing = 9, HorizontalAlignment = HorizontalAlignment.Center };
    private readonly Ellipse _lamp = new() { Width = 9, Height = 9, VerticalAlignment = VerticalAlignment.Center };
    private readonly TextBlock _statusText = new() { VerticalAlignment = VerticalAlignment.Center, TextWrapping = TextWrapping.Wrap };
    private readonly Button _stop = Quiet();
    private readonly StackPanel _actions = new() { Orientation = Orientation.Horizontal, Spacing = 40, HorizontalAlignment = HorizontalAlignment.Center };
    private readonly Button _dismiss = Quiet(), _exit = Quiet();
    private readonly TextBlock _dismissLabel = new() { TextDecorations = Windows.UI.Text.TextDecorations.Underline }, _exitLabel = new();
    private readonly Border _dismissKey = Key("⏎"), _exitKey = Key("esc");
    private readonly Func<bool> _keysReady;
    private readonly Stopwatch _sessionElapsed;
    private readonly int _sessionDuration;
    private readonly AccessibilitySettings _accessibility = new();
    private readonly Dictionary<Windows.UI.Color, SolidColorBrush> _brushes = [];
    private Microsoft.UI.Xaml.Media.Animation.Storyboard? _breathing, _pulse;
    private bool _closing, _shone, _compact, _narrow;
    private Size _size;
    public NativeMethods.Rect Bounds { get; }
    public nint Handle => WinRT.Interop.WindowNative.GetWindowHandle(_window);

    public FocusWindow(NativeMethods.Rect bounds, Action dismiss, Action exit, Action stop, Func<bool> keysReady,
        Stopwatch sessionElapsed, int sessionDuration)
    {
        Bounds = bounds;
        _keysReady = keysReady;
        _sessionElapsed = sessionElapsed; _sessionDuration = sessionDuration;
        _root.Children.Add(_glow); _root.Children.Add(_breath);
        _root.Children.Add(_cornerStart); _root.Children.Add(_cornerEnd);
        _cornerStart.HorizontalAlignment = HorizontalAlignment.Left; _cornerStart.VerticalAlignment = VerticalAlignment.Top;
        _cornerEnd.HorizontalAlignment = HorizontalAlignment.Right; _cornerEnd.VerticalAlignment = VerticalAlignment.Bottom;

        _nameRow.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        _nameRow.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        _nameRow.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        _nameRow.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        _nameRow.Children.Add(_name); _nameRow.Children.Add(_clock);
        _clock.FlowDirection = FlowDirection.LeftToRight;
        var verse = new StackPanel();
        verse.Children.Add(_verse); verse.Children.Add(_reference);
        _verseBlock.Child = verse;
        _timer.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        _timer.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        _timer.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        _leader.Root.VerticalAlignment = VerticalAlignment.Bottom;
        _counter.Panel.FlowDirection = FlowDirection.LeftToRight; // a clock reads mm:ss in every language
        _counter.Panel.VerticalAlignment = VerticalAlignment.Bottom;
        Grid.SetColumn(_leader.Root, 1); Grid.SetColumn(_counter.Panel, 2);
        _timer.Children.Add(_remainingLabel); _timer.Children.Add(_leader.Root); _timer.Children.Add(_counter.Panel);
        AutomationProperties.SetLiveSetting(_counter.Panel, AutomationLiveSetting.Off);
        _status.Children.Add(_lamp); _status.Children.Add(_statusText); _status.Children.Add(_stop);
        _stop.Content = new TextBlock { TextDecorations = Windows.UI.Text.TextDecorations.Underline };
        AutomationProperties.SetAccessibilityView(_lamp, AccessibilityView.Raw);
        var dismissContent = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 8 };
        dismissContent.Children.Add(_dismissLabel); dismissContent.Children.Add(_dismissKey);
        _dismiss.Content = dismissContent;
        var exitContent = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 6 };
        exitContent.Children.Add(_exitLabel); exitContent.Children.Add(_exitKey);
        _exit.Content = exitContent;
        _actions.Children.Add(_dismiss); _actions.Children.Add(_exit);
        foreach (var child in new UIElement[] { _eyebrow, _nameRow, _message, _verseBlock, _timer, _status, _actions })
            _column.Children.Add(child);
        _root.Children.Add(_column);
        _root.SizeChanged += (_, args) =>
        {
            // Keep the engravings inside the display (and the exported picture).
            _root.Clip = new RectangleGeometry { Rect = new Windows.Foundation.Rect(0, 0, args.NewSize.Width, args.NewSize.Height) };
            _size = args.NewSize;
            Layout();
        };

        _window.Content = _root; _window.Title = "Huda";
        _window.AppWindow.IsShownInSwitchers = false;
        _dismiss.Click += (_, _) => dismiss(); _exit.Click += (_, _) => exit(); _stop.Click += (_, _) => stop();
        _root.KeyDown += (_, args) =>
        {
            if (args.Key is not (Windows.System.VirtualKey.Enter or Windows.System.VirtualKey.Escape)) return;
            args.Handled = true;
            if (!_keysReady()) return;
            if (args.Key == Windows.System.VirtualKey.Escape) exit();
            else dismiss(); // refused while Focus is committed
        };
        _window.AppWindow.Closing += (_, args) => { if (!_closing) { args.Cancel = true; dismiss(); } };
    }

    public void Show()
    {
        var handle = WinRT.Interop.WindowNative.GetWindowHandle(_window);
        _window.AppWindow.MoveAndResize(new Windows.Graphics.RectInt32(Bounds.Left, Bounds.Top, Bounds.Width, Bounds.Height));
        // Full screen on the display it was moved to: edge to edge, no frame
        // (a borderless overlapped window still keeps a thin sizing edge).
        _window.AppWindow.SetPresenter(AppWindowPresenterKind.FullScreen);
        // Set before the first frame, so nothing shows ahead of its entrance.
        Open();
        _window.AppWindow.Show();
        NativeMethods.SetWindowPos(handle, -1, Bounds.Left, Bounds.Top, Bounds.Width, Bounds.Height, NativeMethods.SWP_SHOWWINDOW);
        _window.Activate();
        TakeKeyboard(handle);
        _root.Focus(FocusState.Programmatic);
        (_dismiss.Visibility == Visibility.Visible ? _dismiss : _exit).Focus(FocusState.Programmatic);
    }

    /// The moment is set as it opens: the lines rise in turn, the engravings
    /// appear and the glow begins to breathe.
    private void Open()
    {
        var delays = new[] { 0.1, 0.25, 0.25, 0.55, 0.8, 1.05, 1.3 };
        for (var i = 0; i < _column.Children.Count; i++) Motion.Rise(_column.Children[i], delays[i], 0.6);
        foreach (var corner in new[] { _cornerStart, _cornerEnd })
        {
            Motion.Stop(corner, "Opacity");
            if (!Motion.Enabled) { corner.Opacity = 1; continue; }
            corner.Opacity = 0;
            Motion.Animate(corner, "Opacity", 1, 2, new Microsoft.UI.Xaml.Media.Animation.CubicEase(), 0.5, 0);
        }
        _leader.Reset();
        if (!Motion.Enabled || _breathing is not null) return;
        _breathing = new Microsoft.UI.Xaml.Media.Animation.Storyboard
            { RepeatBehavior = Microsoft.UI.Xaml.Media.Animation.RepeatBehavior.Forever, AutoReverse = true };
        var breathe = new Microsoft.UI.Xaml.Media.Animation.DoubleAnimation { From = 0.35, To = 1, Duration = TimeSpan.FromSeconds(6),
            EasingFunction = new Microsoft.UI.Xaml.Media.Animation.SineEase { EasingMode = Microsoft.UI.Xaml.Media.Animation.EasingMode.EaseInOut } };
        Microsoft.UI.Xaml.Media.Animation.Storyboard.SetTarget(breathe, _breath);
        Microsoft.UI.Xaml.Media.Animation.Storyboard.SetTargetProperty(breathe, "Opacity");
        _breathing.Children.Add(breathe);
        _breathing.Begin();
    }

    public void Update(TaskbarConfiguration config, string prayer, Instant time, int remaining, bool audioPlaying, bool canDismiss)
    {
        var p = config.Presentation;
        var format = new PrayerFormat(p);
        var zone = config.Location?.TimeZoneId;
        var dark = TaskbarSurface.Theme(p.ThemeMode) == ElementTheme.Dark;
        var tokens = (dark ? p.Palette?.Dark : p.Palette?.Light) ?? (dark ? PaletteTokens.FallbackDark : PaletteTokens.FallbackLight);
        var highContrast = _accessibility.HighContrast;
        var system = new UISettings();
        // Deep: the chrome field with gilt, whatever the theme; a contrast theme's own colours otherwise.
        var text = highContrast ? system.UIElementColor(UIElementType.WindowText) : AlmanacColors.Argb(tokens.OnChrome);
        var soft = highContrast ? text : AlmanacColors.WithAlpha(text, 0.68);
        var gilt = highContrast ? system.UIElementColor(UIElementType.Highlight) : AlmanacColors.Argb(tokens.Gilt);
        var link = highContrast ? system.UIElementColor(UIElementType.Hotlight) : text;
        _root.RequestedTheme = dark ? ElementTheme.Dark : ElementTheme.Light;
        _root.FlowDirection = p.Rtl ? FlowDirection.RightToLeft : FlowDirection.LeftToRight;
        if (highContrast)
        {
            _root.Background = Brush(system.UIElementColor(UIElementType.Window));
            _glow.Background = _breath.Background = null;
            _cornerStart.Source = _cornerEnd.Source = null;
        }
        else
        {
            _root.Background = new LinearGradientBrush
            {
                StartPoint = new Windows.Foundation.Point(0.41, 0), EndPoint = new Windows.Foundation.Point(0.59, 1),
                GradientStops = { new GradientStop { Color = AlmanacColors.Argb(tokens.ChromeEnd), Offset = 0 },
                    new GradientStop { Color = AlmanacColors.Argb(tokens.Chrome), Offset = 0.75 } },
            };
            _glow.Background = Radial(AlmanacColors.WithAlpha(gilt, 0.16), 0.7, 0.55, -0.1);
            _breath.Background = Radial(AlmanacColors.WithAlpha(gilt, 0.14), 0.4, 0.3, 0);
            var day = zone is null ? IsoDayOfWeek.Friday : time.InZone(DateTimeZoneProviders.Tzdb[zone]).DayOfWeek;
            var image = Engraving.Image(PrayerAlmanac.Pattern(day), 150, AlmanacColors.WithAlpha(gilt, 0.27));
            _cornerStart.Source = _cornerEnd.Source = image;
        }

        var today = zone is null ? null : (LocalDate?)SystemClock.Instance.GetCurrentInstant().InZone(DateTimeZoneProviders.Tzdb[zone]).Date;
        var now = p.Label("now");
        Style(_eyebrow, p, p.Rtl ? 17 : 13, gilt, bold: true);
        _eyebrow.CharacterSpacing = p.Rtl ? 0 : 240;
        var eyebrow = today is { } date ? now + format.Separator + format.Date(date, "dddd d MMMM") : now;
        Set(_eyebrow, p.Rtl ? eyebrow : eyebrow.ToUpper(format.Culture));

        Style(_name, p, _compact || _narrow ? 96 : 132, text, line: 1.08);
        Set(_name, zone is not null ? format.PrayerName(prayer, time, zone) : p.Label(prayer));
        if (!_shone)
        {
            _shone = true;
            if (!highContrast) Shine.Run(_name, text, gilt, p.Rtl, _window.DispatcherQueue);
        }
        else if (_name.Foreground is SolidColorBrush) _name.Foreground = Brush(text);
        Style(_clock, p, 28, soft);
        Set(_clock, zone is not null ? format.Clock(time, zone) : "");
        Style(_message, p, 24, soft, line: 1.35);
        Set(_message, p.Label("prayerFocusMessage"));

        _verseBlock.BorderBrush = Brush(AlmanacColors.WithAlpha(text, highContrast ? 1 : 0.15));
        _verse.FontFamily = PresentationAssets.Font("Amiri");
        _verse.FontSize = _compact ? 28 : 34; _verse.LineHeight = Math.Ceiling(_verse.FontSize * 1.9);
        _verse.LineStackingStrategy = LineStackingStrategy.BlockLineHeight;
        _verse.Foreground = Brush(gilt);
        var verse = p.Strings.GetValueOrDefault("verse", PrayerVerse);
        Set(_verse, verse);
        AutomationProperties.SetName(_verse, verse.Trim('﴿', '﴾', ' '));
        Style(_reference, p, 15, soft);
        _reference.FlowDirection = p.Rtl ? FlowDirection.RightToLeft : FlowDirection.LeftToRight;
        _reference.CharacterSpacing = p.Rtl ? 0 : 50;
        Set(_reference, format.Localize(p.Label("prayerFocusVerseReference")).Replace(" · ", format.Separator));

        Style(_remainingLabel, p, 19, soft);
        Set(_remainingLabel, p.Label("prayerFocusTimeRemaining"));
        _remainingLabel.Margin = new Thickness(0, 0, 0, 8);
        var amiri = p.FontFamily == "Amiri";
        _counter.Font = PresentationAssets.AlmanacFont(p);
        _counter.Size = _counter.UnitSize = _counter.SmallUnitSize = amiri ? 56 : 48;
        _counter.UnitGap = 0;
        _counter.Foreground = _counter.UnitForeground = Brush(text);
        _counter.DigitSystem = format.DigitSystem;
        var minutes = format.Number(remaining / 60, 2, false);
        var seconds = format.Number(remaining % 60, 2, false);
        _counter.Set([.. minutes.Select(digit => new AlmanacPiece(digit.ToString(), Digit: true)), new AlmanacPiece(":"),
            .. seconds.Select(digit => new AlmanacPiece(digit.ToString(), Digit: true))], true);
        AutomationProperties.SetName(_counter.Panel, _remainingLabel.Text + " " + minutes + ":" + seconds);
        _leader.Root.Margin = new Thickness(0, 0, 0, Math.Round(_counter.Size * 0.3));
        _leader.Colors(Brush(AlmanacColors.WithAlpha(text, highContrast ? 1 : 0.4)), Brush(gilt));
        var elapsed = _sessionDuration == 0 ? 1 : Math.Clamp(1 - remaining / (double)_sessionDuration, 0, 1);
        _leader.Set(elapsed, true, !canDismiss && remaining > 0, true);

        // What holds the moment: the adhan, or a Focus that can't end early.
        _status.Visibility = audioPlaying || !canDismiss ? Visibility.Visible : Visibility.Collapsed;
        _lamp.Visibility = _stop.Visibility = audioPlaying ? Visibility.Visible : Visibility.Collapsed;
        _lamp.Fill = Brush(gilt);
        Pulse(audioPlaying && Motion.Enabled);
        Style(_statusText, p, 19, AlmanacColors.WithAlpha(text, highContrast ? 1 : 0.75));
        Set(_statusText, audioPlaying
            ? p.Label("adhanPlaying").Replace("{prayer}", _name.Text)
            : p.Label("prayerFocusLockedHint"));
        var stopLabel = (TextBlock)_stop.Content;
        Style(stopLabel, p, 19, link, bold: true);
        Set(stopLabel, p.Label("stop"));
        AutomationProperties.SetName(_stop, p.Label("prayerStopAdhan"));

        _dismiss.Visibility = canDismiss ? Visibility.Visible : Visibility.Collapsed;
        Style(_dismissLabel, p, 26, link, bold: true);
        Set(_dismissLabel, p.Label("prayerDismissFocus"));
        Style(_exitLabel, p, 17, soft);
        Set(_exitLabel, p.Label("emergencyExit"));
        foreach (var key in new[] { _dismissKey, _exitKey })
        {
            key.BorderBrush = Brush(AlmanacColors.WithAlpha(text, highContrast ? 1 : 0.4));
            ((TextBlock)key.Child).Foreground = Brush(soft);
        }
        foreach (var button in new[] { _dismiss, _exit, _stop }) Tone(button, text, highContrast, system);
        AutomationProperties.SetName(_dismiss, p.Label("prayerDismissFocus"));
        AutomationProperties.SetAcceleratorKey(_dismiss, "Enter");
        AutomationProperties.SetName(_exit, p.Label("emergencyExit"));
        AutomationProperties.SetAcceleratorKey(_exit, "Escape");
        Layout();
    }

    /// While the adhan plays, its lamp breathes.
    private void Pulse(bool on)
    {
        if (on == (_pulse is not null)) return;
        if (!on) { _pulse!.Stop(); _pulse = null; return; }
        var scale = new ScaleTransform();
        _lamp.RenderTransformOrigin = new Windows.Foundation.Point(0.5, 0.5);
        _lamp.RenderTransform = scale;
        _pulse = new Microsoft.UI.Xaml.Media.Animation.Storyboard
            { RepeatBehavior = Microsoft.UI.Xaml.Media.Animation.RepeatBehavior.Forever, AutoReverse = true };
        foreach (var axis in new[] { "ScaleX", "ScaleY" })
        {
            var grow = new Microsoft.UI.Xaml.Media.Animation.DoubleAnimation { From = 0.7, To = 1.3,
                Duration = TimeSpan.FromSeconds(0.8), EasingFunction = new Microsoft.UI.Xaml.Media.Animation.SineEase() };
            Microsoft.UI.Xaml.Media.Animation.Storyboard.SetTarget(grow, scale);
            Microsoft.UI.Xaml.Media.Animation.Storyboard.SetTargetProperty(grow, axis);
            _pulse.Children.Add(grow);
        }
        _pulse.Begin();
    }

    /// A large display gets the full scale; a short or narrow one sets the name smaller and the clock below it.
    private void Layout()
    {
        if (_size.Width == 0) return;
        _compact = _size.Height < 760; _narrow = _size.Width < 900;
        _column.Width = Math.Min(700, _size.Width - 64);
        Grid.SetRow(_clock, _narrow ? 1 : 0); Grid.SetColumn(_clock, _narrow ? 0 : 1);
        _clock.HorizontalAlignment = HorizontalAlignment.Left;
        _clock.Margin = _narrow ? new Thickness(0, 4, 0, 6) : new Thickness(12, 0, 0, _name.FontSize * 0.2);
        _message.Margin = new Thickness(0, _narrow ? 0 : 2, 0, 0);
        _verseBlock.Margin = new Thickness(0, _compact ? 22 : 34, 0, 0);
        _verseBlock.Padding = new Thickness(0, _compact ? 20 : 30, 0, 0);
        _timer.Margin = new Thickness(0, _compact ? 30 : 56, 0, 0);
        _status.Margin = new Thickness(0, 24, 0, 0);
        _actions.Margin = new Thickness(0, 30, 0, 0);
        // Engravings centred 60 px in from two corners: the start's top and the end's bottom.
        foreach (var corner in new[] { _cornerStart, _cornerEnd })
        {
            corner.Width = corner.Height = 304;
            corner.Margin = new Thickness(60 - 152);
        }
    }

    /// Focus takes the keyboard at prayer time, as the Mac panel does: a
    /// background helper isn't granted the foreground, so join the input of
    /// the window that has it for the moment of the switch. Without this,
    /// typing would go on into the hidden app and Return wouldn't dismiss.
    private static void TakeKeyboard(nint handle)
    {
        var foreground = NativeMethods.GetForegroundWindow();
        if (foreground == handle) return;
        var theirs = foreground == 0 ? 0 : NativeMethods.GetWindowThreadProcessId(foreground, out _);
        var ours = NativeMethods.GetCurrentThreadId();
        var joined = theirs != 0 && theirs != ours && NativeMethods.AttachThreadInput(ours, theirs, true);
        try { NativeMethods.BringWindowToTop(handle); NativeMethods.SetForegroundWindow(handle); }
        finally { if (joined) NativeMethods.AttachThreadInput(ours, theirs, false); }
    }

    private static Image Corner() => new() { IsHitTestVisible = false, Stretch = Stretch.Uniform };

    private static RadialGradientBrush Radial(Windows.UI.Color color, double radiusX, double radiusY, double centerY) => new()
    {
        Center = new Windows.Foundation.Point(0.5, centerY), GradientOrigin = new Windows.Foundation.Point(0.5, centerY),
        RadiusX = radiusX, RadiusY = radiusY,
        GradientStops = { new GradientStop { Color = color, Offset = 0 },
            new GradientStop { Color = AlmanacColors.WithAlpha(color, 0), Offset = 0.7 } },
    };

    private static Border Key(string text) => new()
    {
        BorderThickness = new Thickness(1), CornerRadius = new CornerRadius(4), Padding = new Thickness(5, 0, 5, 1),
        VerticalAlignment = VerticalAlignment.Center, FlowDirection = FlowDirection.LeftToRight,
        // Key hints are Windows' own type, whatever the app font.
        Child = new TextBlock { Text = text, FontSize = 11, FontFamily = new FontFamily("Segoe UI Variable Small, Segoe UI") },
    };

    private static Button Quiet() => new()
    {
        Background = new SolidColorBrush(Microsoft.UI.Colors.Transparent), BorderThickness = new Thickness(0),
        Padding = new Thickness(8, 4, 8, 4), CornerRadius = new CornerRadius(4), VerticalAlignment = VerticalAlignment.Center,
    };

    private void Tone(Button button, Windows.UI.Color text, bool highContrast, UISettings system)
    {
        var hover = highContrast ? system.UIElementColor(UIElementType.Highlight) : AlmanacColors.WithAlpha(text, 0.08);
        button.Resources["ButtonBackground"] = Brush(Windows.UI.Color.FromArgb(0, 0, 0, 0));
        button.Resources["ButtonBackgroundPointerOver"] = Brush(hover);
        button.Resources["ButtonBackgroundPressed"] = Brush(AlmanacColors.WithAlpha(hover, 1.5));
        button.Resources["ButtonBorderBrushPointerOver"] = Brush(Windows.UI.Color.FromArgb(0, 0, 0, 0));
        button.Resources["ButtonBorderBrushPressed"] = Brush(Windows.UI.Color.FromArgb(0, 0, 0, 0));
        button.Resources["ButtonForegroundPointerOver"] = Brush(highContrast ? system.UIElementColor(UIElementType.HighlightText) : text);
    }

    private void Style(TextBlock block, Presentation p, double size, Windows.UI.Color color, double line = 1.3, bool bold = false)
    {
        PresentationAssets.Almanac(block, p, size, line, bold);
        if (block != _name || block.Foreground is SolidColorBrush or null) block.Foreground = Brush(color);
    }

    private static void Set(TextBlock block, string text) { if (block.Text != text) block.Text = text; }

    private SolidColorBrush Brush(Windows.UI.Color color)
    {
        if (!_brushes.TryGetValue(color, out var brush)) _brushes[color] = brush = new SolidColorBrush(color);
        return brush;
    }

    public void Close()
    {
        _closing = true;
        _breathing?.Stop(); _pulse?.Stop();
        _window.Close();
    }

    public Task Export(string path) => PrayerPopup.ExportElement(_root, path);
}
