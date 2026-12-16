using Huda.PrayerTaskbar.Core;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Automation.Peers;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;

namespace Huda.PrayerTaskbar;

internal static class PresentationAssets
{
    private static readonly FontFamily SystemFont = new("Segoe UI");
    private static readonly FontFamily AmiriRegular = new(AssetUri("Assets/Fonts/Amiri-Regular.ttf") + "#Amiri");
    private static readonly FontFamily AmiriBold = new(AssetUri("Assets/Fonts/Amiri-Bold.ttf") + "#Amiri");
    private static readonly FontFamily AmiriItalic = new(AssetUri("Assets/Fonts/Amiri-Italic.ttf") + "#Amiri");
    private static readonly FontFamily SegoeVariable = new("Segoe UI Variable Text, Segoe UI");

    private static Uri AssetUri(string path)
    {
        // ms-appx:/// is the package root. Inside Huda's MSIX the companion and
        // its assets live in the prayer_taskbar subfolder, with no copies at the
        // root, so root-style paths find neither the logo nor Amiri. Unpackaged
        // runs resolve beside the executable.
        return new Uri("ms-appx:///" + (StartupRegistration.IsPackaged ? "prayer_taskbar/" : "") + path);
    }

    public static FontFamily Font(string family, bool bold = false) => family == "Amiri"
        ? bold ? AmiriBold : AmiriRegular : SystemFont;

    public static double FontSize(string family, double size) => family == "Amiri" ? size * 1.2 : size;

    /// The almanac's type: Amiri, as the app's font setting says, or Segoe UI
    /// Variable. Sizes are Amiri's; Segoe sets a little smaller for the same look.
    public static FontFamily AlmanacFont(Presentation presentation, bool bold = false, bool italic = false) =>
        presentation.FontFamily != "Amiri" ? SegoeVariable : italic && !presentation.Rtl ? AmiriItalic
            : bold ? AmiriBold : AmiriRegular;

    public static void Almanac(TextBlock block, Presentation presentation, double size, double line = 1.3,
        bool bold = false, bool italic = false)
    {
        var amiri = presentation.FontFamily == "Amiri";
        block.FontFamily = AlmanacFont(presentation, bold, italic);
        block.FontWeight = bold ? Microsoft.UI.Text.FontWeights.Bold : Microsoft.UI.Text.FontWeights.Normal;
        block.FontStyle = italic && !amiri && !presentation.Rtl ? Windows.UI.Text.FontStyle.Italic : Windows.UI.Text.FontStyle.Normal;
        block.FontSize = amiri ? size : Math.Round(size * 0.86 * 2) / 2;
        block.LineHeight = Math.Ceiling(size * line);
        block.LineStackingStrategy = LineStackingStrategy.BlockLineHeight;
    }

    public static void ApplyFont(TextBlock block, Presentation presentation, double size)
    {
        block.FontFamily = Font(presentation.FontFamily, block.FontWeight.Weight >= 600);
        block.FontSize = FontSize(presentation.FontFamily, size);
        // Amiri's generous font metrics otherwise add large gaps to compact rows.
        // Block line height preserves a consistent baseline while allowing text scaling.
        if (presentation.FontFamily == "Amiri")
        {
            block.LineHeight = Math.Ceiling(block.FontSize * 1.4);
            block.LineStackingStrategy = LineStackingStrategy.BlockLineHeight;
        }
        else
        {
            block.ClearValue(TextBlock.LineHeightProperty);
            block.ClearValue(TextBlock.LineStackingStrategyProperty);
        }
    }

    public static BitmapIcon Logo(double size)
    {
        var icon = new BitmapIcon { UriSource = AssetUri("Assets/huda-logo.png"),
            ShowAsMonochrome = true, Width = size, Height = size,
            VerticalAlignment = VerticalAlignment.Center };
        AutomationProperties.SetAccessibilityView(icon, AccessibilityView.Raw);
        return icon;
    }
}
