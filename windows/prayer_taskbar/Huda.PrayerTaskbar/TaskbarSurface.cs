using System.Runtime.InteropServices;
using Huda.PrayerTaskbar.Core;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Hosting;
using Microsoft.UI.Xaml.Media;
using Microsoft.UI.Xaml.Shapes;
using Microsoft.Win32;
using Windows.Foundation;
using Windows.Graphics;
using Windows.UI;
using Windows.UI.ViewManagement;

namespace Huda.PrayerTaskbar;

internal sealed class TaskbarSurface(Action click) : IDisposable
{
    private NativeWindow? _host;
    private DesktopWindowXamlSource? _source;
    private Button? _button;
    private BitmapIcon? _logo;
    private StackPanel? _content, _caption;
    private Ellipse? _lamp;
    private Odometer _line = new(), _time = new();
    private Leader _leader = new(5);
    private AlmanacCaption? _almanac;
    private string? _arrived;
    private readonly Microsoft.UI.Dispatching.DispatcherQueue _dispatcher = Microsoft.UI.Dispatching.DispatcherQueue.GetForCurrentThread();
    private readonly SolidColorBrush _background = new(), _foreground = new(), _hover = new(), _pressed = new();
    private readonly UISettings _systemColors = new();
    private readonly AccessibilitySettings _accessibility = new();
    private TaskbarPreferences? _appearance;
    private ElementTheme _appearanceTheme;
    private bool _highContrast;
    private uint _primary;
    private readonly TextBlock _measurement = new() { FontSize = 13 };
    private int _width = 160, _height = 64;
    public int Width => Volatile.Read(ref _width);
    /// The stacked caption's height on a side taskbar, in DIPs.
    public int Height => Volatile.Read(ref _height);
    private bool _vertical;
    public string Placement { get; private set; } = "hidden";
    public NativeMethods.Rect? Anchor { get; private set; }
    private bool _enabled;
    private string? _text;
    private TaskbarConfiguration? _config;

    public void Update(TaskbarConfiguration config, string text, AlmanacCaption? caption = null)
    {
        _config = config;
        _almanac = caption;
        _enabled = LifecyclePolicy.ShowTaskbar(config.Preferences);
        if (!_enabled) { Volatile.Write(ref _width, 0); Hide(); Placement = "hidden"; return; }
        var iconOnly = config.Preferences.Style == "iconOnly";
        var showIcon = iconOnly || config.Preferences.ShowIcon;
        var amiri = config.Presentation.FontFamily == "Amiri";
        // Amiri sizes; Segoe sets a little smaller for the same look.
        var fontSize = config.Preferences.TextSize switch { "small" => 13, "large" => 16.5, _ => 14.5 } * (amiri ? 1 : 0.86);
        // Measure the complete translated text at the native font size in DIPs.
        _measurement.FontFamily = PresentationAssets.AlmanacFont(config.Presentation);
        _measurement.FontSize = fontSize;
        if (_measurement.Text != text) _measurement.Text = text;
        _measurement.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
        // Digits are set in equal cells as they roll: allow a little more than the text.
        var lamp = config.Location is { Verified: false } ? 12 : 0;
        Volatile.Write(ref _width, iconOnly ? 40 : Math.Clamp((int)Math.Ceiling(_measurement.DesiredSize.Width * 1.06) +
            (showIcon ? 50 : 22) + lamp, 56, 380));
        Volatile.Write(ref _height, iconOnly ? 40 : (int)Math.Ceiling(fontSize * 1.12 * 2 + (showIcon ? 30 : 8) + 14));
        if (_button is not null)
        {
            ApplyAppearance(config);
            ApplyCaption(config, text, caption, fontSize, iconOnly, showIcon);
            // The logo keeps its place on the right in every language; only the words run right to left.
            _button.FlowDirection = FlowDirection.LeftToRight;
            _caption!.FlowDirection = config.Presentation.Rtl ? FlowDirection.RightToLeft : FlowDirection.LeftToRight;
            var tooltip = config.Location is { Verified: false }
                ? text + "\n" + config.Presentation.Label("verifyLocation") : text;
            AutomationProperties.SetName(_button, config.Presentation.Label("prayerTimes") + ", " + tooltip);
            ToolTipService.SetToolTip(_button, tooltip);
        }
        _text = text;
    }

