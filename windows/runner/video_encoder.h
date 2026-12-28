#ifndef RUNNER_VIDEO_ENCODER_H_
#define RUNNER_VIDEO_ENCODER_H_

// Video sharing encoder for Windows: `com.aw.huda/video`
// (`VideoEncoder` in Dart, lib/core/services/video/video_encoder.dart), the
// same protocol as Android (MediaCodec) and iOS/macOS (AVAssetWriter).
//
// Method channel, standard codec:
// - `isSupported` → bool.
// - `open {outputPath, width, height, fps, duration, clips: [{path, at}]}`
//   → `{id, frames}`; `frames` names the session's binary channel.
// - `finish {id}` → the output path once the MP4 is complete.
// - `cancel {id}` → null; the partial file is deleted.
//
// Each frame is one binary message on `com.aw.huda/video/frames/<id>`:
// tightly packed RGBA, width*height*4 bytes. The reply is `[0]` once the
// frame is encoded (that is the backpressure), or `[1]` + UTF-8
// `code\nmessage`.
//
// Threading: channel handlers run on the platform thread and only copy and
// queue. Each session has its own worker thread (COM MTA + Media Foundation,
// see video_encoder_media.h). Workers hand replies back through a posted
// window message, so every reply is sent on the platform thread.

#include <windows.h>
#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>

#include <cstdint>
#include <map>
#include <memory>
#include <optional>
#include <thread>
#include <vector>

class VideoEncoderBridge {
 public:
  VideoEncoderBridge(flutter::BinaryMessenger* messenger, HWND window);
  ~VideoEncoderBridge();
  VideoEncoderBridge(const VideoEncoderBridge&) = delete;
  VideoEncoderBridge& operator=(const VideoEncoderBridge&) = delete;

  // Runs replies posted by worker threads. Called from the window procedure.
  bool HandleMessage(UINT message);

 private:
  class Session;
  class Mailbox;
  using Result = std::shared_ptr<flutter::MethodResult<flutter::EncodableValue>>;

  // Runs everything worker threads have posted.
  void RunPosted();

  void IsSupported(const Result& result);
  void Open(const flutter::EncodableMap& arguments, const Result& result);
  void Finish(const flutter::EncodableMap& arguments, const Result& result);
  void Cancel(const flutter::EncodableMap& arguments, const Result& result);
  void Opened(int64_t id, Result result);
  void CloseFrames(int64_t id);
  void Reap(int64_t id);
  void Unregister(Session& session);
  std::shared_ptr<Session> Find(const flutter::EncodableMap& arguments);

  flutter::BinaryMessenger* messenger_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;

  // Platform thread only.
  std::map<int64_t, std::shared_ptr<Session>> sessions_;
  int64_t next_id_ = 1;
  std::optional<bool> supported_;
  std::vector<Result> supported_waiters_;
  bool probing_ = false;
  bool destroying_ = false;
  std::thread probe_;

  // Shared with worker threads; outlives the bridge if a worker is stuck
  // inside Media Foundation when the window closes.
  std::shared_ptr<Mailbox> mailbox_;
};

#endif  // RUNNER_VIDEO_ENCODER_H_
