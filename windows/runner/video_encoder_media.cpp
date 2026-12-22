#include "video_encoder_media.h"

#include <windows.h>
#include <mfapi.h>
#include <mferror.h>
#include <mfidl.h>
#include <mfreadwrite.h>
#include <codecapi.h>
#include <strmif.h>
#include <shlobj.h>
#include <wrl/client.h>

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <limits>
#include <utility>

using Microsoft::WRL::ComPtr;

namespace {

constexpr UINT32 kAudioRate = 44100;
constexpr UINT32 kAudioChannels = 2;
// 128 kb/s. The AAC encoder takes only 12000, 16000, 20000 or 24000.
constexpr UINT32 kAacBytesPerSecond = 16000;
// AAC Profile L2 (AAC-LC), the encoder's default.
constexpr UINT32 kAacProfileLevel = 0x29;
// ~93 ms of sound per audio sample.
constexpr int64_t kAudioChunkFrames = 4096;
// Media Foundation time is in 100 ns units.
constexpr LONGLONG kUnitsPerSecond = 10000000;

const DWORD kFirstAudioStream = static_cast<DWORD>(MF_SOURCE_READER_FIRST_AUDIO_STREAM);
const DWORD kAllStreams = static_cast<DWORD>(MF_SOURCE_READER_ALL_STREAMS);
const DWORD kMediaSink = static_cast<DWORD>(MF_SINK_WRITER_MEDIASINK);

std::string HresultText(HRESULT hr) {
  char text[16];
  snprintf(text, sizeof(text), "0x%08lX", static_cast<unsigned long>(hr));
  return text;
}

VideoError Failure(const char* code, const std::string& what, HRESULT hr) {
  return VideoError{code, what + " (" + HresultText(hr) + ")."};
}

// Win32 errors from the file system (disk full, access denied, bad path)
// are I/O; anything else is the codec's.
const char* IoOr(HRESULT hr, const char* fallback) {
  if (hr == E_OUTOFMEMORY) return fallback;
  return HRESULT_FACILITY(hr) == FACILITY_WIN32 ? "io" : fallback;
}

std::string Narrow(const std::wstring& text) {
  if (text.empty()) return std::string();
  const int size = WideCharToMultiByte(CP_UTF8, 0, text.data(), static_cast<int>(text.size()),
                                       nullptr, 0, nullptr, nullptr);
  if (size <= 0) return std::string();
  std::string utf8(static_cast<size_t>(size), '\0');
  WideCharToMultiByte(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), utf8.data(), size,
                      nullptr, nullptr);
  return utf8;
}

std::string FileName(const std::wstring& path) {
  const size_t slash = path.find_last_of(L'\\');
  return Narrow(slash == std::wstring::npos ? path : path.substr(slash + 1));
}

// The sink may still be letting go of the file for a moment after shutdown.
void DeleteWithRetry(const std::wstring& path) {
  for (int attempt = 0; attempt < 20; ++attempt) {
    if (DeleteFileW(path.c_str())) return;
    const DWORD error = GetLastError();
    if (error == ERROR_FILE_NOT_FOUND || error == ERROR_PATH_NOT_FOUND) return;
    Sleep(25);
  }
}

// Best effort: a real problem surfaces when the writer creates the file.
void EnsureParentFolder(const std::wstring& path) {
  const size_t slash = path.find_last_of(L'\\');
  if (slash == std::wstring::npos || slash < 3) return;  // Relative, or a drive root.
  const std::wstring parent = path.substr(0, slash);
  if (GetFileAttributesW(parent.c_str()) != INVALID_FILE_ATTRIBUTES) return;
  SHCreateDirectoryExW(nullptr, parent.c_str(), nullptr);
}

// ---------------------------------------------------------------------------
// RGBA → NV12, BT.709, limited range (Y 16–235, Cb/Cr 16–240), 4:2:0 by
// averaging each 2×2 block. 16.16 fixed point.

constexpr double kKr = 0.2126;
constexpr double kKb = 0.0722;
constexpr double kKg = 1.0 - kKr - kKb;
constexpr double kLumaScale = 219.0 / 255.0;
constexpr double kChromaScale = 224.0 / 255.0;

constexpr int Fixed(double value) {
  return static_cast<int>(value * 65536.0 + (value < 0 ? -0.5 : 0.5));
}

constexpr int kYR = Fixed(kKr * kLumaScale);
constexpr int kYG = Fixed(kKg * kLumaScale);
constexpr int kYB = Fixed(kKb * kLumaScale);
constexpr int kUR = Fixed(-kKr / (2.0 * (1.0 - kKb)) * kChromaScale);
constexpr int kUG = Fixed(-kKg / (2.0 * (1.0 - kKb)) * kChromaScale);
constexpr int kUB = Fixed(0.5 * kChromaScale);
constexpr int kVR = Fixed(0.5 * kChromaScale);
constexpr int kVG = Fixed(-kKg / (2.0 * (1.0 - kKr)) * kChromaScale);
constexpr int kVB = Fixed(-kKb / (2.0 * (1.0 - kKr)) * kChromaScale);
// Chroma sums four pixels (2 more bits); the 128 offset keeps the sum
// positive before the shift.
constexpr int kChromaBias = (128 << 18) + (1 << 17);

