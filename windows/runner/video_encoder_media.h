#ifndef RUNNER_VIDEO_ENCODER_MEDIA_H_
#define RUNNER_VIDEO_ENCODER_MEDIA_H_

// Media Foundation side of the `com.aw.huda/video` channel: RGBA frames plus
// MP3/M4A clips in, H.264 (High, BT.709 limited range) + AAC-LC 128 kb/s MP4
// out. Everything here runs on one worker thread inside a
// MediaFoundationScope; nothing touches Flutter. The channel side is
// video_encoder.h.

#include <windows.h>

#include <cstdint>
#include <memory>
#include <optional>
#include <string>
#include <vector>

// Codes match `VideoEncoderError` in lib/core/services/video/video_encoder.dart.
struct VideoError {
  std::string code;
  std::string message;
};

struct VideoClipSpec {
  std::wstring path;
  double at = 0;
};

struct VideoConfig {
  std::string output_utf8;  // Returned to Dart unchanged.
  std::wstring output;      // Wide, with backslashes.
  int width = 0;
  int height = 0;
  int fps = 0;
  double duration = 0;
  std::vector<VideoClipSpec> clips;

  // Frame i is shown at i / fps; frames at or after [duration] are dropped.
  // Same rounding as the Dart side and the Apple and Android encoders.
  int64_t FrameLimit() const;
};

// COM (multithreaded apartment) and MFStartup for the calling thread, paired
// with MFShutdown and CoUninitialize on destruction. [error] is set (code
// `unsupported`) when Media Foundation is missing (Windows N without the
// Media Feature Pack), won't start, or has no H.264 or AAC encoder.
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

// One MP4 file. Not thread-safe: the session thread owns it.
class Mp4Writer {
 public:
  explicit Mp4Writer(VideoConfig config);
  ~Mp4Writer();
  Mp4Writer(const Mp4Writer&) = delete;
  Mp4Writer& operator=(const Mp4Writer&) = delete;

  // Probes the clips, creates the file and the encoders (hardware first,
  // then software). On failure nothing is left on disk.
  std::optional<VideoError> Open();

  // [rgba] is width*height*4 bytes; [index] counts up from 0 with no gaps.
  std::optional<VideoError> WriteFrame(const uint8_t* rgba, int64_t index);

  // Writes the rest of the sound track and finalises the file.
  std::optional<VideoError> Finish();

  // Stops everything and deletes the file, finished or not. Idempotent.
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
  bool created_ = false;   // Open got past the probes; the path is ours.
  bool hardware_ = false;
  bool tagged_ = true;     // BT.709 tags on the video types.
  bool finished_ = false;
  int64_t frames_written_ = 0;
};

#endif  // RUNNER_VIDEO_ENCODER_MEDIA_H_
