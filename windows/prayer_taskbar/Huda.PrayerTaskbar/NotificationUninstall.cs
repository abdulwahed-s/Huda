using Microsoft.Win32;
using Windows.UI.Notifications;

namespace Huda.PrayerTaskbar;

internal static class NotificationUninstall
{
    private const string AppId = "awr.Huda-IslamicCompanionApp";
    private const string ActivatorKey = @"Software\Classes\CLSID\{a8c22b55-049e-422f-b30f-863694de08c8}";
    private const string AppIdKey = @"Software\Classes\AppUserModelId\" + AppId;

    public static void Run()
    {
        if (StartupRegistration.IsPackaged) return;
        var executable = Paths.HudaExecutable;
        if (RegisteredExecutable() is { } registered &&
            !registered.Equals(executable, StringComparison.OrdinalIgnoreCase) && File.Exists(registered)) return;
        try
        {
            var notifier = ToastNotificationManager.CreateToastNotifier(AppId);
            foreach (var toast in notifier.GetScheduledToastNotifications().ToArray())
            {
                try { notifier.RemoveFromSchedule(toast); }
                catch (Exception) { }
            }
            ToastNotificationManager.History.Clear(AppId);
        }
        catch (Exception) { }
        Registry.CurrentUser.DeleteSubKeyTree(ActivatorKey, throwOnMissingSubKey: false);
        Registry.CurrentUser.DeleteSubKeyTree(AppIdKey, throwOnMissingSubKey: false);
        RemoveShortcut(executable);
    }

    private static string? RegisteredExecutable()
    {
        using var server = Registry.CurrentUser.OpenSubKey(ActivatorKey + @"\LocalServer32");
        return server?.GetValue("ServerExecutable") as string;
    }

    private static void RemoveShortcut(string executable)
    {
        var shortcut = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Programs), "Huda.lnk");
        if (!File.Exists(shortcut)) return;
        try
        {
            dynamic shell = Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell")!)!;
            string target = shell.CreateShortcut(shortcut).TargetPath;
            if (target.Equals(executable, StringComparison.OrdinalIgnoreCase)) File.Delete(shortcut);
        }
        catch (Exception) { }
    }
}