inline uint8_t Clamp8(int value, int low, int high) {
  return static_cast<uint8_t>(value < low ? low : (value > high ? high : value));
}

inline uint8_t Luma(const uint8_t* pixel) {
  return Clamp8(((kYR * pixel[0] + kYG * pixel[1] + kYB * pixel[2] + 32768) >> 16) + 16, 16, 235);
}

// [y] is width*height bytes; [uv] (interleaved Cb, Cr) follows at
// width*height with the same stride. Width and height are even.
void RgbaToNv12(const uint8_t* rgba, int width, int height, uint8_t* y, uint8_t* uv) {
  const size_t source_stride = static_cast<size_t>(width) * 4;
  const size_t stride = static_cast<size_t>(width);
  for (int row = 0; row < height; row += 2) {
    const uint8_t* top = rgba + static_cast<size_t>(row) * source_stride;
    const uint8_t* bottom = top + source_stride;
    uint8_t* luma_top = y + static_cast<size_t>(row) * stride;
    uint8_t* luma_bottom = luma_top + stride;
    uint8_t* chroma = uv + static_cast<size_t>(row / 2) * stride;
    for (int column = 0; column < width; column += 2) {
      const uint8_t* a = top + static_cast<size_t>(column) * 4;
      const uint8_t* b = a + 4;
      const uint8_t* c = bottom + static_cast<size_t>(column) * 4;
      const uint8_t* d = c + 4;
      luma_top[column] = Luma(a);
      luma_top[column + 1] = Luma(b);
      luma_bottom[column] = Luma(c);
      luma_bottom[column + 1] = Luma(d);
      const int red = a[0] + b[0] + c[0] + d[0];
      const int green = a[1] + b[1] + c[1] + d[1];
      const int blue = a[2] + b[2] + c[2] + d[2];
      chroma[column] = Clamp8((kUR * red + kUG * green + kUB * blue + kChromaBias) >> 18, 16, 240);
      chroma[column + 1] =
          Clamp8((kVR * red + kVG * green + kVB * blue + kChromaBias) >> 18, 16, 240);
    }
  }
}

// ---------------------------------------------------------------------------
// Media types.

HRESULT SetBt709(IMFMediaType* type) {
  HRESULT hr = type->SetUINT32(MF_MT_VIDEO_PRIMARIES, MFVideoPrimaries_BT709);
  if (SUCCEEDED(hr)) hr = type->SetUINT32(MF_MT_TRANSFER_FUNCTION, MFVideoTransFunc_709);
  if (SUCCEEDED(hr)) hr = type->SetUINT32(MF_MT_YUV_MATRIX, MFVideoTransferMatrix_BT709);
  if (SUCCEEDED(hr)) hr = type->SetUINT32(MF_MT_VIDEO_NOMINAL_RANGE, MFNominalRange_16_235);
  return hr;
}

HRESULT SetVideoShape(IMFMediaType* type, const VideoConfig& config, bool tagged) {
  HRESULT hr = type->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Video);
  if (SUCCEEDED(hr)) hr = type->SetUINT32(MF_MT_INTERLACE_MODE, MFVideoInterlace_Progressive);
  if (SUCCEEDED(hr)) {
    hr = MFSetAttributeSize(type, MF_MT_FRAME_SIZE, static_cast<UINT32>(config.width),
                            static_cast<UINT32>(config.height));
  }
  if (SUCCEEDED(hr)) {
    hr = MFSetAttributeRatio(type, MF_MT_FRAME_RATE, static_cast<UINT32>(config.fps), 1);
  }
  if (SUCCEEDED(hr)) hr = MFSetAttributeRatio(type, MF_MT_PIXEL_ASPECT_RATIO, 1, 1);
  if (SUCCEEDED(hr) && tagged) hr = SetBt709(type);
  return hr;
}

// About 0.16 bits per pixel per frame, like Android and Apple:
// 1080×1920@30 ≈ 10 Mb/s, 720×1280@30 ≈ 4.4 Mb/s.
UINT32 VideoBitrate(const VideoConfig& config) {
  const int64_t bits = static_cast<int64_t>(config.width) * config.height * config.fps * 16 / 100;
  return static_cast<UINT32>(std::clamp<int64_t>(bits, 1000000, 40000000));
}

HRESULT H264Type(const VideoConfig& config, bool tagged, ComPtr<IMFMediaType>& type) {
  HRESULT hr = MFCreateMediaType(&type);
  if (SUCCEEDED(hr)) hr = SetVideoShape(type.Get(), config, tagged);
  if (SUCCEEDED(hr)) hr = type->SetGUID(MF_MT_SUBTYPE, MFVideoFormat_H264);
  if (SUCCEEDED(hr)) hr = type->SetUINT32(MF_MT_AVG_BITRATE, VideoBitrate(config));
  if (SUCCEEDED(hr)) hr = type->SetUINT32(MF_MT_MPEG2_PROFILE, eAVEncH264VProfile_High);
  return hr;
}