    /// The almanac in miniature: the app's wording with rolling digits, a fine
    /// rule under it with a gilt diamond travelling toward the prayer (beating
    /// in the last ten minutes), and the name catching the light as it comes in.
    private void ApplyCaption(TaskbarConfiguration config, string text, AlmanacCaption? caption, double size,
        bool iconOnly, bool showIcon)
    {
        var p = config.Presentation;
        var format = new PrayerFormat(p);
        _content!.Orientation = _vertical ? Orientation.Vertical : Orientation.Horizontal;
        // Beside the text, the logo is on the right; above it on a side taskbar.
        UIElement[] order = _vertical ? [_logo!, _lamp!, _caption!] : [_lamp!, _caption!, _logo!];
        if (!order.SequenceEqual(_content.Children))
        {
            _content.Children.Clear();
            foreach (var child in order) _content.Children.Add(child);
        }
        _content.Spacing = _vertical ? 3 : 7;
        _logo!.Visibility = showIcon ? Visibility.Visible : Visibility.Collapsed;
        _caption!.Visibility = iconOnly ? Visibility.Collapsed : Visibility.Visible;
        _lamp!.Visibility = config.Location is { Verified: false } ? Visibility.Visible : Visibility.Collapsed;
        var ornament = Ornament(config);
        _lamp.Fill = new SolidColorBrush(ornament);
        foreach (var odometer in new[] { _line, _time })
        {
            odometer.Font = PresentationAssets.AlmanacFont(p);
            odometer.Size = odometer.UnitSize = odometer.SmallUnitSize = size;
            odometer.UnitGap = 0;
            odometer.Foreground = odometer.UnitForeground = _foreground;
            odometer.DigitSystem = format.DigitSystem;
            odometer.Panel.HorizontalAlignment = _vertical ? HorizontalAlignment.Center : HorizontalAlignment.Left;
        }
        var pieces = caption is null ? [new AlmanacPiece(text)] : _vertical ? caption.Stacked : caption.Pieces;
        var split = pieces.ToList().FindIndex(piece => piece.Break);
        _line.Set(split < 0 ? pieces : pieces.Take(split).ToArray(), true);
        _time.Set(split < 0 ? [] : pieces.Skip(split + 1).ToArray(), true);
        _time.Panel.Visibility = split < 0 ? Visibility.Collapsed : Visibility.Visible;
        var dots = _foreground.Color;
        _leader.Colors(new SolidColorBrush(Windows.UI.Color.FromArgb(97, dots.R, dots.G, dots.B)), new SolidColorBrush(ornament));
        _leader.Root.Visibility = caption is null ? Visibility.Collapsed : Visibility.Visible;
        _leader.Root.Margin = _vertical ? new Thickness(8, 3, 8, 0) : new Thickness(0, 3, 0, 0);
        if (caption is not null) _leader.Set(caption.Progress, true, caption.Approaching, true);
        var arrival = caption is { Arriving: true } ? caption.Name : null;
        if (arrival != _arrived)
        {
            _arrived = arrival;
            if (arrival is not null && _line.NameBlock is { } name && !_accessibility.HighContrast)
                Shine.Run(name, _foreground.Color, ornament, p.Rtl, _dispatcher);
        }
    }

    /// The caption's gilt: the palette's ornament on a light taskbar, its gilt on a dark one.
    private Windows.UI.Color Ornament(TaskbarConfiguration config)
    {
        if (_accessibility.HighContrast) return _systemColors.UIElementColor(UIElementType.Highlight);
        var dark = _button?.RequestedTheme == ElementTheme.Dark;
        var tokens = (dark ? config.Presentation.Palette?.Dark : config.Presentation.Palette?.Light)
            ?? (dark ? PaletteTokens.FallbackDark : PaletteTokens.FallbackLight);
        return AlmanacColors.Argb(dark ? tokens.Gilt : tokens.Ornament);
    }

