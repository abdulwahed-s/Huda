using System.Diagnostics;
using System.Reflection;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace Huda.PrayerTray.Core.Diagnostics;

public sealed class CompanionCrashWriter
{
    internal const int MaxRecordBytes = 64 * 1024;
    private const int MaxNonFatalReports = 8;
    private static readonly TimeSpan WriteBudget = TimeSpan.FromMilliseconds(150);
    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.SnakeCaseLower,
        DefaultIgnoreCondition = JsonIgnoreCondition.WhenWritingNull,
    };

    private readonly ProcessIdentity _identity;
    private readonly object _trayRunGate = new();
    private int _fatalStarted;
    private int _nonFatalInProgress;
    private int _nonFatalReports;
    private int _sequence;
    private TrayRun? _trayRun;

    public CompanionCrashWriter(string directory, string executable, Assembly companion)
    {
        DirectoryPath = directory;
        var version = companion.GetName().Version;
        long? startedMs = null;
        try
        {
            using var process = Process.GetCurrentProcess();
            startedMs = new DateTimeOffset(process.StartTime.ToUniversalTime()).ToUnixTimeMilliseconds();
        }
        catch { /* Process identity is still useful if the start time is unavailable. */ }
        // The companion version comes from its own assembly. The fourth assembly version
        // component defaults to zero, and isn't a Flutter release build number.
        _identity = new ProcessIdentity(executable, Environment.ProcessId, startedMs,
            version?.ToString(3));
    }

    internal string DirectoryPath { get; }

    public void Install()
    {
        AppDomain.CurrentDomain.UnhandledException += (_, args) =>
            Capture(args.ExceptionObject as Exception, "app_domain", args.IsTerminating);
        TaskScheduler.UnobservedTaskException += (_, args) =>
        {
            args.SetObserved();
            Capture(args.Exception, "unobserved_task", fatal: false, wait: false);
        };
    }

    public async Task BeginTrayRunAsync(Task disconnected, CancellationToken shutdown)
    {
        bool OwnsTray() => !disconnected.IsCompleted && !shutdown.IsCancellationRequested &&
            Volatile.Read(ref _fatalStarted) == 0;

        while (OwnsTray())
        {
            bool leaseBusy;
            lock (_trayRunGate)
            {
                if (_trayRun is not null || !OwnsTray()) return;
                _trayRun = TrayRun.Start(this, OwnsTray, out leaseBusy);
            }
            if (!leaseBusy) return;
            await Task.WhenAny(disconnected, Task.Delay(TimeSpan.FromMilliseconds(100), shutdown))
                .ConfigureAwait(false);
        }
    }

    public void CompleteTrayRun()
    {
        lock (_trayRunGate) _trayRun?.Complete();
    }

    private bool CommitTrayCrash(CrashRecord record)
    {
        lock (_trayRunGate) return _trayRun?.CommitCrash(record) == true;
    }

    public void Capture(Exception? error, string source, bool fatal, bool wait = true)
    {
        if (error is null) return;
        if (!fatal && Interlocked.Increment(ref _nonFatalReports) > MaxNonFatalReports) return;
        ref var captureGate = ref (fatal ? ref _fatalStarted : ref _nonFatalInProgress);
        if (Interlocked.Exchange(ref captureGate, 1) != 0) return;
        try
        {
            var timestamp = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
            void Write()
            {
                try
                {
                    var record = NewRecord("dotnet", source, fatal, timestamp);
                    var rules = new HashSet<string>();
                    var truncated = false;
                    var details = Describe(error, 64, rules, ref truncated);
                    List<ExceptionDetails> inner = [];
                    var cause = error.InnerException;
                    for (; cause is not null && inner.Count < 5; cause = cause.InnerException)
                        inner.Add(Describe(cause, 12, rules, ref truncated));
                    record = record with
                    {
                        Exception = details with { Inner = inner },
                        Scrubbed = rules.Order(StringComparer.Ordinal).ToArray(),
                        Truncated = truncated || cause is not null ? true : null,
                    };
                    if (!fatal || !CommitTrayCrash(record))
                        WriteInbox(record, $"dotnet-{record.Pid}-{timestamp}-{Interlocked.Increment(ref _sequence)}.json");
                }
                catch { /* Never re-enter diagnostics with its own failure. */ }
                finally
                {
                    if (!fatal) Interlocked.Exchange(ref _nonFatalInProgress, 0);
                }
            }

            // Terminal capture has its own thread so a blocked pool cannot hold up
            // the write. Joining it never delays the CLR handler past the deadline.
            if (fatal)
            {
                var worker = new Thread(Write) { IsBackground = true, Name = "Huda fatal diagnostics" };
                worker.UnsafeStart();
                if (wait) worker.Join(WriteBudget);
            }
            else
            {
                var task = Task.Run(Write);
                // TaskScheduler's finalizer callback doesn't wait for disk.
                if (wait) task.Wait(WriteBudget);
            }
        }
        catch { if (!fatal) Interlocked.Exchange(ref _nonFatalInProgress, 0); }
    }

    private static ExceptionDetails Describe(Exception error, int maxFrames, HashSet<string> rules, ref bool truncated)
    {
        string? message = null;
        string? stack = null;
        try { message = error.Message; } catch { }
        try { stack = error.StackTrace; } catch { }
        return new ExceptionDetails(
            CrashText.ManagedSymbol(error.GetType().FullName) ?? "System.Exception",
            CrashText.Message(message, rules, ref truncated),
            CrashText.Stack(stack, maxFrames, ref truncated));
    }

    internal CrashRecord NewRecord(string type, string source, bool fatal, long timestamp) =>
        new(type, source, fatal, _identity.Executable, _identity.Pid, _identity.StartedMs, timestamp, _identity.Version);

    internal void WriteInbox(CrashRecord record, string name)
    {
        var inbox = Path.Combine(DirectoryPath, "inbox");
        Directory.CreateDirectory(inbox);
        WriteAtomic(Path.Combine(inbox, name), record, replace: false);
    }

    internal void WriteAtomic(string path, CrashRecord record, bool replace)
    {
        var bytes = JsonSerializer.SerializeToUtf8Bytes(record, JsonOptions);
        if (bytes.Length > MaxRecordBytes)
        {
            var details = record.Exception;
            if (details is null) throw new InvalidDataException("Oversized diagnostics record.");
            bytes = JsonSerializer.SerializeToUtf8Bytes(record with
            {
                Truncated = true,
                Exception = details with
                {
                    Stack = null,
                    Inner = details.Inner?.Select(cause => cause with { Stack = null }).ToArray(),
                },
            }, JsonOptions);
            if (bytes.Length > MaxRecordBytes) throw new InvalidDataException("Oversized diagnostics record.");
        }
        // Temp files stay outside the inbox. The final rename is on the same filesystem.
        var temporary = Path.Combine(DirectoryPath, $"dotnet-{Guid.NewGuid():N}.tmp");
        try
        {
            var options = new FileStreamOptions
            {
                Mode = FileMode.CreateNew,
                Access = FileAccess.Write,
                Share = FileShare.None,
            };
            if (!OperatingSystem.IsWindows())
                options.UnixCreateMode = UnixFileMode.UserRead | UnixFileMode.UserWrite;
            using (var file = new FileStream(temporary, options))
            {
                file.Write(bytes);
                file.Flush(flushToDisk: true);
            }
            File.Move(temporary, path, replace);
        }
        finally
        {
            try { File.Delete(temporary); } catch { }
        }
    }

    internal static CrashRecord? ReadMarker(string path)
    {
        try
        {
            using var file = File.OpenRead(path);
            return file.Length <= MaxRecordBytes ? JsonSerializer.Deserialize<CrashRecord>(file, JsonOptions) : null;
        }
        catch (FileNotFoundException) { return null; }
        catch (JsonException) { return null; }
    }

    private sealed record ProcessIdentity(string Executable, int Pid, long? StartedMs, string? Version);

    internal sealed record CrashRecord(string RecordType, string Source, bool Fatal, string Process, int Pid,
        long? StartedMs, long TimestampMs, string? Version)
    {
        public ExceptionDetails? Exception { get; init; }
        public IReadOnlyList<string>? Scrubbed { get; init; }
        public bool? Truncated { get; init; }
        public int? RestartCount { get; init; }
        public Guid? MarkerId { get; init; }
    }

    internal sealed record ExceptionDetails(string Type, string? Message, string? Stack)
    {
        public IReadOnlyList<ExceptionDetails>? Inner { get; init; }
    }
}