HRESULT Nv12Type(const VideoConfig& config, bool tagged, ComPtr<IMFMediaType>& type) {
  HRESULT hr = MFCreateMediaType(&type);
  if (SUCCEEDED(hr)) hr = SetVideoShape(type.Get(), config, tagged);
  if (SUCCEEDED(hr)) hr = type->SetGUID(MF_MT_SUBTYPE, MFVideoFormat_NV12);
  if (SUCCEEDED(hr)) hr = type->SetUINT32(MF_MT_DEFAULT_STRIDE, static_cast<UINT32>(config.width));
  if (SUCCEEDED(hr)) hr = type->SetUINT32(MF_MT_ALL_SAMPLES_INDEPENDENT, TRUE);
  return hr;
}

HRESULT PcmType(UINT32 rate, UINT32 channels, ComPtr<IMFMediaType>& type) {
  HRESULT hr = MFCreateMediaType(&type);
  if (SUCCEEDED(hr)) hr = type->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Audio);
  if (SUCCEEDED(hr)) hr = type->SetGUID(MF_MT_SUBTYPE, MFAudioFormat_PCM);
  if (SUCCEEDED(hr)) hr = type->SetUINT32(MF_MT_AUDIO_BITS_PER_SAMPLE, 16);
  if (SUCCEEDED(hr)) hr = type->SetUINT32(MF_MT_AUDIO_SAMPLES_PER_SECOND, rate);
  if (SUCCEEDED(hr)) hr = type->SetUINT32(MF_MT_AUDIO_NUM_CHANNELS, channels);
  if (SUCCEEDED(hr)) hr = type->SetUINT32(MF_MT_AUDIO_BLOCK_ALIGNMENT, channels * 2);
  if (SUCCEEDED(hr)) hr = type->SetUINT32(MF_MT_AUDIO_AVG_BYTES_PER_SECOND, rate * channels * 2);
  if (SUCCEEDED(hr)) hr = type->SetUINT32(MF_MT_ALL_SAMPLES_INDEPENDENT, TRUE);
  return hr;
}

HRESULT AacType(ComPtr<IMFMediaType>& type) {
  HRESULT hr = MFCreateMediaType(&type);
  if (SUCCEEDED(hr)) hr = type->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Audio);
  if (SUCCEEDED(hr)) hr = type->SetGUID(MF_MT_SUBTYPE, MFAudioFormat_AAC);
  if (SUCCEEDED(hr)) hr = type->SetUINT32(MF_MT_AUDIO_BITS_PER_SAMPLE, 16);
  if (SUCCEEDED(hr)) hr = type->SetUINT32(MF_MT_AUDIO_SAMPLES_PER_SECOND, kAudioRate);
  if (SUCCEEDED(hr)) hr = type->SetUINT32(MF_MT_AUDIO_NUM_CHANNELS, kAudioChannels);
  if (SUCCEEDED(hr)) hr = type->SetUINT32(MF_MT_AUDIO_AVG_BYTES_PER_SECOND, kAacBytesPerSecond);
  if (SUCCEEDED(hr)) hr = type->SetUINT32(MF_MT_AAC_PAYLOAD_TYPE, 0);  // Raw AAC, as MP4 wants.
  if (SUCCEEDED(hr)) {
    hr = type->SetUINT32(MF_MT_AAC_AUDIO_PROFILE_LEVEL_INDICATION, kAacProfileLevel);
  }
  return hr;
}

bool EncoderRegistered(const GUID& category, const GUID& major, const GUID& subtype) {
  MFT_REGISTER_TYPE_INFO output{major, subtype};
  IMFActivate** activates = nullptr;
  UINT32 count = 0;
  const HRESULT hr = MFTEnumEx(category,
                               MFT_ENUM_FLAG_SYNCMFT | MFT_ENUM_FLAG_ASYNCMFT |
                                   MFT_ENUM_FLAG_HARDWARE | MFT_ENUM_FLAG_SORTANDFILTER,
                               nullptr, &output, &activates, &count);
  if (FAILED(hr)) return false;
  for (UINT32 i = 0; i < count; ++i) {
    if (activates[i]) activates[i]->Release();
  }
  CoTaskMemFree(activates);
  return count > 0;
}

bool SystemLibraryPresent(const wchar_t* name) {
  HMODULE module = LoadLibraryExW(name, nullptr, LOAD_LIBRARY_SEARCH_SYSTEM32);
  if (!module) return false;
  FreeLibrary(module);
  return true;
}

