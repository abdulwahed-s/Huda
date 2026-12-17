using System.Runtime.InteropServices;
using Huda.PrayerTaskbar.Core;
using Microsoft.UI.Composition.SystemBackdrops;
using Microsoft.UI.Windowing;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Input;
using Microsoft.UI.Xaml.Media;
using Windows.Graphics;
using Windows.UI;
using Windows.UI.ViewManagement;

namespace Huda.PrayerTaskbar;

/// The tray icon's right-click menu, drawn by Huda: the almanac's acrylic and
/// palette, and the home plates' glyphs beside each place. Windows' own tray
/// menu can't show icons or hide what doesn't apply, and H.NotifyIcon's WinUI
/// menu window clips its text, so this is a small window of its own.
internal sealed class TrayMenu
{
    public sealed record Entry(string Key, string? Glyph, string Symbol, Action Action, bool Logo = false);

    private const double MinimumWidth = 228;
    private static readonly bool Windows11 = Environment.OSVersion.Version.Build >= 22000;
    private readonly Window _window = new();
    private readonly Grid _root = new() { MinWidth = MinimumWidth };
    private readonly Border _tint = new();
    private readonly StackPanel _items = new() { Padding = new Thickness(4) };
    private readonly ContentControl _host = new() { IsTabStop = true, UseSystemFocusVisuals = false,
        HorizontalContentAlignment = HorizontalAlignment.Stretch, VerticalContentAlignment = VerticalAlignment.Stretch };
    private readonly AccessibilitySettings _accessibility = new();
    private readonly List<Button> _buttons = [];
    private string? _backdrop;
    private bool _closing;

    public bool Visible => _window.AppWindow.IsVisible;

    public TrayMenu()
    {
        _root.Children.Add(_tint);
        _root.Children.Add(_items);
        _host.Content = _root;
        _window.Content = _host;
        _window.Title = "Huda";
        _window.AppWindow.IsShownInSwitchers = false;
        var presenter = OverlappedPresenter.CreateForDialog();
        presenter.SetBorderAndTitleBar(true, false);
        presenter.IsAlwaysOnTop = true; presenter.IsResizable = false;
        presenter.IsMaximizable = false; presenter.IsMinimizable = false;
        _window.AppWindow.SetPresenter(presenter);
        _window.Activated += (_, args) => {
            if (args.WindowActivationState == WindowActivationState.Deactivated) Hide();
        };
        _window.AppWindow.Closing += (_, args) => { if (!_closing) { args.Cancel = true; Hide(); } };
        _host.KeyDown += (_, args) => {
            if (args.Key == Windows.System.VirtualKey.Escape) { args.Handled = true; Hide(); }
            if (args.Key is Windows.System.VirtualKey.Down or Windows.System.VirtualKey.Up)
            {
                // Windows' menus move through their items with the arrow keys, wrapping.
                var shown = _buttons.Where(button => button.Visibility == Visibility.Visible).ToList();
                if (shown.Count == 0) return;
                var index = shown.IndexOf(FocusManager.GetFocusedElement(_root.XamlRoot) as Button ?? shown[0]);
                var down = args.Key == Windows.System.VirtualKey.Down;
                var next = index < 0 ? 0 : (index + (down ? 1 : -1) + shown.Count) % shown.Count;
                args.Handled = shown[next].Focus(FocusState.Keyboard);
            }
        };
    }

    /// Lays the menu out for [config]: [groups] are separated by a rule, and
    /// [shown] decides, at each open, which entries apply.
    public void Show(TaskbarConfiguration config, IReadOnlyList<IReadOnlyList<Entry>> groups, Func<string, bool> shown,
        Func<string, bool> enabled)
    {
        var p = config.Presentation;
        var theme = TaskbarSurface.Theme(p.ThemeMode);
        var dark = theme == ElementTheme.Dark;
        var highContrast = _accessibility.HighContrast;
        var acrylic = Windows11 && !highContrast;
        var c = AlmanacColors.Resolve(p, dark, highContrast, acrylic);
        _root.RequestedTheme = theme;
        _root.FlowDirection = p.Rtl ? FlowDirection.RightToLeft : FlowDirection.LeftToRight;
        _tint.Background = new SolidColorBrush(c.Surface);
        var backdrop = acrylic ? "acrylic" : "solid";
        if (_backdrop != backdrop)
        {
            _backdrop = backdrop;
            _window.SystemBackdrop = acrylic && DesktopAcrylicController.IsSupported() ? new DesktopAcrylicBackdrop() : null;
        }

        _items.Children.Clear(); _buttons.Clear();
        var first = true;
        foreach (var group in groups)
        {
            var entries = group.Where(entry => shown(entry.Key)).ToList();
            if (entries.Count == 0) continue;
            if (!first) _items.Children.Add(new Border { Height = 1, Margin = new Thickness(8, 4, 8, 4),
                Background = new SolidColorBrush(c.Rule) });
            first = false;
            foreach (var entry in entries) _items.Children.Add(Item(entry, p, c, enabled(entry.Key)));
        }

        var destination = Place();
        _window.AppWindow.MoveAndResize(destination);
        _window.AppWindow.Show(); _window.Activate();
        _host.Focus(FocusState.Programmatic);
    }

