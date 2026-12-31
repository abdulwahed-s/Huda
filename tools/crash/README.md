# Huda crash reporting CLI

Run the CLI locally with Python 3.9 or newer. The inspection and triage commands use the service-role `public.crash_*` RPCs.

Supply `HUDA_SUPABASE_URL` as your project origin and `HUDA_SUPABASE_SERVICE_KEY` through your local secret manager or a private shell session. For example, in Bash:

```bash
export HUDA_SUPABASE_URL=https://your-project.supabase.co
read -rs HUDA_SUPABASE_SERVICE_KEY
export HUDA_SUPABASE_SERVICE_KEY
```

The CLI reads environment variables. Your shell can load a private, git-ignored `.env*` file if you use one. Reports and feedback can contain private data. Keep command output in a private workspace and run the digest locally.

## Inspect and triage

```bash
python3 tools/crash/crash.py list --since 7d --severity fatal,ui --platform android --status open --tag network
python3 tools/crash/crash.py show 123
python3 tools/crash/crash.py show 11111111-1111-4111-8111-111111111111
python3 tools/crash/crash.py health --build 57 --platform android --channel gplay
python3 tools/crash/crash.py digest --since last
python3 tools/crash/crash.py resolve 123 --in 58 --notes "Fixed in the release build"
python3 tools/crash/crash.py ignore 124
python3 tools/crash/crash.py merge 124 123
python3 tools/crash/crash.py forget-feedback 11111111-1111-4111-8111-111111111111
```

- `list` defaults to active issues from the past seven days. Explicit severity names select exact levels. The date and exact severity filters run on the up-to-500 rows returned by the server.
- `show` prints a Markdown reproduction sheet. The device, OS, channel and locale distribution uses the returned sample of up to 50 events. Open the report by event UUID to inspect a specific stored payload. If a captured or stored native stack is malformed, the sheet identifies the skipped stack and shows the available event details.
- `health` reports 1-, 7- or 30-day rates for each platform and channel. The default is seven days. Percentage-point changes compare each build with the previous observed build in that group. It also displays the server's failure and staleness flags, ingest counters, pause status, and the scoped client pipeline counters.
- The client pipeline section in `health` and `show` reports queued, dropped, evicted, expired, send and parse counters from the retained heartbeat rows. It sums stored heartbeat snapshots for each build/platform/channel and displays the most recent recorded successful send. An empty scope means there is no retained client-counter data for it. The projection returns up to 100 groups and includes no install or event IDs.
- `digest --since last` uses the last successful digest start time or the preceding 24 hours on first use. It records the cursor in `~/.cache/huda-crash/last-digest` (`HUDA_CRASH_STATE_DIR` overrides the directory). An explicit duration or timestamp reruns that range. The digest includes newly discovered symbolic regressions, uses the server's spike threshold, and flags build-over-build drops greater than 0.5 percentage points over the seven-day health window.
- `merge FROM INTO` previews the target and asks for confirmation. `forget-feedback` accepts an event UUID or email address and asks for confirmation before deleting matching notes.

## Symbolicate native frames

Install or locate `gh` for GitHub Release assets, Xcode tools (`atos`, `dwarfdump`, `otool`) for Apple frames, and `llvm-symbolizer` plus `llvm-readelf` for ELF and Windows frames. Put the tools on PATH, set `ANDROID_SDK_ROOT` for NDK discovery, or set `HUDA_LLVM_SYMBOLIZER` and `HUDA_LLVM_READELF` to the full tool paths. GNU `readelf` is also supported.

```bash
python3 tools/crash/crash.py symbolicate 11111111-1111-4111-8111-111111111111
python3 tools/crash/crash.py symbolicate --pending
python3 tools/crash/crash.py symbolicate --pending --write
python3 tools/crash/crash.py symbolicate \
  --event tools/crash/fixtures/android/envelopes/native_crash.json \
  --symbols-dir /path/to/local/symbols
```

By default, the command previews symbolication. `--write` prompts before changing any event or merging any issue. The preview includes issues already assigned the same symbolic fingerprint. The server locks the event and the merge. It compares the stored symbolication document, approved event issue, target and exact matching membership before each write. The CLI processes the oldest approved issue first and updates the expected membership only after its own successful writes. If another operation changes the event’s stored frames or merge membership, the server refuses the affected write and the CLI stops writes in that group. Rerun the preview before retrying. A merged occurrence at or beyond a resolved issue's fixed build marks that issue regressed. Ignored issues retain their status.

Conflicting fingerprints within an issue, catch-all issues and incomplete crashing-thread identities receive frames without automatic grouping. The batch skips malformed event rows and reports them. Writes cover events with at least one newly matched frame. Derived names and locations come from an exact match or a stored symbol that still identifies the same captured frame. Apple NSException grouping uses the exception class and frames across capture modes. To retry a partially symbolicated event after obtaining additional files, pass its event UUID directly.