// Opens [path] for 16-bit PCM. Asks for 44.1 kHz stereo (the reader
// resamples and remixes on Windows 8+); if that's refused, takes the
// decoder's own rate and channels and the caller converts.
std::optional<VideoError> OpenPcmReader(const std::wstring& path, ComPtr<IMFSourceReader>& reader,
                                        UINT32& rate, UINT32& channels) {
  const std::string name = FileName(path);
  ComPtr<IMFSourceReader> made;
  HRESULT hr = MFCreateSourceReaderFromURL(path.c_str(), nullptr, &made);
  if (FAILED(hr)) return Failure("audio_unreadable", "Can't open " + name, hr);
  hr = made->SetStreamSelection(kAllStreams, FALSE);
  if (SUCCEEDED(hr)) hr = made->SetStreamSelection(kFirstAudioStream, TRUE);
  if (FAILED(hr)) return Failure("audio_unreadable", name + " has no sound", hr);

  ComPtr<IMFMediaType> wanted;
  hr = PcmType(kAudioRate, kAudioChannels, wanted);
  if (FAILED(hr)) return Failure("codec", "Can't describe PCM", hr);
  hr = made->SetCurrentMediaType(kFirstAudioStream, nullptr, wanted.Get());
  if (FAILED(hr)) {
    ComPtr<IMFMediaType> plain;
    hr = MFCreateMediaType(&plain);
    if (SUCCEEDED(hr)) hr = plain->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Audio);
    if (SUCCEEDED(hr)) hr = plain->SetGUID(MF_MT_SUBTYPE, MFAudioFormat_PCM);
    if (SUCCEEDED(hr)) hr = plain->SetUINT32(MF_MT_AUDIO_BITS_PER_SAMPLE, 16);
    if (SUCCEEDED(hr)) hr = made->SetCurrentMediaType(kFirstAudioStream, nullptr, plain.Get());
    if (FAILED(hr)) return Failure("audio_unreadable", "Can't decode " + name, hr);
  }

  ComPtr<IMFMediaType> current;
  hr = made->GetCurrentMediaType(kFirstAudioStream, &current);
  GUID subtype = GUID_NULL;
  UINT32 bits = 0;
  UINT32 current_rate = 0;
  UINT32 current_channels = 0;
  if (SUCCEEDED(hr)) hr = current->GetGUID(MF_MT_SUBTYPE, &subtype);
  if (SUCCEEDED(hr)) hr = current->GetUINT32(MF_MT_AUDIO_BITS_PER_SAMPLE, &bits);
  if (SUCCEEDED(hr)) hr = current->GetUINT32(MF_MT_AUDIO_SAMPLES_PER_SECOND, &current_rate);
  if (SUCCEEDED(hr)) hr = current->GetUINT32(MF_MT_AUDIO_NUM_CHANNELS, &current_channels);
  if (FAILED(hr)) return Failure("audio_unreadable", "Can't read the format of " + name, hr);
  if (subtype != MFAudioFormat_PCM || bits != 16 || current_rate == 0 || current_channels == 0) {
    return VideoError{"audio_unreadable", name + " decodes to an unusable PCM format."};
  }
  reader = std::move(made);
  rate = current_rate;
  channels = current_channels;
  return std::nullopt;
}

}  // namespace

// ---------------------------------------------------------------------------
// One clip, decoded in order to 44.1 kHz stereo 16-bit, opened only while it
// plays so a whole surah keeps one or two readers open at a time.

class VideoClipDecoder {
 public:
  VideoClipDecoder(std::wstring path, int64_t start) : path_(std::move(path)), start_(start) {}

  static std::optional<VideoError> Probe(const std::wstring& path) {
    ComPtr<IMFSourceReader> reader;
    UINT32 rate = 0;
    UINT32 channels = 0;
    return OpenPcmReader(path, reader, rate, channels);
  }

  int64_t start() const { return start_; }
  bool finished() const { return finished_; }

  // Adds up to [frames] frames into the interleaved stereo [mix] from frame
  // [skip]; fewer when the clip ends.
  std::optional<VideoError> MixInto(int32_t* mix, int64_t skip, int64_t frames) {
    if (finished_) return std::nullopt;
    if (!reader_) {
      if (auto error = OpenPcmReader(path_, reader_, rate_, channels_)) return error;
    }
    int64_t done = 0;
    while (done < frames) {
      const size_t ready = pcm_.size() / 2 - head_;
      if (ready == 0) {
        if (ended_) {
          Release();
          return std::nullopt;
        }
        if (auto error = Refill()) return error;
        continue;
      }
      const int64_t count = std::min<int64_t>(frames - done, static_cast<int64_t>(ready));
      int32_t* out = mix + (skip + done) * 2;
      const int16_t* in = pcm_.data() + head_ * 2;
      for (int64_t k = 0; k < count * 2; ++k) out[k] += in[k];
      head_ += static_cast<size_t>(count);
      done += count;
    }
    return std::nullopt;
  }

  void Release() {
    finished_ = true;
    reader_.Reset();
    pcm_ = {};
    pending_ = {};
  }

 private:
  // Reads until some PCM is ready or the clip ends.
  std::optional<VideoError> Refill() {
    pcm_.clear();
    head_ = 0;
    while (pcm_.empty() && !ended_) {
      DWORD stream = 0;
      DWORD flags = 0;
      LONGLONG timestamp = 0;
      ComPtr<IMFSample> sample;
      const HRESULT hr =
          reader_->ReadSample(kFirstAudioStream, 0, &stream, &flags, &timestamp, &sample);
      if (FAILED(hr)) return Failure("audio_unreadable", "Can't decode " + FileName(path_), hr);
      if ((flags & MF_SOURCE_READERF_ERROR) != 0) {
        return VideoError{"audio_unreadable", "Decoding " + FileName(path_) + " failed."};
      }
      if ((flags & MF_SOURCE_READERF_CURRENTMEDIATYPECHANGED) != 0) {
        if (auto error = ReadFormat()) return error;
      }
      if (sample) {
        if (auto error = Append(sample.Get())) return error;
      }
      if ((flags & MF_SOURCE_READERF_ENDOFSTREAM) != 0) {
        if (rate_ != kAudioRate) Resample(true);
        ended_ = true;
      }
    }
    return std::nullopt;
  }

