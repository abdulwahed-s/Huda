using System.Runtime.InteropServices;
using System.Runtime.InteropServices.WindowsRuntime;
using Huda.PrayerTaskbar.Core;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Automation.Peers;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using Microsoft.UI.Xaml.Media.Animation;
using Microsoft.UI.Xaml.Media.Imaging;
using Microsoft.UI.Xaml.Shapes;
using Windows.UI;
using Windows.UI.ViewManagement;

namespace Huda.PrayerTaskbar;

/// The almanac's colours: the user's Lantern palette mixed as on the Mac
/// (`PrayerMenuPopover`), or the system's colours in a contrast theme.
internal sealed record AlmanacColors(Color Surface, Color Glow, Color OnSurface, Color Soft, Color Strong,
    Color Ornament, Color Shine, Color Rule, Color Error, Color Link, Color Footer, Color Stroke,
    Color Highlight, Color HighlightText, bool HighContrast, bool Dark, PaletteTokens Tokens)
{
    private static readonly UISettings Settings = new();

    public static AlmanacColors Resolve(Presentation presentation, bool dark, bool highContrast, bool acrylic)
    {
        var tokens = (dark ? presentation.Palette?.Dark : presentation.Palette?.Light)
            ?? (dark ? PaletteTokens.FallbackDark : PaletteTokens.FallbackLight);
        if (highContrast)
        {
            var window = Settings.UIElementColor(UIElementType.Window);
            var text = Settings.UIElementColor(UIElementType.WindowText);
            var highlight = Settings.UIElementColor(UIElementType.Highlight);
            var highlightText = Settings.UIElementColor(UIElementType.HighlightText);
            var link = Settings.UIElementColor(UIElementType.Hotlight);
            var gray = Settings.UIElementColor(UIElementType.GrayText);
            return new AlmanacColors(window, Color.FromArgb(0, 0, 0, 0), text, text, text, text, highlight, gray,
                text, link, window, text, highlight, highlightText, true, dark, tokens);
        }
        var (tint, glow) = !dark ? (0.11, 0.40) : tokens.PureBlack ? (0.20, 0.50) : (0.30, 0.60);
        var surface = Mix(Argb(tokens.ChromeEnd), Argb(tokens.SurfaceLow), tint);
        // Acrylic shows through a little; without it (Windows 10) the page is solid.
        surface.A = acrylic ? (byte)230 : (byte)255;
        var chromeEnd = Argb(tokens.ChromeEnd);
        return new AlmanacColors(
            surface, Color.FromArgb((byte)Math.Round(glow * 255), chromeEnd.R, chromeEnd.G, chromeEnd.B),
            Argb(tokens.OnSurface), Argb(tokens.OnSurfaceVariant), Argb(dark ? tokens.Primary : tokens.Lit),
            Argb(tokens.Ornament), Argb(dark ? tokens.Gilt : tokens.Ornament),
            Mix(chromeEnd, Argb(tokens.OutlineVariant), 0.2), Argb(tokens.Error),
            Argb(dark ? tokens.Primary : tokens.Lit),
            dark ? Color.FromArgb(46, 0, 0, 0) : Color.FromArgb(6, 0, 0, 0),
            dark ? Color.FromArgb(23, 255, 255, 255) : Color.FromArgb(20, 0, 0, 0),
            Argb(dark ? tokens.Primary : tokens.Lit), Argb(tokens.SurfaceLow), false, dark, tokens);
    }

    public static Color Argb(uint value) =>
        Color.FromArgb((byte)(value >> 24), (byte)(value >> 16), (byte)(value >> 8), (byte)value);

    /// `color-mix(in srgb, a amount, b)`.
    public static Color Mix(Color a, Color b, double amount)
    {
        byte Channel(byte x, byte y) => (byte)Math.Round(x * amount + y * (1 - amount));
        return Color.FromArgb(Channel(a.A, b.A), Channel(a.R, b.R), Channel(a.G, b.G), Channel(a.B, b.B));
    }

    public static Color WithAlpha(Color color, double alpha) =>
        Color.FromArgb((byte)Math.Round(color.A * alpha), color.R, color.G, color.B);
}

