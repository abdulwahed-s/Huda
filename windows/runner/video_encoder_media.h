#ifndef RUNNER_VIDEO_ENCODER_MEDIA_H_
#define RUNNER_VIDEO_ENCODER_MEDIA_H_

#include <windows.h>

#include <cstdint>
#include <memory>
#include <optional>
#include <string>
#include <vector>

struct VideoError {
  std::string code;
  std::string message;
};

struct VideoClipSpec {
  std::wstring path;
  double at = 0;
};

struct VideoConfig {
  std::string output_utf8;
  std::wstring output;
  int width = 0;
  int height = 0;
  int fps = 0;
  double duration = 0;
  std::vector<VideoClipSpec> clips;

  int64_t FrameLimit() const;
};

class MediaFoundationScope {
 public:
  MediaFoundationScope();
  ~MediaFoundationScope();
  MediaFoundationScope(const MediaFoundationScope&) = delete;
  MediaFoundationScope& operator=(const MediaFoundationScope&) = delete;

  const std::optional<VideoError>& error() const { return error_; }

 private:
  bool com_ = false;
  bool media_foundation_ = false;
  std::optional<VideoError> error_;
};

class AudioTimeline;

class Mp4Writer {
 public:
  explicit Mp4Writer(VideoConfig config);
  ~Mp4Writer();
  Mp4Writer(const Mp4Writer&) = delete;
  Mp4Writer& operator=(const Mp4Writer&) = delete;

  std::optional<VideoError> Open();

  std::optional<VideoError> WriteFrame(const uint8_t* rgba, int64_t index);

  std::optional<VideoError> Finish();

  void Abort();

 private:
  struct Streams;
  std::optional<VideoError> OpenWriter(bool hardware, bool tagged);
  std::optional<VideoError> WriteFrameOnce(const uint8_t* rgba, int64_t index);
  std::optional<VideoError> PumpAudio(double until_seconds);
  void Release();

  const VideoConfig config_;
  std::unique_ptr<Streams> streams_;
  std::unique_ptr<AudioTimeline> audio_;
  std::vector<int16_t> audio_chunk_;
  bool created_ = false;
  bool hardware_ = false;
  bool tagged_ = true;
  bool finished_ = false;
  int64_t frames_written_ = 0;
};

#endif