  std::optional<VideoError> ReadFormat() {
    ComPtr<IMFMediaType> current;
    HRESULT hr = reader_->GetCurrentMediaType(kFirstAudioStream, &current);
    UINT32 bits = 0;
    if (SUCCEEDED(hr)) hr = current->GetUINT32(MF_MT_AUDIO_BITS_PER_SAMPLE, &bits);
    if (SUCCEEDED(hr)) hr = current->GetUINT32(MF_MT_AUDIO_SAMPLES_PER_SECOND, &rate_);
    if (SUCCEEDED(hr)) hr = current->GetUINT32(MF_MT_AUDIO_NUM_CHANNELS, &channels_);
    if (FAILED(hr)) return Failure("audio_unreadable", FileName(path_) + " changed format", hr);
    if (bits != 16 || rate_ == 0 || channels_ == 0) {
      return VideoError{"audio_unreadable", FileName(path_) + " changed to an unusable format."};
    }
    return std::nullopt;
  }

  std::optional<VideoError> Append(IMFSample* sample) {
    ComPtr<IMFMediaBuffer> buffer;
    HRESULT hr = sample->ConvertToContiguousBuffer(&buffer);
    BYTE* data = nullptr;
    DWORD length = 0;
    if (SUCCEEDED(hr)) hr = buffer->Lock(&data, nullptr, &length);
    if (FAILED(hr)) return Failure("audio_unreadable", "Can't read " + FileName(path_), hr);
    const size_t frame_bytes = static_cast<size_t>(channels_) * sizeof(int16_t);
    const size_t frames = length / frame_bytes;
    const bool direct = rate_ == kAudioRate;
    std::vector<int16_t>& target = direct ? pcm_ : pending_;
    target.reserve(target.size() + frames * 2);
    for (size_t frame = 0; frame < frames; ++frame) {
      int16_t left = 0;
      int16_t right = 0;
      std::memcpy(&left, data + frame * frame_bytes, sizeof(int16_t));
      if (channels_ > 1) {
        std::memcpy(&right, data + frame * frame_bytes + sizeof(int16_t), sizeof(int16_t));
      } else {
        right = left;
      }
      target.push_back(left);
      target.push_back(right);
    }
    hr = buffer->Unlock();
    if (FAILED(hr)) return Failure("audio_unreadable", "Can't read " + FileName(path_), hr);
    if (!direct) Resample(false);
    return std::nullopt;
  }

  // Linear resampling of [pending_] into [pcm_]; only used when the reader
  // couldn't resample itself.
  void Resample(bool flush) {
    const size_t available = pending_.size() / 2;
    const double step = static_cast<double>(rate_) / kAudioRate;
    while (available > 0 &&
           (position_ + 1.0 < static_cast<double>(available) ||
            (flush && position_ < static_cast<double>(available)))) {
      const size_t i = static_cast<size_t>(position_);
      const size_t j = std::min(i + 1, available - 1);
      const double fraction = position_ - static_cast<double>(i);
      for (size_t channel = 0; channel < 2; ++channel) {
        const double value = pending_[i * 2 + channel] * (1.0 - fraction) +
                             pending_[j * 2 + channel] * fraction;
        pcm_.push_back(static_cast<int16_t>(std::lround(value)));
      }
      position_ += step;
    }
    if (flush) {
      pending_.clear();
      position_ = 0;
      return;
    }
    const size_t drop = std::min(static_cast<size_t>(position_), available);
    pending_.erase(pending_.begin(), pending_.begin() + static_cast<ptrdiff_t>(drop * 2));
    position_ -= static_cast<double>(drop);
  }

  const std::wstring path_;
  const int64_t start_;
  ComPtr<IMFSourceReader> reader_;
  UINT32 rate_ = 0;
  UINT32 channels_ = 0;
  bool ended_ = false;
  bool finished_ = false;
  std::vector<int16_t> pcm_;  // 44.1 kHz stereo, ready to mix.
  size_t head_ = 0;           // Frames of [pcm_] already mixed.
  std::vector<int16_t> pending_;
  double position_ = 0;
};

// ---------------------------------------------------------------------------
// The film's sound: every clip at its offset over silence, for the whole
// duration, in 4096-frame chunks.

class AudioTimeline {
 public:
  AudioTimeline(const std::vector<VideoClipSpec>& clips, double duration)
      : total_(std::llround(duration * kAudioRate)) {
    for (const auto& clip : clips) {
      const int64_t start = std::llround(clip.at * kAudioRate);
      if (start < total_) sources_.push_back(std::make_unique<VideoClipDecoder>(clip.path, start));
    }
    std::stable_sort(sources_.begin(), sources_.end(),
                     [](const std::unique_ptr<VideoClipDecoder>& a,
                        const std::unique_ptr<VideoClipDecoder>& b) { return a->start() < b->start(); });
  }

  bool done() const { return position_ >= total_; }
  double seconds() const { return static_cast<double>(position_) / kAudioRate; }