/// Windows' "Animation effects" setting: off, nothing moves.
internal static class Motion
{
    private static readonly UISettings Settings = new();
    public static bool Enabled => Settings.AnimationsEnabled;

    public static EasingFunctionBase Decelerate { get; } = new ExponentialEase { EasingMode = EasingMode.EaseOut, Exponent = 6 };
    /// The digits' spring: a small overshoot, then settle.
    public static EasingFunctionBase Spring { get; } = new BackEase { EasingMode = EasingMode.EaseOut, Amplitude = 0.35 };

    // A finished animation keeps holding its value over the property's own;
    // each property's last one is stopped before the next, or before a plain set.
    // When one ends or is replaced, its end value becomes the property's own,
    // so the next never starts from a stale value (a jump back, then a run).
    private static readonly System.Runtime.CompilerServices.ConditionalWeakTable<DependencyObject, Dictionary<string, (Storyboard Board, double To)>> Running = [];

    /// Let go of a property's animation; the property keeps where it was headed.
    public static void Stop(DependencyObject target, string property)
    {
        if (!Running.TryGetValue(target, out var boards) || !boards.Remove(property, out var running)) return;
        Write(target, property, running.To);
        running.Board.Stop();
    }

    private static void Write(DependencyObject target, string property, double value)
    {
        switch (target, property)
        {
            case (UIElement element, "Opacity"): element.Opacity = value; break;
            case (TranslateTransform move, "X"): move.X = value; break;
            case (TranslateTransform move, "Y"): move.Y = value; break;
            case (ScaleTransform scale, "ScaleX"): scale.ScaleX = value; break;
            case (ScaleTransform scale, "ScaleY"): scale.ScaleY = value; break;
            case (CompositeTransform composite, "TranslateX"): composite.TranslateX = value; break;
            case (CompositeTransform composite, "ScaleX"): composite.ScaleX = value; break;
            case (CompositeTransform composite, "ScaleY"): composite.ScaleY = value; break;
            default: throw new ArgumentException($"No setter for {property} on {target.GetType().Name}.");
        }
    }

    public static void Animate(DependencyObject target, string property, double to, double seconds,
        EasingFunctionBase? easing = null, double delay = 0, double? from = null)
    {
        Stop(target, property);
        Timeline animation;
        if (from is { } start && delay > 0)
        {
            // Held from the first frame: during a plain BeginTime delay the
            // compositor keeps showing the old value, not the one just set.
            var frames = new DoubleAnimationUsingKeyFrames { EnableDependentAnimation = true };
            frames.KeyFrames.Add(new DiscreteDoubleKeyFrame { KeyTime = TimeSpan.Zero, Value = start });
            frames.KeyFrames.Add(new DiscreteDoubleKeyFrame { KeyTime = TimeSpan.FromSeconds(delay), Value = start });
            frames.KeyFrames.Add(new EasingDoubleKeyFrame { KeyTime = TimeSpan.FromSeconds(delay + seconds), Value = to,
                EasingFunction = easing ?? Decelerate });
            animation = frames;
        }
        else
        {
            var plain = new DoubleAnimation { To = to, Duration = TimeSpan.FromSeconds(seconds),
                EasingFunction = easing ?? Decelerate, BeginTime = TimeSpan.FromSeconds(delay), EnableDependentAnimation = true };
            if (from is { } value) plain.From = value;
            animation = plain;
        }
        Storyboard.SetTarget(animation, target);
        Storyboard.SetTargetProperty(animation, property);
        var board = new Storyboard();
        board.Children.Add(animation);
        var boards = Running.GetOrCreateValue(target);
        boards[property] = (board, to);
        board.Completed += (_, _) =>
        {
            if (!boards.TryGetValue(property, out var running) || running.Board != board) return;
            boards.Remove(property);
            Write(target, property, to);
            board.Stop();
        };
        board.Begin();
    }

