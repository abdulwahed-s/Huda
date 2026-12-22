#include "flutter_window.h"

#include <windows.h>
#include <wincodec.h>
#include <wrl/client.h>
#include <cstring>

#pragma comment(lib, "windowscodecs.lib")

#include <flutter/standard_method_codec.h>
#include <knownfolders.h>
#include <shlobj.h>

#include <algorithm>
#include <cstdint>
#include <cwchar>
#include <memory>
#include <optional>
#include <string>
#include <system_error>
#include <thread>
#include <vector>

namespace {

using flutter::EncodableMap;
using flutter::EncodableValue;

std::wstring Utf8ToWide(const std::string& text) {
  if (text.empty()) return std::wstring();
  const int size = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, text.data(),
                                       static_cast<int>(text.size()), nullptr, 0);
  if (size <= 0) return std::wstring();
  std::wstring wide(size, L'\0');
  MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, text.data(),
                      static_cast<int>(text.size()), wide.data(), size);
  return wide;
}

std::string WideToUtf8(const std::wstring& text) {
  if (text.empty()) return std::string();
  const int size = WideCharToMultiByte(CP_UTF8, 0, text.data(), static_cast<int>(text.size()),
                                       nullptr, 0, nullptr, nullptr);
  std::string utf8(size, '\0');
  WideCharToMultiByte(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), utf8.data(), size,
                      nullptr, nullptr);
  return utf8;
}

// Characters Windows doesn't allow in file names become underscores; trailing
// dots and spaces, which Windows drops, are trimmed.
std::wstring Sanitize(std::wstring name) {
  for (auto& c : name) {
    if (c < 32 || wcschr(L"<>:\"/\\|?*", c) != nullptr) c = L'_';
  }
  while (!name.empty() && (name.back() == L'.' || name.back() == L' ')) name.pop_back();
  if (name.size() > 120) name.resize(120);
  return name;
}

std::optional<std::wstring> DownloadsFolder() {
  PWSTR path = nullptr;
  const HRESULT hr = SHGetKnownFolderPath(FOLDERID_Downloads, KF_FLAG_CREATE, nullptr, &path);
  std::optional<std::wstring> folder;
  if (SUCCEEDED(hr) && path != nullptr) folder = std::wstring(path);
  CoTaskMemFree(path);
  return folder;
}

// Writes [bytes] to a new file: CREATE_NEW never replaces one, so a taken
// name moves on to the next "(n)".
std::optional<std::string> Save(const std::vector<uint8_t>& bytes, const std::wstring& name) {
  const auto folder = DownloadsFolder();
  if (!folder) return "The Downloads folder is unavailable.";
  for (int index = 1; index < 1000; index++) {
    std::wstring path = *folder + L"\\" + name;
    if (index > 1) path += L" (" + std::to_wstring(index) + L")";
    path += L".png";
    HANDLE file = CreateFileW(path.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_NEW,
                              FILE_ATTRIBUTE_NORMAL, nullptr);
    if (file == INVALID_HANDLE_VALUE) {
      if (GetLastError() == ERROR_FILE_EXISTS) continue;
      return "Could not create " + WideToUtf8(path) + ".";
    }
    DWORD written = 0;
    const BOOL ok = WriteFile(file, bytes.data(), static_cast<DWORD>(bytes.size()), &written,
                              nullptr);
    CloseHandle(file);
    if (!ok || written != bytes.size()) {
      DeleteFileW(path.c_str());
      return "Could not write " + WideToUtf8(path) + ".";
    }
    return std::nullopt;
  }
  return "Too many files with this name in Downloads.";
}

// Videos\Huda, created when missing. Images go to Downloads; finished videos
// get their own place in the Videos library, like Movies/Huda on Android.
std::optional<std::wstring> HudaVideosFolder() {
  PWSTR path = nullptr;
  const HRESULT hr = SHGetKnownFolderPath(FOLDERID_Videos, KF_FLAG_CREATE, nullptr, &path);
  std::optional<std::wstring> folder;
  if (SUCCEEDED(hr) && path != nullptr) folder = std::wstring(path) + L"\\Huda";
  CoTaskMemFree(path);
  if (!folder) return std::nullopt;
  CreateDirectoryW(folder->c_str(), nullptr);  // Already there is fine; checked below.
  const DWORD attributes = GetFileAttributesW(folder->c_str());
  if (attributes == INVALID_FILE_ATTRIBUTES || !(attributes & FILE_ATTRIBUTE_DIRECTORY)) {
    return std::nullopt;
  }
  return folder;
}

