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

class FlutterWindow : public Win32Window {
public:
  explicit FlutterWindow(const flutter::DartProject &project);
  virtual ~FlutterWindow();

protected:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

private:
  flutter::DartProject project_;

  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      prayer_system_channel_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      notification_taps_;
  std::unique_ptr<PrayerTaskbarBridge> prayer_taskbar_bridge_;
  std::unique_ptr<WindowsNotificationBridge> notification_bridge_;
  std::unique_ptr<HudaDiagnostics> diagnostics_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> gallery_image_saver_;
  std::unique_ptr<VideoEncoderBridge> video_encoder_;
  std::unique_ptr<VideoJobsTaskbar> video_jobs_taskbar_;
};

#endif
