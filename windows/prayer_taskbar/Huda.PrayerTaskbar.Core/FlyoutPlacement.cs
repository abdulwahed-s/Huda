namespace Huda.PrayerTaskbar.Core;

public readonly record struct PixelRect(int Left, int Top, int Right, int Bottom)
{
    public int Width => Right - Left;
    public int Height => Bottom - Top;
}

public enum TaskbarEdge { Bottom, Top, Left, Right }

/// Where the flyout opens: beside the Huda text (or the tray icon) on
/// whichever edge holds the taskbar, the way Windows' own flyouts do.
public static class FlyoutPlacement
{
    /// The edge a taskbar sits on within its monitor.
    public static TaskbarEdge Edge(PixelRect taskbar, PixelRect monitor)
    {
        if (taskbar.Width >= taskbar.Height)
            return taskbar.Top - monitor.Top < monitor.Bottom - taskbar.Bottom ? TaskbarEdge.Top : TaskbarEdge.Bottom;
        return taskbar.Left - monitor.Left < monitor.Right - taskbar.Right ? TaskbarEdge.Left : TaskbarEdge.Right;
    }

    /// The flyout's bounds: [gap] away from the anchor's taskbar side, centred
    /// on the anchor along the taskbar, kept [gap] inside the work area.
    public static PixelRect Place(PixelRect anchor, PixelRect work, TaskbarEdge edge, int width, int height, int gap)
    {
        width = Math.Min(width, Math.Max(0, work.Width - 2 * gap));
        height = Math.Min(height, Math.Max(0, work.Height - 2 * gap));
        var centerX = anchor.Left + anchor.Width / 2;
        var centerY = anchor.Top + anchor.Height / 2;
        var (x, y) = edge switch
        {
            TaskbarEdge.Top => (centerX - width / 2, anchor.Bottom + gap),
            TaskbarEdge.Left => (anchor.Right + gap, centerY - height / 2),
            TaskbarEdge.Right => (anchor.Left - gap - width, centerY - height / 2),
            _ => (centerX - width / 2, anchor.Top - gap - height),
        };
        x = Math.Clamp(x, work.Left + gap, Math.Max(work.Left + gap, work.Right - gap - width));
        y = Math.Clamp(y, work.Top + gap, Math.Max(work.Top + gap, work.Bottom - gap - height));
        return new PixelRect(x, y, x + width, y + height);
    }

    /// Which way the flyout slides in as it opens: from the taskbar.
    public static (int X, int Y) Entrance(TaskbarEdge edge, int distance) => edge switch
    {
        TaskbarEdge.Top => (0, -distance),
        TaskbarEdge.Left => (-distance, 0),
        TaskbarEdge.Right => (distance, 0),
        _ => (0, distance),
    };
}
