#ifndef RUNNER_VIDEO_JOBS_TASKBAR_H_
#define RUNNER_VIDEO_JOBS_TASKBAR_H_

#include <windows.h>
#include <shobjidl.h>
#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>

#include <memory>
#include <string>

class VideoJobsTaskbar {
 public:
  VideoJobsTaskbar(flutter::BinaryMessenger* messenger, HWND window);
  ~VideoJobsTaskbar();
  VideoJobsTaskbar(const VideoJobsTaskbar&) = delete;
  VideoJobsTaskbar& operator=(const VideoJobsTaskbar&) = delete;

  void HandleMessage(UINT message, WPARAM wparam);

 private:
  using Value = flutter::EncodableValue;

  void Surface(const flutter::EncodableMap& arguments);
  void Clear();
  void Show(TBPFLAG state, ULONGLONG value);
  void Apply();
  void Release();
  ITaskbarList3* List();

  HWND window_;
  std::unique_ptr<flutter::MethodChannel<Value>> channel_;
  ITaskbarList3* list_ = nullptr;
  bool list_failed_ = false;
  UINT button_created_ = 0;
  TBPFLAG state_ = TBPF_NOPROGRESS;
  ULONGLONG value_ = 0;
  bool error_ = false;
};

#endif
