#ifndef RUNNER_VIDEO_JOBS_TASKBAR_H_
#define RUNNER_VIDEO_JOBS_TASKBAR_H_

// Video render jobs on Windows (phase 4c): Huda's taskbar button carries the
// job's progress (ITaskbarList3), the Windows half of `com.aw.huda/video_jobs`
// (`VideoBackground` in Dart, lib/core/services/video/video_background.dart).
//
// - `begin {job, ...}` → true: a job starts (clears an earlier error).
// - `surface {job, stage, progress, ...}` → null: the button's bar. Making:
//   normal (green) at the progress; waiting or preparing: indeterminate;
//   paused: paused (yellow); failed: error (red) until Huda's window is
//   activated or the next job begins; done or cancelled: no bar.
// - `end {job}` → null: the queue is empty (no bar unless an error shows).
// - The other methods the Dart side may call (`update`, `dismiss`,
//   `dismissSurface`, `backgroundTask`, `pendingOpen`, `liveActivity`) answer
//   null/false; notifications go through the toast worker in Dart.
//
// Everything runs on the platform thread (the channel's and the window's),
// where COM is apartment-initialised by main.cpp.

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

  // The window was activated: an error bar has been seen. Explorer made a new
  // taskbar button (it restarted): the bar is drawn again. Never consumes.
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
  // Sent by Explorer when a button is created, also after it restarts.
  UINT button_created_ = 0;
  // What the button shows now, to draw it again on a new button.
  TBPFLAG state_ = TBPF_NOPROGRESS;
  ULONGLONG value_ = 0;
  bool error_ = false;
};

#endif  // RUNNER_VIDEO_JOBS_TASKBAR_H_
