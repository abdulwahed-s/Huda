#ifndef RUNNER_VIDEO_ENCODER_H_
#define RUNNER_VIDEO_ENCODER_H_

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

  bool HandleMessage(UINT message);

 private:
  class Session;
  class Mailbox;
  using Result = std::shared_ptr<flutter::MethodResult<flutter::EncodableValue>>;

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

  std::map<int64_t, std::shared_ptr<Session>> sessions_;
  int64_t next_id_ = 1;
  std::optional<bool> supported_;
  std::vector<Result> supported_waiters_;
  bool probing_ = false;
  bool destroying_ = false;
  std::thread probe_;

  std::shared_ptr<Mailbox> mailbox_;
};

#endif