    /// The opening: an element rises 5 px into place as it fades in.
    public static void Rise(UIElement element, double delay, double seconds = 0.45)
    {
        var move = element.RenderTransform as TranslateTransform ?? new TranslateTransform();
        element.RenderTransform = move;
        Stop(element, "Opacity"); Stop(move, "Y");
        if (!Enabled) { element.Opacity = 1; move.Y = 0; return; }
        element.Opacity = 0; move.Y = 5;
        Animate(element, "Opacity", 1, seconds, null, delay, 0);
        Animate(move, "Y", 0, seconds, null, delay, 5);
    }
}

/// Digits that roll as they change, only the digits that change, always the
/// same way: counting down, the new digit drops in from above as the old one
/// leaves below; counting up, the other way. Driven frame by frame, so a
/// change never starts from anywhere but the digit on screen.
internal sealed class Odometer
{
    private const double Duration = 0.5;
    public StackPanel Panel { get; } = new() { Orientation = Orientation.Horizontal };
    /// The prayer's name, when the pieces include it (it shines as it comes in).
    public TextBlock? NameBlock { get; private set; }
    private string _shape = "", _value = "";
    private readonly List<Cell> _cells = [];
    private double _line;
    private Microsoft.UI.Dispatching.DispatcherQueueTimer? _timer;
    private DateTime _started;
    private int _direction;

    private sealed class Cell(TextBlock now, TextBlock next)
    {
        public TextBlock Now { get; } = now;
        public TextBlock Next { get; } = next;
        public TranslateTransform NowMove { get; } = new();
        public TranslateTransform NextMove { get; } = new();
        public int Digit = -1;
        public bool Moving;
    }

    public FontFamily Font { get; set; } = new("Segoe UI");
    public double Size { get; set; } = 56;
    public double UnitSize { get; set; } = 22;
    public double SmallUnitSize { get; set; } = 18;
    public Brush? Foreground { get; set; }
    public Brush? UnitForeground { get; set; }
    public string DigitSystem { get; set; } = "western";
    /// Space after a unit ("1h 51m"), in pixels.
    public double UnitGap { get; set; } = 10;

    /// Forget the built pieces (the panel moved to a new host).
    public void Reset()
    {
        Finish();
        _shape = ""; _value = ""; Panel.Children.Clear(); _cells.Clear(); NameBlock = null;
    }

    public void Set(IReadOnlyList<AlmanacPiece> pieces, bool animate)
    {
        var digits = pieces.Where(piece => piece.Digit).Select(piece => DigitValue(piece.Text)).ToArray();
        var value = string.Concat(digits);
        var shape = string.Join("|", pieces.Select(p => p.Digit ? "#" : p.Text + (p.Unit ? "u" : "") + (p.Small ? "s" : "") + (p.Break ? "b" : ""))) +
            DigitSystem + Size + Font.Source;
        var roll = animate && Motion.Enabled && _value.Length > 0 && value != _value;
        if (roll)
        {
            Finish();
            // Counting down drops new digits in from above.
            _direction = Compare(value, _value) < 0 ? 1 : -1;
        }
        if (shape != _shape)
        {
            // A digit more or fewer (10m → 9m): every digit comes in fresh.
            Finish();
            Build(pieces);
            _shape = shape;
        }
        else if (!roll) Finish();
        for (var i = 0; i < _cells.Count; i++)
        {
            var cell = _cells[i];
            if (cell.Digit == digits[i]) continue;
            var glyph = Glyph(digits[i]);
            if (roll)
            {
                cell.Next.Text = glyph;
                cell.Moving = true;
            }
            else
            {
                cell.Now.Text = glyph;
                cell.NowMove.Y = 0; cell.NextMove.Y = -_line;
            }
            cell.Digit = digits[i];
        }
        _value = value;
        if (roll && _cells.Any(cell => cell.Moving)) Start();
        AutomationProperties.SetName(Panel, string.Concat(pieces.Select(p => p.Text)));
    }