  // The next chunk as interleaved stereo 16-bit in [out]; [first] is its
  // first frame on the film's timeline.
  std::optional<VideoError> Next(std::vector<int16_t>& out, int64_t& first, int64_t& frames) {
    first = position_;
    frames = std::min(kAudioChunkFrames, total_ - position_);
    if (frames <= 0) {
      frames = 0;
      out.clear();
      return std::nullopt;
    }
    const int64_t end = position_ + frames;
    mix_.assign(static_cast<size_t>(frames) * 2, 0);
    for (const auto& source : sources_) {
      if (source->start() >= end) break;
      if (source->finished()) continue;
      const int64_t skip = std::max<int64_t>(0, source->start() - position_);
      if (auto error = source->MixInto(mix_.data(), skip, frames - skip)) return error;
    }
    out.resize(mix_.size());
    for (size_t i = 0; i < mix_.size(); ++i) {
      out[i] = static_cast<int16_t>(std::clamp<int32_t>(mix_[i], -32768, 32767));
    }
    position_ = end;
    if (done()) Release();
    return std::nullopt;
  }

  void Release() {
    for (const auto& source : sources_) source->Release();
  }

 private:
  const int64_t total_;
  int64_t position_ = 0;
  std::vector<std::unique_ptr<VideoClipDecoder>> sources_;
  std::vector<int32_t> mix_;
};

// ---------------------------------------------------------------------------

int64_t VideoConfig::FrameLimit() const {
  return static_cast<int64_t>(std::ceil(duration * fps - 1e-6));
}

MediaFoundationScope::MediaFoundationScope() {
  const HRESULT com = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
  if (FAILED(com)) {
    error_ = Failure("unsupported", "COM didn't start", com);
    return;
  }
  com_ = true;
  // Both are delay-loaded: calling into a missing DLL would crash.
  if (!SystemLibraryPresent(L"mfplat.dll") || !SystemLibraryPresent(L"mfreadwrite.dll")) {
    error_ = VideoError{"unsupported",
                        "Media Foundation isn't installed (Windows N editions need the Media "
                        "Feature Pack)."};
    return;
  }
  const HRESULT hr = MFStartup(MF_VERSION);
  if (FAILED(hr)) {
    error_ = Failure("unsupported", "Media Foundation didn't start", hr);
    return;
  }
  media_foundation_ = true;
  if (!EncoderRegistered(MFT_CATEGORY_VIDEO_ENCODER, MFMediaType_Video, MFVideoFormat_H264)) {
    error_ = VideoError{"unsupported", "No H.264 encoder is installed."};
  } else if (!EncoderRegistered(MFT_CATEGORY_AUDIO_ENCODER, MFMediaType_Audio,
                                MFAudioFormat_AAC)) {
    error_ = VideoError{"unsupported", "No AAC encoder is installed."};
  }
}

MediaFoundationScope::~MediaFoundationScope() {
  if (media_foundation_) MFShutdown();
  if (com_) CoUninitialize();
}

struct Mp4Writer::Streams {
  ComPtr<IMFSinkWriter> writer;
  DWORD video = 0;
  DWORD audio = 0;
};

Mp4Writer::Mp4Writer(VideoConfig config) : config_(std::move(config)) {}

Mp4Writer::~Mp4Writer() {
  if (!finished_) Abort();
  Release();
}

std::optional<VideoError> Mp4Writer::Open() {
  for (const auto& clip : config_.clips) {
    if (auto error = VideoClipDecoder::Probe(clip.path)) return error;
  }
  // From here on the output path is ours: a stale file there goes now, and
  // whatever is written goes on failure.
  created_ = true;
  EnsureParentFolder(config_.output);
  DeleteWithRetry(config_.output);
  // Hardware encoder first, then the software one, then the software one
  // without colour tags in case an encoder rejects them.
  const std::pair<bool, bool> attempts[] = {{true, true}, {false, true}, {false, false}};
  std::optional<VideoError> error;
  for (const auto& attempt : attempts) {
    error = OpenWriter(attempt.first, attempt.second);
    if (!error) return std::nullopt;
    Release();
    DeleteWithRetry(config_.output);
    if (error->code == "io") break;  // A bad path won't work in software either.
  }
  return error;
}