std::string LastErrorText(const char* what, const std::wstring& path) {
  return std::string(what) + " " + WideToUtf8(path) + " (error " +
         std::to_string(GetLastError()) + ").";
}

// Copies the MP4 at [source] into [folder] as "<name>.mp4", or "<name> (n).mp4"
// beside a taken one. The copy goes to a ".part" file in the same folder
// (not a video to Photos or Explorer), is checked (same size, flushed to disk) and only then
// renamed, so the library never shows half a video and success means the
// whole file is there. Runs on a worker thread: a whole-surah film is
// hundreds of MB.
std::optional<std::string> SaveVideoFile(const std::wstring& source, const std::wstring& folder,
                                         const std::wstring& name) {
  WIN32_FILE_ATTRIBUTE_DATA info{};
  if (!GetFileAttributesExW(source.c_str(), GetFileExInfoStandard, &info) ||
      (info.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY)) {
    return LastErrorText("Can't read", source);
  }
  const uint64_t size = (static_cast<uint64_t>(info.nFileSizeHigh) << 32) | info.nFileSizeLow;
  if (size == 0) return "The video " + WideToUtf8(source) + " is empty.";

  const std::wstring partial = folder + L"\\" + name + L"." +
                               std::to_wstring(GetCurrentProcessId()) + L"-" +
                               std::to_wstring(GetCurrentThreadId()) + L"-" +
                               std::to_wstring(GetTickCount64()) + L".part";
  if (!CopyFileExW(source.c_str(), partial.c_str(), nullptr, nullptr, nullptr,
                   COPY_FILE_FAIL_IF_EXISTS)) {
    const DWORD error = GetLastError();
    // A name clash means the file isn't ours; anything else may have left a stub.
    if (error != ERROR_FILE_EXISTS && error != ERROR_ALREADY_EXISTS) DeleteFileW(partial.c_str());
    SetLastError(error);
    return LastErrorText("Could not copy the video to", partial);
  }

  // Verify before claiming success: the size matches and the bytes are on disk.
  bool verified = false;
  HANDLE file = CreateFileW(partial.c_str(), GENERIC_READ | GENERIC_WRITE, 0, nullptr,
                            OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (file != INVALID_HANDLE_VALUE) {
    LARGE_INTEGER copied{};
    verified = GetFileSizeEx(file, &copied) && static_cast<uint64_t>(copied.QuadPart) == size &&
               FlushFileBuffers(file);
    CloseHandle(file);
  }
  if (!verified) {
    DeleteFileW(partial.c_str());
    return "The copy of the video in " + WideToUtf8(folder) + " didn't check out.";
  }

  // MoveFileExW without REPLACE_EXISTING never overwrites: a taken name moves
  // on to the next "(n)". Same folder, so the rename is atomic.
  for (int index = 1; index < 1000; index++) {
    std::wstring path = folder + L"\\" + name;
    if (index > 1) path += L" (" + std::to_wstring(index) + L")";
    path += L".mp4";
    if (MoveFileExW(partial.c_str(), path.c_str(), MOVEFILE_WRITE_THROUGH)) return std::nullopt;
    const DWORD error = GetLastError();
    if (error == ERROR_ALREADY_EXISTS || error == ERROR_FILE_EXISTS) continue;
    DeleteFileW(partial.c_str());
    SetLastError(error);
    return LastErrorText("Could not name", path);
  }
  DeleteFileW(partial.c_str());
  return "Too many videos with this name in " + WideToUtf8(folder) + ".";
}

using Microsoft::WRL::ComPtr;

// Movable memory remains ours until Windows accepts the corresponding format.
struct ClipBlock {
  HGLOBAL handle = nullptr;
  ~ClipBlock() { if (handle) GlobalFree(handle); }

  bool Publish(UINT format) {
    if (!format || !SetClipboardData(format, handle)) return false;
    handle = nullptr;
    return true;
  }
};

bool MakeDib(IWICImagingFactory* factory, const std::vector<uint8_t>& png, ClipBlock& dib) {
  ComPtr<IWICStream> stream;
  ComPtr<IWICBitmapDecoder> decoder;
  ComPtr<IWICBitmapFrameDecode> frame;
  ComPtr<IWICFormatConverter> converter;
  GUID format{};
  UINT width = 0, height = 0;
  if (png.empty() || png.size() > MAXDWORD ||
      FAILED(factory->CreateStream(&stream)) ||
      FAILED(stream->InitializeFromMemory(const_cast<BYTE*>(png.data()),
                                          static_cast<DWORD>(png.size()))) ||
      FAILED(factory->CreateDecoderFromStream(stream.Get(), nullptr,
                                              WICDecodeMetadataCacheOnLoad, &decoder)) ||
      FAILED(decoder->GetContainerFormat(&format)) || format != GUID_ContainerFormatPng ||
      FAILED(decoder->GetFrame(0, &frame)) || FAILED(frame->GetSize(&width, &height)) ||
      !width || !height || static_cast<uint64_t>(width) * height > 32000000 ||
      FAILED(factory->CreateFormatConverter(&converter)) ||
      FAILED(converter->Initialize(frame.Get(), GUID_WICPixelFormat24bppBGR,
                                   WICBitmapDitherTypeNone, nullptr, 0,
                                   WICBitmapPaletteTypeCustom))) return false;

  // The exported page already includes its opaque ground. CF_DIB has no file header.
  const UINT stride = (width * 3 + 3) & ~3u;
  const UINT bytes = stride * height;
  dib.handle = GlobalAlloc(GHND, sizeof(BITMAPINFOHEADER) + bytes);
  if (!dib.handle) return false;
  auto* header = static_cast<BITMAPINFOHEADER*>(GlobalLock(dib.handle));
  if (!header) return false;
  header->biSize = sizeof(BITMAPINFOHEADER);
  header->biWidth = static_cast<LONG>(width);
  header->biHeight = static_cast<LONG>(height);
  header->biPlanes = 1;
  header->biBitCount = 24;
  header->biCompression = BI_RGB;
  header->biSizeImage = bytes;
  auto* rows = reinterpret_cast<BYTE*>(header + 1);
  const bool ok = SUCCEEDED(converter->CopyPixels(nullptr, stride, bytes, rows));
  if (ok) {
    for (UINT y = 0; y < height / 2; ++y) {
      auto* top = rows + y * stride;
      std::swap_ranges(top, top + stride, rows + (height - 1 - y) * stride);
    }
  }
  GlobalUnlock(dib.handle);
  return ok;
}

const char* CopyImage(HWND owner, const std::vector<uint8_t>& png) {
  ComPtr<IWICImagingFactory> factory;
  if (!IsWindow(owner) || FAILED(CoCreateInstance(CLSID_WICImagingFactory, nullptr,
      CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&factory)))) return "unsupported";
  ClipBlock dib, original;
  if (!MakeDib(factory.Get(), png, dib)) return "decode";
  original.handle = GlobalAlloc(GMEM_MOVEABLE, png.size());
  void* dest = original.handle ? GlobalLock(original.handle) : nullptr;
  if (!dest) return "write";
  std::memcpy(dest, png.data(), png.size());
  GlobalUnlock(original.handle);
  const UINT format = RegisterClipboardFormatW(L"PNG");
  if (!OpenClipboard(owner)) return "busy";
  bool accepted = false;
  if (EmptyClipboard()) {
    accepted = original.Publish(format);
    accepted = dib.Publish(CF_DIB) || accepted;
  }
  if (!CloseClipboard()) return "unconfirmed";
  return accepted ? nullptr : "write";
}