    private static int Compare(string a, string b) =>
        long.TryParse(a, out var x) && long.TryParse(b, out var y) ? x.CompareTo(y) : string.CompareOrdinal(a, b);

    private string Glyph(int digit) => PrayerFormat.MapDigits(digit.ToString(), DigitSystem);

    private void Start()
    {
        _started = DateTime.UtcNow;
        Frame(0);
        if (_timer is null)
        {
            _timer = Microsoft.UI.Dispatching.DispatcherQueue.GetForCurrentThread().CreateTimer();
            _timer.Interval = TimeSpan.FromMilliseconds(15);
            _timer.Tick += (_, _) =>
            {
                var t = (DateTime.UtcNow - _started).TotalSeconds / Duration;
                if (t >= 1) Finish(); else Frame(t);
            };
        }
        _timer.Start();
    }

    private void Frame(double t)
    {
        // Ease out: quick to leave, gentle to settle; no bounce.
        var eased = 1 - Math.Pow(1 - t, 3);
        foreach (var cell in _cells.Where(cell => cell.Moving))
        {
            cell.NowMove.Y = _direction * eased * _line;
            cell.NextMove.Y = -_direction * (1 - eased) * _line;
        }
    }

    /// Land every moving digit where it was going.
    private void Finish()
    {
        _timer?.Stop();
        foreach (var cell in _cells.Where(cell => cell.Moving))
        {
            cell.Now.Text = cell.Next.Text;
            cell.NowMove.Y = 0; cell.NextMove.Y = -_line;
            cell.Moving = false;
        }
    }

    private static int DigitValue(string text)
    {
        var ascii = PrayerFormat.ToAscii(text);
        return ascii.Length == 1 && char.IsAsciiDigit(ascii[0]) ? ascii[0] - '0' : 0;
    }

    private void Build(IReadOnlyList<AlmanacPiece> pieces)
    {
        Panel.Children.Clear(); _cells.Clear(); NameBlock = null;
        _line = Math.Ceiling(Size * 1.12);
        var width = PrayerFormat.MapDigits("0123456789", DigitSystem).Max(glyph => Measure(glyph.ToString()));
        StackPanel? run = null;
        foreach (var piece in pieces)
        {
            if (piece.Digit)
            {
                if (run is null)
                {
                    // A number keeps its own order inside right-to-left text.
                    run = new StackPanel { Orientation = Orientation.Horizontal, FlowDirection = FlowDirection.LeftToRight };
                    Panel.Children.Add(run);
                }
                var cell = new Cell(Text("", Size, Foreground, _line, TextAlignment.Center, width),
                    Text("", Size, Foreground, _line, TextAlignment.Center, width));
                cell.Now.RenderTransform = cell.NowMove;
                cell.Next.RenderTransform = cell.NextMove;
                cell.NextMove.Y = -_line;
                var root = new Grid { Width = width, Height = _line, VerticalAlignment = VerticalAlignment.Bottom,
                    Clip = new RectangleGeometry { Rect = new Windows.Foundation.Rect(0, 0, width, _line) } };
                root.Children.Add(cell.Now); root.Children.Add(cell.Next);
                AutomationProperties.SetAccessibilityView(root, AccessibilityView.Raw);
                run.Children.Add(root);
                _cells.Add(cell);
                continue;
            }
            run = null;
            // A stacked caption splits its lines itself (one odometer per line).
            if (piece.Break) continue;
            if (string.IsNullOrWhiteSpace(piece.Text))
            {
                Panel.Children.Add(new Border { Width = Math.Round(Size * 0.26) });
                continue;
            }
            var size = piece.Unit ? piece.Small ? SmallUnitSize : UnitSize : Size;
            // Text drops its edge spaces from layout; keep them as gaps.
            var space = Math.Round(size * 0.26);
            if (piece.Text.Length > 0 && char.IsWhiteSpace(piece.Text[0])) Panel.Children.Add(new Border { Width = space });
            var block = Text(piece.Text.Trim(), size, piece.Unit ? UnitForeground : Foreground, Math.Ceiling(size * 1.12));
            block.VerticalAlignment = VerticalAlignment.Bottom;
            // Units sit on the digits' baseline, a hair after the number.
            // (Amiri's tall line box puts a small unit's baseline low; lift it by the size difference.)
            block.Margin = piece.Unit ? new Thickness(0, 0, UnitGap, (Size - size) * 0.38) : new Thickness(0);
            AutomationProperties.SetAccessibilityView(block, AccessibilityView.Raw);
            if (piece.Name) NameBlock = block;
            Panel.Children.Add(block);
            if (piece.Text.Length > 0 && char.IsWhiteSpace(piece.Text[^1])) Panel.Children.Add(new Border { Width = space });
        }
    }