std::optional<VideoError> Mp4Writer::OpenWriter(bool hardware, bool tagged) {
  hardware_ = hardware;
  tagged_ = tagged;
  frames_written_ = 0;
  ComPtr<IMFAttributes> attributes;
  HRESULT hr = MFCreateAttributes(&attributes, 2);
  if (SUCCEEDED(hr)) {
    hr = attributes->SetUINT32(MF_READWRITE_ENABLE_HARDWARE_TRANSFORMS, hardware ? TRUE : FALSE);
  }
  if (SUCCEEDED(hr)) hr = attributes->SetGUID(MF_TRANSCODE_CONTAINERTYPE, MFTranscodeContainerType_MPEG4);
  if (FAILED(hr)) return Failure("codec", "Can't configure the writer", hr);

  auto streams = std::make_unique<Streams>();
  hr = MFCreateSinkWriterFromURL(config_.output.c_str(), nullptr, attributes.Get(),
                                 &streams->writer);
  if (FAILED(hr)) {
    return Failure(IoOr(hr, "encoder_unavailable"), "Can't create " + config_.output_utf8, hr);
  }
  streams_ = std::move(streams);
  IMFSinkWriter* writer = streams_->writer.Get();
  const char* stage = hardware ? "hardware" : "software";

  ComPtr<IMFMediaType> h264;
  ComPtr<IMFMediaType> nv12;
  hr = H264Type(config_, tagged, h264);
  if (SUCCEEDED(hr)) hr = Nv12Type(config_, tagged, nv12);
  if (FAILED(hr)) return Failure("codec", "Can't describe the video", hr);
  hr = writer->AddStream(h264.Get(), &streams_->video);
  if (FAILED(hr)) {
    return Failure(IoOr(hr, "encoder_unavailable"),
                   std::string("The MP4 writer refused H.264 (") + stage + ")", hr);
  }
  // Keyframe every ~2 s and the target bitrate, passed to the encoder's
  // ICodecAPI by the sink writer. Some hardware encoders reject a property;
  // then the encoder's defaults are used.
  ComPtr<IMFAttributes> encoding;
  hr = MFCreateAttributes(&encoding, 2);
  if (SUCCEEDED(hr)) {
    hr = encoding->SetUINT32(CODECAPI_AVEncMPVGOPSize, static_cast<UINT32>(config_.fps) * 2);
  }
  if (SUCCEEDED(hr)) hr = encoding->SetUINT32(CODECAPI_AVEncCommonMeanBitRate, VideoBitrate(config_));
  if (SUCCEEDED(hr)) hr = writer->SetInputMediaType(streams_->video, nv12.Get(), encoding.Get());
  if (FAILED(hr)) hr = writer->SetInputMediaType(streams_->video, nv12.Get(), nullptr);
  if (FAILED(hr)) {
    return Failure("encoder_unavailable",
                   std::string("No H.264 encoder took NV12 at ") + std::to_string(config_.width) +
                       "x" + std::to_string(config_.height) + " (" + stage + ")",
                   hr);
  }

  ComPtr<IMFMediaType> aac;
  ComPtr<IMFMediaType> pcm;
  hr = AacType(aac);
  if (SUCCEEDED(hr)) hr = PcmType(kAudioRate, kAudioChannels, pcm);
  if (FAILED(hr)) return Failure("codec", "Can't describe the sound", hr);
  hr = writer->AddStream(aac.Get(), &streams_->audio);
  if (SUCCEEDED(hr)) hr = writer->SetInputMediaType(streams_->audio, pcm.Get(), nullptr);
  if (FAILED(hr)) return Failure("encoder_unavailable", "The AAC encoder refused the sound", hr);

  hr = writer->BeginWriting();
  if (FAILED(hr)) {
    return Failure(IoOr(hr, "encoder_unavailable"),
                   std::string("The MP4 writer didn't start (") + stage + ")", hr);
  }

  // Belt and braces for encoders that ignore the attribute route: set the
  // GOP on the encoder itself. Best effort.
  ComPtr<ICodecAPI> codec;
  if (SUCCEEDED(writer->GetServiceForStream(streams_->video, GUID_NULL, IID_PPV_ARGS(&codec))) &&
      codec) {
    VARIANT gop{};
    gop.vt = VT_UI4;
    gop.ulVal = static_cast<ULONG>(config_.fps) * 2;
    if (codec->IsModifiable(&CODECAPI_AVEncMPVGOPSize) == S_OK) {
      codec->SetValue(&CODECAPI_AVEncMPVGOPSize, &gop);
    }
  }

  audio_ = std::make_unique<AudioTimeline>(config_.clips, config_.duration);
  return std::nullopt;
}

std::optional<VideoError> Mp4Writer::WriteFrame(const uint8_t* rgba, int64_t index) {
  if (!streams_ || finished_) return VideoError{"closed", "The writer is closed."};
  auto error = WriteFrameOnce(rgba, index);
  if (error && index == 0 && hardware_ && error->code != "io") {
    // Some hardware encoders accept the setup and then refuse the first
    // frame. Nothing is lost yet: start again in software.
    Release();
    DeleteWithRetry(config_.output);
    if (auto reopened = OpenWriter(false, tagged_)) {
      Release();
      DeleteWithRetry(config_.output);
      return reopened;
    }
    error = WriteFrameOnce(rgba, index);
  }
  if (error) return error;
  ++frames_written_;
  return std::nullopt;
}

