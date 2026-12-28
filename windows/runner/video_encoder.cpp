#include "video_encoder.h"

#include <flutter/standard_method_codec.h>

#include <atomic>
#include <chrono>
#include <climits>
#include <cmath>
#include <condition_variable>
#include <deque>
#include <functional>
#include <mutex>
#include <string>
#include <system_error>
#include <utility>

#include "video_encoder_media.h"

namespace {

constexpr char kChannel[] = "com.aw.huda/video";
constexpr char kFramesPrefix[] = "com.aw.huda/video/frames/";
// WM_APP + 0x61…0x67 are taken by the other runner bridges.
constexpr UINT kPostedMessage = WM_APP + 0x68;
// Enough for 8K portrait; the app sends 1080×1920 or 720×1280.
constexpr int64_t kMaxSide = 8192;

using flutter::EncodableList;
using flutter::EncodableMap;
using flutter::EncodableValue;

const EncodableValue* Field(const EncodableMap& map, const char* key) {
  const auto found = map.find(EncodableValue(key));
  return found == map.end() ? nullptr : &found->second;
}

std::optional<int64_t> Integer(const EncodableValue* value) {
  if (value == nullptr) return std::nullopt;
  if (const auto* small = std::get_if<int32_t>(value)) return *small;
  if (const auto* large = std::get_if<int64_t>(value)) return *large;
  return std::nullopt;
}

std::optional<double> Number(const EncodableValue* value) {
  if (value == nullptr) return std::nullopt;
  if (const auto* real = std::get_if<double>(value)) return *real;
  if (const auto whole = Integer(value)) return static_cast<double>(*whole);
  return std::nullopt;
}

const std::string* Text(const EncodableValue* value) {
  return value == nullptr ? nullptr : std::get_if<std::string>(value);
}

// UTF-8 from Dart → a wide Windows path with backslashes.
std::optional<std::wstring> WidePath(const std::string& utf8) {
  if (utf8.empty() || utf8.size() > static_cast<size_t>(INT_MAX)) return std::nullopt;
  const int length = static_cast<int>(utf8.size());
  const int size =
      MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, utf8.data(), length, nullptr, 0);
  if (size <= 0) return std::nullopt;
  std::wstring wide(static_cast<size_t>(size), L'\0');
  if (MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, utf8.data(), length, wide.data(),
                          size) != size) {
    return std::nullopt;
  }
  if (wide.find(L'\0') != std::wstring::npos) return std::nullopt;
  for (auto& character : wide) {
    if (character == L'/') character = L'\\';
  }
  return wide;
}

VideoError Invalid(const std::string& what) {
  return VideoError{"invalid_argument", "Bad or missing " + what + "."};
}

std::optional<VideoConfig> ParseConfig(const EncodableMap& arguments, VideoError& problem) {
  VideoConfig config;
  const std::string* output = Text(Field(arguments, "outputPath"));
  std::optional<std::wstring> output_wide;
  if (output != nullptr) output_wide = WidePath(*output);
  if (!output_wide) {
    problem = Invalid("outputPath");
    return std::nullopt;
  }
  const auto width = Integer(Field(arguments, "width"));
  const auto height = Integer(Field(arguments, "height"));
  if (!width || !height || *width <= 0 || *height <= 0 || *width % 2 != 0 ||
      *height % 2 != 0 || *width > kMaxSide || *height > kMaxSide) {
    problem = VideoError{"invalid_argument",
                         "Size must be positive and even: " +
                             std::to_string(width.value_or(0)) + "x" +
                             std::to_string(height.value_or(0)) + "."};
    return std::nullopt;
  }
  const auto fps = Integer(Field(arguments, "fps"));
  if (!fps || *fps <= 0 || *fps > 120) {
    problem = Invalid("fps");
    return std::nullopt;
  }
  const auto duration = Number(Field(arguments, "duration"));
  // A day is far beyond any surah; it keeps the time arithmetic small.
  if (!duration || !std::isfinite(*duration) || !(*duration > 0) || *duration > 86400) {
    problem = Invalid("duration");
    return std::nullopt;
  }
  const EncodableValue* clips = Field(arguments, "clips");
  if (clips != nullptr && !std::holds_alternative<std::monostate>(*clips)) {
    const auto* list = std::get_if<EncodableList>(clips);
    if (list == nullptr) {
      problem = Invalid("clips");
      return std::nullopt;
    }
    for (const auto& item : *list) {
      const auto* clip = std::get_if<EncodableMap>(&item);
      const std::string* path = clip == nullptr ? nullptr : Text(Field(*clip, "path"));
      const auto at = clip == nullptr ? std::nullopt : Number(Field(*clip, "at"));
      std::optional<std::wstring> wide;
      if (path != nullptr) wide = WidePath(*path);
      if (!wide || !at || !std::isfinite(*at) || !(*at >= 0)) {
        problem = Invalid("clip");
        return std::nullopt;
      }
      config.clips.push_back(VideoClipSpec{std::move(*wide), *at});
    }
  }
  config.output_utf8 = *output;
  config.output = std::move(*output_wide);
  config.width = static_cast<int>(*width);
  config.height = static_cast<int>(*height);
  config.fps = static_cast<int>(*fps);
  config.duration = *duration;
  return config;
}