    private double Measure(string text)
    {
        var block = new TextBlock { Text = text, FontFamily = Font, FontSize = Size };
        block.Measure(new Windows.Foundation.Size(double.PositiveInfinity, double.PositiveInfinity));
        return Math.Ceiling(block.DesiredSize.Width);
    }

    private TextBlock Text(string text, double size, Brush? brush, double line, TextAlignment alignment = TextAlignment.Left,
        double width = double.NaN) => new()
    {
        Text = text, FontFamily = Font, FontSize = size, Foreground = brush, Width = width, TextAlignment = alignment,
        LineHeight = line, LineStackingStrategy = LineStackingStrategy.BlockLineHeight, Height = line,
    };
}

/// A contents-page leader: a dotted rule, a gilt rule laid over it as the
/// prayer nears, and the diamond travelling at its head.
internal sealed class Leader
{
    public Grid Root { get; } = new() { Height = 8, VerticalAlignment = VerticalAlignment.Center };
    // Round dots as small borders: a stroked shape fails inside Explorer's
    // taskbar island (it asks for a limited-access feature there).
    private readonly Canvas _dots = new() { Height = 1.5, VerticalAlignment = VerticalAlignment.Center };
    private readonly SolidColorBrush _dotBrush = new();
    private int _dotCount;
    private readonly Rectangle _gold = new() { Height = 1.5, HorizontalAlignment = HorizontalAlignment.Stretch,
        VerticalAlignment = VerticalAlignment.Center, RenderTransformOrigin = new Windows.Foundation.Point(0, 0.5) };
    private readonly Rectangle _diamond = new() { Width = 7, Height = 7, HorizontalAlignment = HorizontalAlignment.Left,
        VerticalAlignment = VerticalAlignment.Center, RenderTransformOrigin = new Windows.Foundation.Point(0.5, 0.5) };
    private readonly ScaleTransform _goldScale = new() { ScaleX = 0 };
    private readonly CompositeTransform _head = new() { Rotation = 45, TranslateX = -3.5 };
    private readonly ScaleTransform _dotsScale = new() { ScaleX = 1 };
    private Storyboard? _beat;
    private double _progress = -1;

    public Leader(double diamond = 7)
    {
        _diamond.Width = _diamond.Height = diamond;
        _head.TranslateX = -diamond / 2;
        _gold.RenderTransform = _goldScale;
        _diamond.RenderTransform = _head;
        _dots.RenderTransform = _dotsScale;
        _dots.RenderTransformOrigin = new Windows.Foundation.Point(0, 0.5);
        Root.Children.Add(_dots); Root.Children.Add(_gold); Root.Children.Add(_diamond);
        Root.SizeChanged += (_, args) => { Dot(args.NewSize.Width); Move(_progress, false); };
        AutomationProperties.SetAccessibilityView(Root, AccessibilityView.Raw);
    }

    public void Colors(Brush dots, Brush gold)
    {
        if (dots is SolidColorBrush solid) _dotBrush.Color = solid.Color;
        _gold.Fill = gold; _diamond.Fill = gold;
    }