using VideoResult = std::unique_ptr<flutter::MethodResult<EncodableValue>>;

// `saveVideo {path, name}`: `true` once the MP4 is copied and verified in
// Videos\Huda; `invalid_arguments` or `save_failed` otherwise (the codes the
// other platforms use). The copy runs on its own thread; the client wrapper's
// reply may be sent from any thread and is dropped if the engine is gone.
void SaveVideo(const flutter::MethodCall<EncodableValue>& call, VideoResult result) {
  const auto* arguments = std::get_if<EncodableMap>(call.arguments());
  const std::string* path = nullptr;
  const std::string* name = nullptr;
  if (arguments != nullptr) {
    auto found = arguments->find(EncodableValue("path"));
    if (found != arguments->end()) path = std::get_if<std::string>(&found->second);
    found = arguments->find(EncodableValue("name"));
    if (found != arguments->end()) name = std::get_if<std::string>(&found->second);
  }
  std::wstring source = path ? Utf8ToWide(*path) : std::wstring();
  std::wstring file_name = name ? Sanitize(Utf8ToWide(*name)) : std::wstring();
  const DWORD attributes = source.empty() ? INVALID_FILE_ATTRIBUTES
                                          : GetFileAttributesW(source.c_str());
  if (file_name.empty() || attributes == INVALID_FILE_ATTRIBUTES ||
      (attributes & FILE_ATTRIBUTE_DIRECTORY)) {
    result->Error("invalid_arguments", "saveVideo needs an MP4 path and a name.");
    return;
  }
  auto folder = HudaVideosFolder();
  if (!folder) {
    result->Error("save_failed", "The Videos folder is unavailable.");
    return;
  }
  auto shared = std::make_shared<VideoResult>(std::move(result));
  try {
    std::thread([shared, from = std::move(source), into = std::move(*folder),
                 as = std::move(file_name)]() {
      if (const auto error = SaveVideoFile(from, into, as)) {
        (*shared)->Error("save_failed", *error);
      } else {
        (*shared)->Success(EncodableValue(true));
      }
    }).detach();
  } catch (const std::system_error&) {
    (*shared)->Error("save_failed", "Could not start the copy.");
  }
}

}  // namespace