std::vector<uint8_t> FrameReply(const std::optional<VideoError>& error) {
  if (!error) return std::vector<uint8_t>{0};
  std::vector<uint8_t> bytes{1};
  const std::string text = error->code + "\n" + error->message;
  bytes.insert(bytes.end(), text.begin(), text.end());
  return bytes;
}

VideoError Closed(const char* why) { return VideoError{"closed", why}; }

}  // namespace

// ---------------------------------------------------------------------------
// Worker → platform thread hand-off: tasks queue here and one posted window
// message runs them all. After the bridge is gone, posts are dropped.

class VideoEncoderBridge::Mailbox {
 public:
  explicit Mailbox(HWND window) : window_(window) {}

  // Any thread.
  void Post(std::function<void()> task) {
    bool notify = false;
    {
      std::lock_guard<std::mutex> lock(mutex_);
      if (closed_) return;  // The bridge is gone; [task] is dropped here.
      tasks_.push_back(std::move(task));
      notify = !message_pending_;
      message_pending_ = true;
    }
    if (notify && !PostMessageW(window_, kPostedMessage, 0, 0)) {
      // Let the next post try again (the bridge drains on destruction).
      std::lock_guard<std::mutex> lock(mutex_);
      message_pending_ = false;
    }
  }

  // Platform thread.
  std::deque<std::function<void()>> Take(bool close) {
    std::deque<std::function<void()>> tasks;
    std::lock_guard<std::mutex> lock(mutex_);
    tasks.swap(tasks_);
    message_pending_ = false;
    if (close) closed_ = true;
    return tasks;
  }

 private:
  const HWND window_;
  std::mutex mutex_;
  std::deque<std::function<void()>> tasks_;
  bool message_pending_ = false;
  bool closed_ = false;
};

// ---------------------------------------------------------------------------
// One open MP4. The platform thread queues frames and requests; the session
// thread owns the Mp4Writer and answers everything through Post.

class VideoEncoderBridge::Session {
 public:
  Session(VideoEncoderBridge* bridge, std::shared_ptr<Mailbox> mailbox, int64_t id,
          VideoConfig config)
      : bridge_(bridge),
        mailbox_(std::move(mailbox)),
        id_(id),
        channel_(kFramesPrefix + std::to_string(id)),
        frame_bytes_(static_cast<size_t>(config.width) * static_cast<size_t>(config.height) * 4),
        frame_limit_(config.FrameLimit()),
        config_(std::move(config)) {}

  ~Session() {
    if (!thread_.joinable()) return;
    // The worker keeps its own session alive, so the last owner can be the
    // worker itself (after a detach).
    if (thread_.get_id() == std::this_thread::get_id()) {
      thread_.detach();
    } else {
      thread_.join();
    }
  }

  Session(const Session&) = delete;
  Session& operator=(const Session&) = delete;

  const std::string& channel() const { return channel_; }

  // Platform thread.
  bool frames_registered = false;
  bool opened = false;

  void Start(const std::shared_ptr<Session>& self, Result open_result) {
    open_result_ = std::move(open_result);
    thread_ = std::thread([self]() { self->Run(); });
  }

  // True once the worker has posted its last task.
  bool exited() const { return exited_.load(); }

  void Join() {
    if (thread_.joinable()) thread_.join();
  }

  // For a worker stuck inside Media Foundation at shutdown: let it go. Its
  // later posts are dropped by the closed mailbox.
  void Detach() {
    if (thread_.joinable()) thread_.detach();
  }