    /// [progress] 0–1, or negative for a plain dotted leader.
    public void Set(double progress, bool showDots, bool beat, bool animate)
    {
        _dots.Opacity = showDots ? 1 : 0;
        _gold.Visibility = _diamond.Visibility = progress < 0 ? Visibility.Collapsed : Visibility.Visible;
        if (Math.Abs(progress - _progress) > 0.0005) Move(progress, animate);
        Beat(beat && Motion.Enabled);
    }

    /// The opening: the dots are set from the start of the line.
    public void Lay(double delay)
    {
        Motion.Stop(_dotsScale, "ScaleX");
        if (!Motion.Enabled) { _dotsScale.ScaleX = 1; return; }
        _dotsScale.ScaleX = 0;
        Motion.Animate(_dotsScale, "ScaleX", 1, 0.5, Motion.Decelerate, delay, 0);
    }

    private void Dot(double width)
    {
        var count = Math.Max(0, (int)Math.Floor((width + 2.2) / 3.7));
        if (count == _dotCount) return;
        _dotCount = count;
        _dots.Children.Clear();
        for (var i = 0; i < count; i++)
        {
            var dot = new Border { Width = 1.5, Height = 1.5, CornerRadius = new CornerRadius(0.75), Background = _dotBrush };
            Canvas.SetLeft(dot, i * 3.7);
            _dots.Children.Add(dot);
        }
    }

    public void Reset()
    {
        Motion.Stop(_goldScale, "ScaleX"); Motion.Stop(_head, "TranslateX"); Motion.Stop(_dotsScale, "ScaleX");
        _progress = -1; _goldScale.ScaleX = 0; _head.TranslateX = -_diamond.Width / 2;
    }

    private void Move(double progress, bool animate)
    {
        _progress = progress;
        var width = Root.ActualWidth;
        var value = Math.Max(0, progress);
        var x = value * width - _diamond.Width / 2;
        if (animate && Motion.Enabled && width > 0)
        {
            var ease = new CubicEase { EasingMode = EasingMode.EaseOut };
            Motion.Animate(_goldScale, "ScaleX", value, 0.9, ease);
            Motion.Animate(_head, "TranslateX", x, 0.9, ease);
        }
        else
        {
            Motion.Stop(_goldScale, "ScaleX"); Motion.Stop(_head, "TranslateX");
            _goldScale.ScaleX = value; _head.TranslateX = x;
        }
    }

    private void Beat(bool on)
    {
        if (on == (_beat is not null)) return;
        if (!on) { _beat!.Stop(); _beat = null; _head.ScaleX = _head.ScaleY = 1; return; }
        _beat = new Storyboard { RepeatBehavior = RepeatBehavior.Forever, AutoReverse = true };
        foreach (var axis in new[] { "ScaleX", "ScaleY" })
        {
            var grow = new DoubleAnimation { From = 1, To = 1.45, Duration = TimeSpan.FromSeconds(0.5),
                EasingFunction = new SineEase { EasingMode = EasingMode.EaseInOut } };
            Storyboard.SetTarget(grow, _head); Storyboard.SetTargetProperty(grow, axis);
            _beat.Children.Add(grow);
        }
        _beat.Begin();
    }
}