    public void Place(TaskbarLayout? layout)
    {
        if (!_enabled) return;
        if (layout is null || !NativeMethods.IsWindow(layout.Handle))
        { Hide(); Placement = "unavailable"; return; }
        try
        {
            if (_host is null || !NativeMethods.IsWindow(_host.Handle) ||
                NativeMethods.GetParent(_host.Handle) != layout.Handle)
            {
                DisposeHost();
                _host = new NativeWindow();
                // Avoid SetParent's cross-process DPI reset on an incompatible Explorer.
                if (!NativeMethods.AreDpiAwarenessContextsEqual(
                    NativeMethods.GetWindowDpiAwarenessContext(_host.Handle),
                    NativeMethods.GetWindowDpiAwarenessContext(layout.Handle)))
                    throw new InvalidOperationException("Explorer DPI context differs.");
                // Initialize the island while its host still belongs to our
                // top-level window tree. WinUI cannot initialize through an
                // Explorer ancestor owned by another process.
                _source = new DesktopWindowXamlSource();
                _source.Initialize(Microsoft.UI.Win32Interop.GetWindowIdFromWindow(_host.Handle));
                var content = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 7,
                    VerticalAlignment = VerticalAlignment.Center, HorizontalAlignment = HorizontalAlignment.Center };
                _logo = PresentationAssets.Logo(18);
                _logo.HorizontalAlignment = HorizontalAlignment.Center;
                _lamp = new Ellipse { Width = 7, Height = 7, VerticalAlignment = VerticalAlignment.Center,
                    HorizontalAlignment = HorizontalAlignment.Center, Visibility = Visibility.Collapsed };
                _caption = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
                // New parts for every host: those of an island that went down
                // with Explorer never let go of their old parent.
                _line = new(); _time = new(); _leader = new(5);
                _caption.Children.Add(_line.Panel);
                _caption.Children.Add(_time.Panel);
                _caption.Children.Add(_leader.Root);
                _content = content;
                content.Children.Add(_lamp);
                content.Children.Add(_caption);
                content.Children.Add(_logo);
                _button = new Button { Content = content, Padding = new Thickness(8, 0, 8, 0),
                    BorderThickness = new Thickness(0), HorizontalAlignment = HorizontalAlignment.Stretch,
                    VerticalAlignment = VerticalAlignment.Stretch, CornerRadius = new CornerRadius(6),
                    Background = _background, Foreground = _foreground };
                foreach (var state in new[] { "", "PointerOver", "Pressed", "Disabled" })
                {
                    _button.Resources["ButtonBackground" + state] = state switch {
                        "PointerOver" => _hover, "Pressed" => _pressed, _ => _background };
                    _button.Resources["ButtonForeground" + state] = _foreground;
                    _button.Resources["ButtonBorderBrush" + state] = new SolidColorBrush(Microsoft.UI.Colors.Transparent);
                }
                _logo.Foreground = _foreground;
                _button.Click += (_, _) => click();
                _source.Content = _button;
                _source.SystemBackdrop = new TaskbarBackdrop();
                NativeMethods.SetWindowLongPtr(_host.Handle, -16,
                    (nint)(NativeMethods.WS_CHILD | NativeMethods.WS_CLIPCHILDREN));
                NativeMethods.SetParent(_host.Handle, layout.Handle);
                if (NativeMethods.GetParent(_host.Handle) != layout.Handle)
                    throw new InvalidOperationException("Explorer attachment failed.");
                Update(_config!, _text!, _almanac);
            }
            if (_vertical != layout.Vertical) { _vertical = layout.Vertical; Update(_config!, _text!, _almanac); }
            // Horizontal taskbars give the caption a run of their width; side
            // taskbars a run of their height, the full width across.
            var (x, y, width, height) = layout.Vertical
                ? (0, layout.Y - layout.Bounds.Top, layout.Bounds.Width, layout.Height)
                : (layout.X - layout.Bounds.Left, 0, layout.Width, layout.Bounds.Height);
            NativeMethods.SetWindowPos(_host.Handle, 0, x, y, width, height, NativeMethods.SWP_NOACTIVATE);
            _source!.SiteBridge.MoveAndResize(new RectInt32(0, 0, width, height));
            _source.SiteBridge.Show();
            NativeMethods.ShowWindow(_host.Handle, layout.Visible ? 4 : 0);
            Anchor = new NativeMethods.Rect { Left = layout.Bounds.Left + x, Top = layout.Bounds.Top + y,
                Right = layout.Bounds.Left + x + width, Bottom = layout.Bounds.Top + y + height };
            Placement = "attached";
        }
        catch (Exception error) when (error is COMException or InvalidOperationException or System.ComponentModel.Win32Exception)
        { Console.Error.WriteLine(error); DisposeHost(); Placement = "unavailable"; }
    }

    internal static ElementTheme Theme(string theme) => theme switch {
        "light" => ElementTheme.Light, "dark" => ElementTheme.Dark,
        _ => SystemTheme(),
    };
    private void ApplyAppearance(TaskbarConfiguration config)
    {
        var preferences = config.Preferences;
        // The transparent caption sits on Windows' taskbar, which can use a
        // different theme from both Huda and Windows application windows.
        var theme = preferences.TransparentBackground ? TaskbarTheme() : Theme(config.Presentation.ThemeMode);
        var highContrast = _accessibility.HighContrast;
        // The palette's tone for this background: its light shade on a dark
        // taskbar, its deep one on a light taskbar.
        var dark = theme == ElementTheme.Dark;
        var palette = config.Presentation.Palette;
        var primary = palette is null ? config.Presentation.PrimaryColor
            : dark ? palette.Dark.Primary : palette.Light.Primary;
        _button!.RequestedTheme = theme;
        if (!highContrast && _appearance == preferences && _appearanceTheme == theme &&
            _highContrast == highContrast && _primary == primary) return;
        _appearance = preferences; _appearanceTheme = theme;
        _highContrast = highContrast; _primary = primary;
        _foreground.Color = highContrast ? _systemColors.GetColorValue(UIColorType.Foreground)
            : preferences.TextColor switch {
                "light" => Rgb(0xF5F5F5), "dark" => Rgb(0x202020),
                "appColor" => Rgb(primary),
                _ => dark ? Rgb(0xF5F5F5) : Rgb(0x202020) };
        _background.Color = highContrast ? _systemColors.GetColorValue(UIColorType.Background)
            : preferences.TransparentBackground ? Microsoft.UI.Colors.Transparent
            : dark ? Rgb(0x2D2D2D) : Rgb(0xF0F0F0);
        _hover.Color = highContrast ? _background.Color : InteractionBackground(_background.Color, dark, 24);
        _pressed.Color = highContrast ? _background.Color : InteractionBackground(_background.Color, dark, 40);
    }
    private static Color InteractionBackground(Color background, bool dark, byte alpha)
    {
        var channel = dark ? (byte)255 : (byte)0;
        if (background.A == 0) return Color.FromArgb(alpha, channel, channel, channel);
        byte Mix(byte value) => (byte)Math.Round(value + (channel - value) * alpha / 255d);
        return Color.FromArgb(255, Mix(background.R), Mix(background.G), Mix(background.B));
    }
    private static Color Rgb(uint value) => Color.FromArgb(255, (byte)(value >> 16), (byte)(value >> 8), (byte)value);
    private static ElementTheme TaskbarTheme()
    {
        try
        {
            using var key = Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize");
            if (key?.GetValue("SystemUsesLightTheme") is int light)
                return light == 0 ? ElementTheme.Dark : ElementTheme.Light;
        }
        catch (Exception error) when (error is System.Security.SecurityException or UnauthorizedAccessException or IOException) { }
        return SystemTheme();
    }
    private static ElementTheme SystemTheme()
    {
        var color = new Windows.UI.ViewManagement.UISettings().GetColorValue(
            Windows.UI.ViewManagement.UIColorType.Background);
        return color.R + color.G + color.B < 384 ? ElementTheme.Dark : ElementTheme.Light;
    }
    private void Hide() { if (_host is not null) NativeMethods.ShowWindow(_host.Handle, 0); Anchor = null; }
    private void DisposeHost()
    {
        // Explorer takes the host down with it when it restarts. The island's
        // bridge is then gone too, and touching its backdrop is an access
        // violation that ends the companion.
        if (_source is not null && _host is not null && NativeMethods.IsWindow(_host.Handle))
            _source.SystemBackdrop = null;
        _source?.Dispose(); _source = null; _button = null; _logo = null; _appearance = null;
        _content = null; _caption = null; _lamp = null; _arrived = null;
        _host?.Dispose(); _host = null; Anchor = null;
    }
    public async Task Export(string path)
    {
        if (_button is not null && Placement == "attached") await PrayerPopup.ExportElement(_button, path);
    }
    public void Dispose() => DisposeHost();
}