  // Platform thread: copies the frame and queues it. The reply is sent once
  // it is encoded, which keeps Dart's in-flight frames (two) the only queue.
  void OnFrame(const uint8_t* data, size_t size, const flutter::BinaryReply& reply) {
    std::optional<VideoError> refusal;
    {
      std::lock_guard<std::mutex> lock(mutex_);
      if (failure_) {
        refusal = failure_;
      } else if (cancelled_ || finishing_ || done_) {
        refusal = Closed("The session is closed.");
      }
    }
    if (!refusal && (data == nullptr || size != frame_bytes_)) {
      refusal = VideoError{"invalid_argument", "A frame must be " + std::to_string(frame_bytes_) +
                                                   " bytes, got " + std::to_string(size) + "."};
    }
    if (!refusal && received_ >= frame_limit_) {
      // At or after the duration: ignored, as on the other platforms.
      const auto accepted = FrameReply(std::nullopt);
      reply(accepted.data(), accepted.size());
      return;
    }
    Job job;
    if (!refusal) {
      try {
        job.rgba.assign(data, data + size);
      } catch (...) {
        refusal = VideoError{"codec", "Out of memory for a frame."};
      }
    }
    if (refusal) {
      const auto bytes = FrameReply(refusal);
      reply(bytes.data(), bytes.size());
      return;
    }
    ++received_;
    job.reply = reply;
    {
      std::lock_guard<std::mutex> lock(mutex_);
      jobs_.push_back(std::move(job));
    }
    wake_.notify_one();
  }

  // Platform thread. False when the session is already closing or done.
  bool RequestFinish(Result result) {
    {
      std::lock_guard<std::mutex> lock(mutex_);
      if (finishing_ || cancelled_ || done_) return false;
      finishing_ = true;
      finish_result_ = std::move(result);
    }
    wake_.notify_one();
    return true;
  }

  // Platform thread. False when the session thread is already done (nothing
  // left to delete, and nobody would answer [result]).
  bool RequestCancel(Result result) {
    {
      std::lock_guard<std::mutex> lock(mutex_);
      if (done_) return false;
      cancelled_ = true;
      if (result) cancel_results_.push_back(std::move(result));
    }
    wake_.notify_one();
    return true;
  }

 private:
  struct Job {
    std::vector<uint8_t> rgba;
    flutter::BinaryReply reply;
  };

  // Everything still waiting for an answer when the session ends.
  struct Leftovers {
    std::deque<Job> jobs;
    Result finish;
    std::vector<Result> cancels;
    bool cancelled = false;
  };

  Leftovers End() {
    std::lock_guard<std::mutex> lock(mutex_);
    done_ = true;
    Leftovers leftovers;
    leftovers.jobs.swap(jobs_);
    leftovers.finish = std::move(finish_result_);
    leftovers.cancels.swap(cancel_results_);
    leftovers.cancelled = cancelled_;
    return leftovers;
  }

  std::optional<VideoError> Failed() {
    std::lock_guard<std::mutex> lock(mutex_);
    return failure_;
  }

  void Run() {
    {
      MediaFoundationScope media;
      std::optional<VideoError> error = media.error();
      if (!error) {
        Mp4Writer writer(config_);
        error = writer.Open();
        if (!error) {
          mailbox_->Post([bridge = bridge_, id = id_, result = std::move(open_result_)]() {
            bridge->Opened(id, result);
          });
          Loop(writer);
        }
      }  // The writer (and any partial file) is gone before MFShutdown.
      if (error) {
        Answer(End(), *error);
        mailbox_->Post([result = std::move(open_result_), failure = *error]() {
          result->Error(failure.code, failure.message);
        });
      }
    }
    // Last: the platform thread joins this thread and forgets the session.
    mailbox_->Post([bridge = bridge_, id = id_]() { bridge->Reap(id); });
    exited_.store(true);
  }

  void Loop(Mp4Writer& writer) {
    int64_t index = 0;
    for (;;) {
      enum class Next { kFrame, kFinish, kCancel };
      Next next = Next::kFinish;
      Job job;
      {
        std::unique_lock<std::mutex> lock(mutex_);
        wake_.wait(lock, [this]() { return cancelled_ || finishing_ || !jobs_.empty(); });
        if (cancelled_) {
          next = Next::kCancel;
        } else if (!jobs_.empty()) {
          job = std::move(jobs_.front());
          jobs_.pop_front();
          next = Next::kFrame;
        }
      }
      if (next == Next::kCancel) {
        writer.Abort();
        Answer(End(), Closed("Cancelled."));
        return;
      }
      if (next == Next::kFinish) {
        FinishNow(writer);
        return;
      }
      std::optional<VideoError> error = Failed();
      if (!error) {
        error = writer.WriteFrame(job.rgba.data(), index++);
        if (error) {
          writer.Abort();
          {
            std::lock_guard<std::mutex> lock(mutex_);
            if (!failure_) failure_ = error;
          }
          mailbox_->Post([bridge = bridge_, id = id_]() { bridge->CloseFrames(id); });
        }
      }
      job.rgba = std::vector<uint8_t>();
      ReplyFrame(std::move(job.reply), error);
    }
  }

