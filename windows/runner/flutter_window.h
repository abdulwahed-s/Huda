#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>

#include <memory>

#include "huda_diagnostics.h"
#include "win32_window.h"
#include "prayer_taskbar_bridge.h"
#include "video_encoder.h"
#include "video_jobs_taskbar.h"
#include "windows_notification_bridge.h"

std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
RegisterGalleryChannel(flutter::BinaryMessenger* messenger, HWND owner);

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject &project);
  virtual ~FlutterWindow();

protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

private:
  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      prayer_system_channel_;
  // Toast clicks: "tapped" to Flutter, "takeTap" from it.
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      notification_taps_;
  std::unique_ptr<PrayerTaskbarBridge> prayer_taskbar_bridge_;
  std::unique_ptr<WindowsNotificationBridge> notification_bridge_;
  std::unique_ptr<HudaDiagnostics> diagnostics_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> gallery_image_saver_;
  // Video sharing: `com.aw.huda/video` (Media Foundation MP4 encoder).
  std::unique_ptr<VideoEncoderBridge> video_encoder_;
  // Video jobs: the taskbar button's progress (`com.aw.huda/video_jobs`).
  std::unique_ptr<VideoJobsTaskbar> video_jobs_taskbar_;
};

#endif // RUNNER_FLUTTER_WINDOW_H_