std::optional<VideoError> Mp4Writer::WriteFrameOnce(const uint8_t* rgba, int64_t index) {
  // Sound up to the end of this frame (plus at most one 93 ms chunk), so
  // neither stream runs ahead. The MP4 sink interleaves by time: once one
  // stream's delivered samples run about 1.2 s past the other's it stops
  // requesting the leader, and the sink writer's throttling then blocks
  // WriteSample on it. Everything is written from this one thread, so a
  // blocked sound write would stall the film for good. Audio a second ahead
  // (phase 2b) plus the video encoder's own latency could reach that window;
  // in step, only the encoder latency separates the streams.
  if (auto error = PumpAudio(static_cast<double>(index + 1) / config_.fps)) return error;

  const size_t luma = static_cast<size_t>(config_.width) * static_cast<size_t>(config_.height);
  const DWORD size = static_cast<DWORD>(luma + luma / 2);
  ComPtr<IMFMediaBuffer> buffer;
  HRESULT hr = MFCreateMemoryBuffer(size, &buffer);
  BYTE* data = nullptr;
  if (SUCCEEDED(hr)) hr = buffer->Lock(&data, nullptr, nullptr);
  if (FAILED(hr)) return Failure("codec", "No memory for frame " + std::to_string(index), hr);
  RgbaToNv12(rgba, config_.width, config_.height, data, data + luma);
  hr = buffer->Unlock();
  if (SUCCEEDED(hr)) hr = buffer->SetCurrentLength(size);
  ComPtr<IMFSample> sample;
  if (SUCCEEDED(hr)) hr = MFCreateSample(&sample);
  if (SUCCEEDED(hr)) hr = sample->AddBuffer(buffer.Get());
  const LONGLONG time = index * kUnitsPerSecond / config_.fps;
  const LONGLONG next = (index + 1) * kUnitsPerSecond / config_.fps;
  if (SUCCEEDED(hr)) hr = sample->SetSampleTime(time);
  if (SUCCEEDED(hr)) hr = sample->SetSampleDuration(next - time);
  if (FAILED(hr)) return Failure("codec", "Can't build frame " + std::to_string(index), hr);
  hr = streams_->writer->WriteSample(streams_->video, sample.Get());
  if (FAILED(hr)) {
    return Failure(IoOr(hr, "codec"), "Frame " + std::to_string(index) + " was refused", hr);
  }
  return std::nullopt;
}

std::optional<VideoError> Mp4Writer::PumpAudio(double until_seconds) {
  while (audio_ && !audio_->done() && audio_->seconds() < until_seconds) {
    int64_t first = 0;
    int64_t frames = 0;
    if (auto error = audio_->Next(audio_chunk_, first, frames)) return error;
    if (frames <= 0) break;
    const DWORD bytes = static_cast<DWORD>(audio_chunk_.size() * sizeof(int16_t));
    ComPtr<IMFMediaBuffer> buffer;
    HRESULT hr = MFCreateMemoryBuffer(bytes, &buffer);
    BYTE* data = nullptr;
    if (SUCCEEDED(hr)) hr = buffer->Lock(&data, nullptr, nullptr);
    if (FAILED(hr)) return Failure("codec", "No memory for sound", hr);
    std::memcpy(data, audio_chunk_.data(), bytes);
    hr = buffer->Unlock();
    if (SUCCEEDED(hr)) hr = buffer->SetCurrentLength(bytes);
    ComPtr<IMFSample> sample;
    if (SUCCEEDED(hr)) hr = MFCreateSample(&sample);
    if (SUCCEEDED(hr)) hr = sample->AddBuffer(buffer.Get());
    // The AAC encoder needs a time and a non-zero duration on every sample.
    const LONGLONG time = first * kUnitsPerSecond / kAudioRate;
    const LONGLONG end = (first + frames) * kUnitsPerSecond / kAudioRate;
    if (SUCCEEDED(hr)) hr = sample->SetSampleTime(time);
    if (SUCCEEDED(hr)) hr = sample->SetSampleDuration(std::max<LONGLONG>(end - time, 1));
    if (FAILED(hr)) return Failure("codec", "Can't build a sound sample", hr);
    hr = streams_->writer->WriteSample(streams_->audio, sample.Get());
    if (FAILED(hr)) return Failure(IoOr(hr, "codec"), "The sound was refused", hr);
  }
  return std::nullopt;
}

std::optional<VideoError> Mp4Writer::Finish() {
  if (!streams_ || finished_) return VideoError{"closed", "The writer is closed."};
  if (frames_written_ == 0) return VideoError{"invalid_argument", "No frames were added."};
  // The sound runs to the duration. If the caller stopped well short of it
  // (Dart's count can be one frame under the limit, which is harmless), the
  // missing frames are announced as a gap, as SendStreamTick's documentation
  // asks, so the sink keeps taking sound past the last picture instead of
  // waiting for video that never comes. Best effort: Finalize ends both
  // streams anyway.
  const int64_t limit = config_.FrameLimit();
  if (limit - frames_written_ >= config_.fps / 2) {
    for (int64_t index = frames_written_; index < limit; ++index) {
      if (auto error = PumpAudio(static_cast<double>(index + 1) / config_.fps)) return error;
      if (FAILED(streams_->writer->SendStreamTick(streams_->video,
                                                  index * kUnitsPerSecond / config_.fps))) {
        break;
      }
    }
  }
  if (auto error = PumpAudio(std::numeric_limits<double>::infinity())) return error;
  const HRESULT hr = streams_->writer->Finalize();
  if (FAILED(hr)) return Failure(IoOr(hr, "codec"), "Can't finish the MP4", hr);
  finished_ = true;
  Release();
  return std::nullopt;
}

void Mp4Writer::Abort() {
  Release();
  if (created_) DeleteWithRetry(config_.output);
}

void Mp4Writer::Release() {
  if (streams_ && streams_->writer && !finished_) {
    // Without Finalize the MP4 sink holds the file until it shuts down.
    ComPtr<IMFMediaSink> sink;
    if (SUCCEEDED(streams_->writer->GetServiceForStream(kMediaSink, GUID_NULL,
                                                        IID_PPV_ARGS(&sink))) &&
        sink) {
      sink->Shutdown();
    }
  }
  streams_.reset();
  audio_.reset();
}