  void FinishNow(Mp4Writer& writer) {
    std::optional<VideoError> error = Failed();
    if (!error) {
      error = writer.Finish();
      if (error) writer.Abort();
    }
    Leftovers leftovers = End();
    if (!error && leftovers.cancelled) {
      // A cancel that arrived while finalising wins: the file goes.
      writer.Abort();
      error = Closed("Cancelled.");
    }
    Result finish = std::move(leftovers.finish);
    Answer(std::move(leftovers), Closed("The session is closed."));
    if (!finish) return;
    if (error) {
      mailbox_->Post([finish, failure = *error]() { finish->Error(failure.code, failure.message); });
    } else {
      mailbox_->Post([finish, path = config_.output_utf8]() { finish->Success(EncodableValue(path)); });
    }
  }

  // Frames still queued get [why]; a pending finish gets [why]; cancels get null.
  void Answer(Leftovers leftovers, const VideoError& why) {
    for (auto& job : leftovers.jobs) ReplyFrame(std::move(job.reply), why);
    if (leftovers.finish) {
      mailbox_->Post([finish = std::move(leftovers.finish), why]() {
        finish->Error(why.code, why.message);
      });
    }
    for (auto& cancel : leftovers.cancels) {
      mailbox_->Post([pending = std::move(cancel)]() { pending->Success(); });
    }
  }

  void ReplyFrame(flutter::BinaryReply reply, const std::optional<VideoError>& error) {
    mailbox_->Post([send = std::move(reply), bytes = FrameReply(error)]() {
      send(bytes.data(), bytes.size());
    });
  }

  // Only used inside posted tasks, which run while the bridge exists.
  VideoEncoderBridge* const bridge_;
  const std::shared_ptr<Mailbox> mailbox_;
  const int64_t id_;
  const std::string channel_;
  const size_t frame_bytes_;
  const int64_t frame_limit_;
  const VideoConfig config_;

  // Platform thread only.
  int64_t received_ = 0;
  Result open_result_;  // Handed to the session thread by Start.

  std::thread thread_;
  std::atomic<bool> exited_{false};

  // Guarded by mutex_.
  std::mutex mutex_;
  std::condition_variable wake_;
  std::deque<Job> jobs_;
  Result finish_result_;
  std::vector<Result> cancel_results_;
  bool finishing_ = false;
  bool cancelled_ = false;
  bool done_ = false;
  std::optional<VideoError> failure_;
};

// ---------------------------------------------------------------------------

VideoEncoderBridge::VideoEncoderBridge(flutter::BinaryMessenger* messenger, HWND window)
    : messenger_(messenger), mailbox_(std::make_shared<Mailbox>(window)) {
  channel_ = std::make_unique<flutter::MethodChannel<EncodableValue>>(
      messenger_, kChannel, &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<EncodableValue>> result) {
        Result shared(std::move(result));
        const std::string& method = call.method_name();
        if (method == "isSupported") {
          IsSupported(shared);
          return;
        }
        if (method != "open" && method != "finish" && method != "cancel") {
          shared->NotImplemented();
          return;
        }
        const auto* arguments = std::get_if<EncodableMap>(call.arguments());
        if (arguments == nullptr) {
          shared->Error("invalid_argument", "Arguments must be a map.");
        } else if (method == "open") {
          Open(*arguments, shared);
        } else if (method == "finish") {
          Finish(*arguments, shared);
        } else {
          Cancel(*arguments, shared);
        }
      });
}

VideoEncoderBridge::~VideoEncoderBridge() {
  destroying_ = true;
  channel_->SetMethodCallHandler(nullptr);
  // Cancel everything; each session deletes its partial file.
  for (auto& entry : sessions_) {
    Unregister(*entry.second);
    entry.second->RequestCancel(nullptr);
  }
  // Workers normally stop within milliseconds. One stuck inside a driver
  // (an encoder that never returns from Finalize) must not keep the window
  // from closing: after a few seconds it is let go.
  const auto deadline = std::chrono::steady_clock::now() + std::chrono::seconds(3);
  for (auto& entry : sessions_) {
    while (!entry.second->exited() && std::chrono::steady_clock::now() < deadline) {
      Sleep(10);
    }
    if (entry.second->exited()) {
      entry.second->Join();
    } else {
      entry.second->Detach();
    }
  }
  // A driver probe can hang just like a writer. Its only route back to
  // the bridge is the mailbox, closed below before leaving this thread.
  if (probe_.joinable()) {
    if (probing_) {
      probe_.detach();
    } else {
      probe_.join();
    }
  }
  // Replies own engine response handles: send them before the engine goes.
  RunPosted();
  for (auto& task : mailbox_->Take(true)) task();
  for (const auto& waiter : supported_waiters_) waiter->Success(EncodableValue(false));
  supported_waiters_.clear();
  sessions_.clear();
}

