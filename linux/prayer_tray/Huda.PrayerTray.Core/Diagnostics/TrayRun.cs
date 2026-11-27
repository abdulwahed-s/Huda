namespace Huda.PrayerTray.Core.Diagnostics;

// The D-Bus owner alone starts a run. The separate file lease also protects
// the marker if a replacement claims the bus while the old process unwinds.
internal sealed class TrayRun(CompanionCrashWriter writer, FileStream lease, string path, Guid markerId)
{
    private int _finished;

    internal static TrayRun? Start(CompanionCrashWriter writer, Func<bool> ownsTray, out bool leaseBusy)
    {
        leaseBusy = false;
        FileStream? lease = null;
        try
        {
            var directory = writer.DirectoryPath;
            Directory.CreateDirectory(directory);
            try
            {
                lease = new FileStream(Path.Combine(directory, "prayer-tray-running.lock"),
                    FileMode.OpenOrCreate, FileAccess.ReadWrite, FileShare.None);
            }
            catch (IOException error) when (IsLeaseBusy(error))
            {
                leaseBusy = true;
                return null;
            }
            if (!ownsTray()) return null;
            var path = Path.Combine(directory, "prayer-tray-running.json");
            var previous = CompanionCrashWriter.ReadMarker(path);
            var restartCount = 0;
            var now = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
            if (previous is { Process: "huda-prayer-tray", Pid: > 0, TimestampMs: > 0, MarkerId: not null })
            {
                restartCount = Math.Clamp(previous.RestartCount ?? 0, 0, int.MaxValue - 1) + 1;
                if (previous.RecordType == "tray_running")
                {
                    // Stage the summary outside the inbox before publishing. If a
                    // restart interrupts publication, its timestamp and id survive.
                    previous = previous with
                    {
                        RecordType = "abnormal_exit", Source = "tray_restart", TimestampMs = now,
                        RestartCount = restartCount,
                    };
                    writer.WriteAtomic(path, previous, replace: true);
                }
                if (previous.RecordType == "abnormal_exit" || previous is { RecordType: "dotnet", Fatal: true })
                    PublishMarker(writer, path, previous);
            }

            if (!ownsTray()) return null;
            var run = new TrayRun(writer, lease, path, Guid.NewGuid());
            var marker = writer.NewRecord("tray_running", "tray_running", fatal: false, now) with
            {
                MarkerId = run.MarkerId,
                RestartCount = restartCount,
            };
            writer.WriteAtomic(path, marker, replace: true);
            lease = null;
            return run;
        }
        catch { return null; }
        finally
        {
            try { lease?.Dispose(); } catch { }
        }
    }

    // .NET exposes the Unix EWOULDBLOCK errno directly for a FileShare.None conflict.
    // Windows tests use its HRESULT_FROM_WIN32(ERROR_SHARING_VIOLATION) equivalent.
    private static bool IsLeaseBusy(IOException error) =>
        (OperatingSystem.IsLinux() && error.HResult == 11) ||
        (OperatingSystem.IsMacOS() && error.HResult == 35) ||
        (OperatingSystem.IsWindows() && (uint)error.HResult == 0x80070020);

    private Guid MarkerId { get; } = markerId;

    internal bool CommitCrash(CompanionCrashWriter.CrashRecord crash)
    {
        if (Interlocked.Exchange(ref _finished, 1) != 0) return false;
        try
        {
            crash = crash with { MarkerId = MarkerId };
            writer.WriteAtomic(path, crash, replace: true);
            // This is an atomic move of the marker itself. Once the inbox file is
            // visible the marker is gone, even if Dart acknowledges it immediately.
            PublishMarker(writer, path, crash);
            return true;
        }
        finally
        {
            try { lease.Dispose(); } catch { }
        }
    }

    internal void Complete()
    {
        if (Interlocked.Exchange(ref _finished, 1) != 0) return;
        try { File.Delete(path); } catch { }
        finally
        {
            try { lease.Dispose(); } catch { }
        }
    }

    private static void PublishMarker(CompanionCrashWriter writer, string path, CompanionCrashWriter.CrashRecord record)
    {
        var inbox = Path.Combine(writer.DirectoryPath, "inbox");
        Directory.CreateDirectory(inbox);
        File.Move(path, Path.Combine(inbox, $"dotnet-{record.Pid}-{record.TimestampMs}-{record.MarkerId:N}.json"),
            overwrite: true);
    }
}