The Phase 6 migration addendum supplies pending queue and merge-preview reads, checked writes, scoped health counters and digest discovery of late symbolic regressions. The owner applies it through the migration approval flow before running those commands against production. For example, if a preview shows issue #9 merging into #7, the write for #9 requires #7 to be the effective oldest target and compares the approved matching issue IDs under the merge lock. A matching issue #4 that appears after confirmation forces a fresh review.

Symbol lookup verifies the ELF build ID, Apple UUID or PE/PDB GUID and age. The event's release version is available for triage. Cached manifests and verified release archives live in `~/.cache/huda-symbols/` (`HUDA_SYMBOL_CACHE` or `--cache-dir` override it). Runtime commands can fetch public release manifests and the assets needed for a match. For Flutter engine frames they use the matched engine ID and architecture in the manifest. An offline envelope can be inspected without any Supabase credentials. Use `--offline` to keep all symbol lookup on disk or `--online` to enable public downloads for a local envelope. Supply `--symbols-dir` more than once to mix build outputs, unpacked symbols and directories containing a manifest with sibling ZIPs.

Apple lookup uses the dSYM slice matching the UUID and adds the captured text-relative offset to its preferred `__TEXT` address. Windows native symbolication needs the matching PE and PDB together, with the PDB bearing the CodeView filename. Portable PDBs are archived for .NET analysis. Existing managed crash frames generally already have method names.

## Release and dry-run artifacts

The platform build jobs upload their own ZIP and manifest fragment. A tag release collects them in a separate `symbols-v<version>` prerelease (up to 5.2.1 they were attached to the app release) as `Huda-<version>-{android-symbols,ios-dSYMs,macos-dSYMs,windows-symbols,linux-symbols}.zip` and `Huda-<version>-symbols-manifest.json`. Apple Flutter engine dSYMs come from Flutter's engine archives. Missing symbols are reported in the build job. Android compares the merged native build IDs to the actual APK or AAB and treats an explicitly mismatched ID as a build failure.

For a manual `dry_run`, download the job artifacts and run the same merge command from the checkout built by that run:

```bash
gh run download "$RUN_ID" --dir build/crash-symbols/download \
  --name android-native-symbols --name ios-dsyms --name macos-dsyms \
  --name windows-symbols --name linux-symbols
python3 tools/crash/archive_symbols.py merge \
  build/crash-symbols/download build/crash-symbols/release "$VERSION"
```

Set `VERSION` to the desired asset version without the `v` prefix. The merged manifest records the build and version from that checkout. Flutter SDK metadata comes from the build runners using the Actions Flutter installation. The Snap's own binary identifiers come from the extracted snap.

## OS limits

| Platform or condition | Available evidence |
| --- | --- |
| Android 7–10 | JVM reports and the unclean-exit heuristic. Google Play builds also have Play Vitals. `ApplicationExitInfo` requires Android 11. |
| Android 11 | Native crashes can have signal, process importance and session breadcrumbs. Tombstone stacks require Android 12. |
| Android exit history and direct boot | The system keeps a small exit history (AOSP defaults to 16). Opportunistic drains recover records when possible. Before unlock the JVM record uses device-protected storage. Exit traces become accessible after unlock. |
| Android OEM task killers | `SIGNALED` and `USER_STOPPED` contribute to heartbeat exit counts. |
| The app is never reopened | A background flush may send already queued data. Native callbacks or exit records that need the next launch can remain on the device. |
| iOS and macOS MetricKit | Diagnostic reports arrive on a later launch and can depend on **Share with App Developers**. Compare crashed sessions with MetricKit payload counts and Xcode Organizer. Reported times are a window. Attribution can use a PID where available (iOS 17+) or captured process state. |
| iOS simulator and macOS 11 | The simulator has no MetricKit diagnostics. macOS diagnostics require macOS 12. Dart-level recording and the unclean-exit heuristic remain available. |
| Apple jetsam | The unclean-foreground-exit heuristic records suspected OOMs. `MXAppExitMetric` supplies aggregate counts. |
| Windows fast-fail, heap corruption and disabled WER | Fast-fail and heap corruption bypass in-process filters. Event 1000 can provide a code, module and offset. If WER is disabled by policy, the SEH filter is the remaining source. |
| Windows Dart AOT | The Dart ELF loader can put frames outside PE modules. The collector may supply an allocation base and RVA. Those frames stay raw when the record lacks the exact `app.so` build ID. WER module versions likewise cannot identify exact symbols. |
| Linux strict snap | The app cannot read the system journal, coredumpctl or apport. The exit monitor records fatal signals and its confirmed signal handler can provide frames. Secondary-thread stack overflow can leave only the signal. |
| Linux SIGKILL and Flutter engine | OOM killers and `kill -9` are indistinguishable to the monitor, which records `abnormal_exit` with `sigkill`. The shipped Linux release engine has no public debug symbols, so its frames can remain at module plus offset. |
| iOS extensions and the GNOME Shell extension | Widgets, shield processes and the GNOME Shell extension run outside the app process. |

Unit tests use a local HTTP stub:

```bash
python3 -m unittest discover -s tools/crash/tests -v
```