std::unique_ptr<flutter::MethodChannel<EncodableValue>>
RegisterGalleryChannel(flutter::BinaryMessenger* messenger, HWND owner) {
  auto channel = std::make_unique<flutter::MethodChannel<EncodableValue>>(
      messenger, "com.aw.huda/gallery", &flutter::StandardMethodCodec::GetInstance());
  channel->SetMethodCallHandler(
      [owner](const flutter::MethodCall<EncodableValue>& call,
              std::unique_ptr<flutter::MethodResult<EncodableValue>> result) {
        if (call.method_name() == "capabilities") {
          ComPtr<IWICImagingFactory> factory;
          const bool supported = IsWindow(owner) && SUCCEEDED(CoCreateInstance(
              CLSID_WICImagingFactory, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&factory)));
          result->Success(EncodableValue(EncodableMap{
              {EncodableValue("copyImage"), EncodableValue(supported)},
              {EncodableValue("setWallpaper"), EncodableValue(false)}}));
          return;
        }
        if (call.method_name() == "saveVideo") {
          SaveVideo(call, std::move(result));
          return;
        }
        const bool copying = call.method_name() == "copyImage";
        if (!copying && call.method_name() != "saveImage") {
          result->NotImplemented();
          return;
        }
        const auto* arguments = std::get_if<EncodableMap>(call.arguments());
        const std::vector<uint8_t>* bytes = nullptr;
        const std::string* name = nullptr;
        if (arguments != nullptr) {
          auto found = arguments->find(EncodableValue("bytes"));
          if (found != arguments->end()) bytes = std::get_if<std::vector<uint8_t>>(&found->second);
          found = arguments->find(EncodableValue("name"));
          if (found != arguments->end()) name = std::get_if<std::string>(&found->second);
        }
        if (copying) {
          if (const char* error = bytes ? CopyImage(owner, *bytes) : "decode") {
            result->Error(error, "Image copy failed.");
          } else {
            result->Success(EncodableValue(true));
          }
          return;
        }
        const std::wstring file_name = name ? Sanitize(Utf8ToWide(*name)) : std::wstring();
        if (bytes == nullptr || bytes->empty() || file_name.empty()) {
          result->Error("invalid_arguments", "saveImage needs bytes and a name.");
          return;
        }
        if (const auto error = Save(*bytes, file_name)) {
          result->Error("save_failed", *error);
          return;
        }
        result->Success(EncodableValue(true));
      });
  return channel;
}