/// The gold-leaf shine that crosses a prayer's name as it comes in: twice,
/// 2.2 s each, then the name rests in its own colour.
internal static class Shine
{
    public static void Run(TextBlock block, Color rest, Color shine, bool rtl, Microsoft.UI.Dispatching.DispatcherQueue queue)
    {
        if (!Motion.Enabled) { block.Foreground = new SolidColorBrush(rest); return; }
        var light = AlmanacColors.Mix(Color.FromArgb(255, 255, 255, 255), shine, 0.45);
        var stops = new[] { -0.4, -0.12, -0.02, 0, 0.02, 0.12, 0.4 };
        var colors = new[] { rest, rest, shine, light, shine, rest, rest };
        var brush = new LinearGradientBrush { StartPoint = new Windows.Foundation.Point(0, 0), EndPoint = new Windows.Foundation.Point(1, 0) };
        for (var i = 0; i < stops.Length; i++) brush.GradientStops.Add(new GradientStop { Color = colors[i], Offset = stops[i] });
        block.Foreground = brush;
        var started = DateTime.UtcNow;
        var timer = queue.CreateTimer();
        timer.Interval = TimeSpan.FromMilliseconds(16);
        timer.Tick += (_, _) =>
        {
            var elapsed = (DateTime.UtcNow - started).TotalSeconds - 0.15;
            if (elapsed >= 4.4 || block.Foreground != brush)
            {
                timer.Stop();
                if (block.Foreground == brush) block.Foreground = new SolidColorBrush(rest);
                return;
            }
            var t = Math.Max(0, elapsed % 2.2 / 2.2);
            t = 1 - Math.Pow(1 - t, 2.2); // ease out
            var center = -0.3 + 1.6 * (rtl ? 1 - t : t);
            for (var i = 0; i < stops.Length; i++) brush.GradientStops[i].Offset = center + stops[i];
        };
        timer.Start();
    }
}

/// The day's engraving, rendered by the app as a white mask and tinted here.
internal static class Engraving
{
    private static readonly Dictionary<string, WriteableBitmap?> Cache = [];

    public static string? Folder => new[] { Paths.PrototypeDirectory is { } prototype ? System.IO.Path.Combine(prototype, "engravings") : null,
        System.IO.Path.Combine(Paths.DirectoryPath, "engravings") }.FirstOrDefault(path => path is not null && Directory.Exists(path));

    /// The mask tinted [color], or null until the app has written it.
    public static WriteableBitmap? Image(string pattern, int reach, Color color) =>
        Mask(Folder is { } folder ? System.IO.Path.Combine(folder, $"{pattern}@{reach}.png") : null, color);

    /// The tray menu's glyphs: the home plates' art, rendered by the app.
    public static WriteableBitmap? MenuGlyph(string name, Color color) =>
        Mask(System.IO.Path.Combine(Paths.PrototypeDirectory ?? Paths.DirectoryPath, "menu", $"{name}.png"), color);

    /// The white mask at [file] tinted [color], or null until the app has written it.
    private static WriteableBitmap? Mask(string? file, Color color)
    {
        var key = $"{file}#{color}";
        if (file is null) return null;
        if (Cache.TryGetValue(key, out var cached)) return cached;
        WriteableBitmap? result = null;
        try
        {
            if (file is not null && File.Exists(file))
            {
                using var source = new System.Drawing.Bitmap(file);
                var data = source.LockBits(new System.Drawing.Rectangle(0, 0, source.Width, source.Height),
                    System.Drawing.Imaging.ImageLockMode.ReadOnly, System.Drawing.Imaging.PixelFormat.Format32bppArgb);
                var pixels = new byte[source.Width * source.Height * 4];
                try { Marshal.Copy(data.Scan0, pixels, 0, pixels.Length); }
                finally { source.UnlockBits(data); }
                for (var i = 0; i < pixels.Length; i += 4)
                {
                    // Premultiplied BGRA in the colour, the mask's alpha times the colour's.
                    var alpha = pixels[i + 3] * color.A / 255;
                    pixels[i] = (byte)(color.B * alpha / 255);
                    pixels[i + 1] = (byte)(color.G * alpha / 255);
                    pixels[i + 2] = (byte)(color.R * alpha / 255);
                    pixels[i + 3] = (byte)alpha;
                }
                result = new WriteableBitmap(source.Width, source.Height);
                using var stream = result.PixelBuffer.AsStream();
                stream.Write(pixels, 0, pixels.Length);
                result.Invalidate();
            }
        }
        catch (Exception error) when (error is IOException or ArgumentException or UnauthorizedAccessException or ExternalException) { }
        // A missing mask is retried later; the app may still be writing it.
        if (result is not null) Cache[key] = result;
        return result;
    }
}