bool VideoEncoderBridge::HandleMessage(UINT message) {
  if (message != kPostedMessage) return false;
  RunPosted();
  return true;
}

void VideoEncoderBridge::RunPosted() {
  for (auto& task : mailbox_->Take(false)) task();
}

void VideoEncoderBridge::IsSupported(const Result& result) {
  if (supported_) {
    result->Success(EncodableValue(*supported_));
    return;
  }
  supported_waiters_.push_back(result);
  if (probing_) return;
  probing_ = true;
  if (probe_.joinable()) probe_.join();
  try {
    probe_ = std::thread([bridge = this, mailbox = mailbox_]() {
      bool supported = false;
      {
        MediaFoundationScope media;
        supported = !media.error().has_value();
      }
      mailbox->Post([bridge, supported]() {
        bridge->supported_ = supported;
        bridge->probing_ = false;
        std::vector<Result> waiters;
        waiters.swap(bridge->supported_waiters_);
        for (const auto& waiter : waiters) waiter->Success(EncodableValue(supported));
      });
    });
  } catch (const std::system_error&) {
    probing_ = false;
    supported_waiters_.clear();
    result->Error("encoder_unavailable", "Could not start the encoder probe.");
  }
}

void VideoEncoderBridge::Open(const EncodableMap& arguments, const Result& result) {
  VideoError problem;
  auto config = ParseConfig(arguments, problem);
  if (!config) {
    result->Error(problem.code, problem.message);
    return;
  }
  const int64_t id = next_id_++;
  auto session = std::make_shared<Session>(this, mailbox_, id, std::move(*config));
  sessions_.emplace(id, session);
  try {
    session->Start(session, result);
  } catch (const std::system_error&) {
    sessions_.erase(id);
    result->Error("encoder_unavailable", "Could not start the video encoder.");
  }
}

void VideoEncoderBridge::Opened(int64_t id, Result result) {
  const auto found = sessions_.find(id);
  if (found == sessions_.end() || destroying_) {
    result->Error("closed", "The session closed while opening.");
    return;
  }
  const std::shared_ptr<Session>& session = found->second;
  std::weak_ptr<Session> weak = session;
  messenger_->SetMessageHandler(
      session->channel(),
      [weak](const uint8_t* data, size_t size, flutter::BinaryReply reply) {
        if (const auto live = weak.lock()) {
          live->OnFrame(data, size, reply);
        } else {
          reply(nullptr, 0);
        }
      });
  session->frames_registered = true;
  session->opened = true;
  result->Success(EncodableValue(EncodableMap{
      {EncodableValue("id"), EncodableValue(id)},
      {EncodableValue("frames"), EncodableValue(session->channel())}}));
}

std::shared_ptr<VideoEncoderBridge::Session> VideoEncoderBridge::Find(
    const EncodableMap& arguments) {
  const auto id = Integer(Field(arguments, "id"));
  if (!id) return nullptr;
  const auto found = sessions_.find(*id);
  if (found == sessions_.end() || !found->second->opened) return nullptr;
  return found->second;
}

void VideoEncoderBridge::Finish(const EncodableMap& arguments, const Result& result) {
  const auto session = Find(arguments);
  if (!session) {
    result->Error("closed", "No video session.");
    return;
  }
  Unregister(*session);
  if (!session->RequestFinish(result)) {
    result->Error("closed", "The session is already closing.");
  }
}

void VideoEncoderBridge::Cancel(const EncodableMap& arguments, const Result& result) {
  const auto session = Find(arguments);
  if (!session) {
    result->Success();  // Unknown or gone: nothing left to delete.
    return;
  }
  Unregister(*session);
  if (!session->RequestCancel(result)) result->Success();
}

void VideoEncoderBridge::CloseFrames(int64_t id) {
  const auto found = sessions_.find(id);
  if (found != sessions_.end()) Unregister(*found->second);
}

void VideoEncoderBridge::Reap(int64_t id) {
  const auto found = sessions_.find(id);
  if (found == sessions_.end()) return;
  const std::shared_ptr<Session> session = found->second;
  Unregister(*session);
  sessions_.erase(found);
  session->Join();  // It posted this as its last act, so this is brief.
}

void VideoEncoderBridge::Unregister(Session& session) {
  if (!session.frames_registered) return;
  messenger_->SetMessageHandler(session.channel(), nullptr);
  session.frames_registered = false;
}