    private Button Item(Entry entry, Presentation p, AlmanacColors c, bool enabled)
    {
        var text = new TextBlock { Text = p.Label(entry.Key), VerticalAlignment = VerticalAlignment.Center,
            TextTrimming = TextTrimming.CharacterEllipsis };
        PresentationAssets.Almanac(text, p, 14, 1.2, false, false);
        text.Foreground = new SolidColorBrush(c.OnSurface);
        // The glyph is tinted the palette's ornament, as on the home plates;
        // a contrast theme uses its own text colour throughout.
        var tint = c.HighContrast ? c.OnSurface : c.Ornament;
        FrameworkElement icon;
        if (entry.Logo)
        {
            var logo = PresentationAssets.Logo(16);
            logo.Foreground = new SolidColorBrush(tint);
            icon = logo;
        }
        else if (entry.Glyph is { } glyph && Engraving.MenuGlyph(glyph, tint) is { } image)
            icon = new Image { Source = image, Width = 18, Height = 18, Stretch = Stretch.Uniform };
        else
            icon = new FontIcon { Glyph = entry.Symbol, FontSize = 15, Foreground = new SolidColorBrush(tint) };
        var iconBox = new Grid { Width = 20, Height = 20, VerticalAlignment = VerticalAlignment.Center };
        iconBox.Children.Add(icon);
        icon.HorizontalAlignment = HorizontalAlignment.Center; icon.VerticalAlignment = VerticalAlignment.Center;
        AutomationProperties.SetAccessibilityView(iconBox, Microsoft.UI.Xaml.Automation.Peers.AccessibilityView.Raw);

        var row = new Grid { ColumnSpacing = 12 };
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        Grid.SetColumn(text, 1);
        row.Children.Add(iconBox); row.Children.Add(text);

        var button = new Button {
            Content = row, IsEnabled = enabled, MinHeight = 36,
            HorizontalAlignment = HorizontalAlignment.Stretch, HorizontalContentAlignment = HorizontalAlignment.Stretch,
            Padding = new Thickness(12, 6, 16, 6), CornerRadius = new CornerRadius(4),
            BorderThickness = new Thickness(0), Background = new SolidColorBrush(Color.FromArgb(0, 0, 0, 0)),
        };
        var hover = c.HighContrast ? c.Highlight : AlmanacColors.WithAlpha(c.OnSurface, 0.07);
        var press = c.HighContrast ? c.Highlight : AlmanacColors.WithAlpha(c.OnSurface, 0.11);
        button.Resources["ButtonBackground"] = new SolidColorBrush(Color.FromArgb(0, 0, 0, 0));
        button.Resources["ButtonBackgroundPointerOver"] = new SolidColorBrush(hover);
        button.Resources["ButtonBackgroundPressed"] = new SolidColorBrush(press);
        button.Resources["ButtonBackgroundDisabled"] = new SolidColorBrush(Color.FromArgb(0, 0, 0, 0));
        button.Resources["ButtonBorderBrushPointerOver"] = new SolidColorBrush(Color.FromArgb(0, 0, 0, 0));
        button.Resources["ButtonBorderBrushPressed"] = new SolidColorBrush(Color.FromArgb(0, 0, 0, 0));
        if (!enabled) row.Opacity = 0.45;
        AutomationProperties.SetName(button, text.Text);
        button.Click += (_, _) => { Hide(); entry.Action(); };
        _buttons.Add(button);
        return button;
    }

    /// At the pointer, on the taskbar's side of it, inside the work area, as Windows' tray menus open.
    private RectInt32 Place()
    {
        NativeMethods.GetCursorPos(out var cursor);
        var monitor = NativeMethods.MonitorFromPoint(cursor, 2);
        var info = new NativeMethods.MonitorInfo { Size = Marshal.SizeOf<NativeMethods.MonitorInfo>() };
        NativeMethods.GetMonitorInfo(monitor, ref info);
        var dpi = NativeMethods.GetDpiForMonitor(monitor, 0, out var monitorDpi, out _) == 0 ? monitorDpi : 96u;
        if (dpi == 0) dpi = 96;
        var handle = WinRT.Interop.WindowNative.GetWindowHandle(_window);
        NativeMethods.GetWindowRect(handle, out var outer);
        NativeMethods.GetClientRect(handle, out var client);
        var windowDpi = NativeMethods.GetDpiForWindow(handle);
        if (windowDpi == 0) windowDpi = 96;
        var frameWidth = Math.Max(0, outer.Width - client.Width) * (double)dpi / windowDpi;
        var frameHeight = Math.Max(0, outer.Height - client.Height) * (double)dpi / windowDpi;
        _root.Measure(new Windows.Foundation.Size(double.PositiveInfinity, double.PositiveInfinity));
        var width = (int)Math.Ceiling(Math.Max(MinimumWidth, _root.DesiredSize.Width) * dpi / 96 + frameWidth);
        var height = (int)Math.Ceiling(_root.DesiredSize.Height * dpi / 96 + frameHeight);
        var work = new PixelRect(info.Work.Left, info.Work.Top, info.Work.Right, info.Work.Bottom);
        var screen = new PixelRect(info.Monitor.Left, info.Monitor.Top, info.Monitor.Right, info.Monitor.Bottom);
        var edge = work.Top > screen.Top ? TaskbarEdge.Top : work.Left > screen.Left ? TaskbarEdge.Left
            : work.Right < screen.Right ? TaskbarEdge.Right : TaskbarEdge.Bottom;
        var placed = FlyoutPlacement.Place(new PixelRect(cursor.X, cursor.Y, cursor.X + 1, cursor.Y + 1),
            work, edge, width, height, (int)Math.Round(8 * dpi / 96.0));
        return new RectInt32(placed.Left, placed.Top, placed.Width, placed.Height);
    }

    public void Hide() { if (Visible) _window.AppWindow.Hide(); }
    public void Close() { _closing = true; _window.Close(); }
}
