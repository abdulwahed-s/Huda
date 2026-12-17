# Third-party notices: Huda Windows prayer companion

This file covers the Windows prayer companion (`Huda.PrayerTaskbar.exe`) that
ships beside Huda in `prayer_taskbar/`. Full license texts are in the
`Licenses/` folder next to this file. It does not cover the Huda app's own
Flutter and Dart dependencies.

## Components with license texts in `Licenses/`

| Component | Version | License | Text |
| --- | --- | --- | --- |
| NodaTime (Jon Skeet) | 3.3.5 | Apache-2.0 | `Licenses/NodaTime-3.3.5/LICENSE.txt` |
| H.NotifyIcon, H.NotifyIcon.WinUI, H.GeneratedIcons.System.Drawing (havendv) | 2.4.1 | MIT | `Licenses/H.NotifyIcon-2.4.1/LICENSE.md` |
| Amiri font, `Amiri-Regular.ttf`, `Amiri-Bold.ttf` and `Amiri-Italic.ttf` (The Amiri Project Authors) | as bundled in `assets/fonts` | SIL Open Font License 1.1 | `Licenses/Amiri/OFL.txt` |
| hijri_plus Umm al-Qura month data, embedded as `ramadan.json` | 0.1.0 | MIT, with a notice for data derived from the `hijri` package | `Licenses/hijri_plus-0.1.0/LICENSE`, `Licenses/hijri_plus-0.1.0/NOTICE` |

## Components whose license files come from the package

`publish.ps1` copies each NuGet package's own license and notice files into
`Licenses/nuget/<package>-<version>/` when the companion is published. These
packages declare a license file in their `.nuspec`:

- Microsoft.WindowsAppSDK and its components (Base, Foundation, WinUI,
  InteractiveExperiences, Runtime, DWrite, AI, ML, Search, Widgets)
- Microsoft.Windows.AI.MachineLearning (includes `ThirdPartyNotices.txt`)
- Microsoft.Web.WebView2 (`LICENSE.txt`, `NOTICE.txt`)
- Microsoft.Win32.SystemEvents, System.Drawing.Common and
  System.Numerics.Tensors (MIT, with `THIRD-PARTY-NOTICES.TXT`)
- PrayerTimePlus 0.3.0 (MIT, `LICENSE`)

Microsoft.Windows.SDK.BuildTools and Microsoft.Windows.SDK.BuildTools.MSIX are
build-time tools and are not part of the companion's runtime files.

## Not verified

- **Default adhan recording.** `Assets/Adhan/v1/huda-default/full.mp3` is
  recorded in `Assets/Adhan/catalog.json` only by file hash. The repository does
  not name the reciter, the recording or its license. Its provenance and
  redistribution rights must be confirmed by the project owner.
- **Huda logo and app icon** (`huda-logo.png`, `app_icon.ico`). They are
  treated as Huda's own artwork; the repository holds no record to check this.
- **Copyright holders of the Microsoft packages** are as stated in the license
  files each package ships, not re-checked here.
