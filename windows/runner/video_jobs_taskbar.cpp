#include "video_jobs_taskbar.h"

#include <flutter/standard_method_codec.h>

#include <algorithm>
#include <cstdint>
#include <variant>

namespace {
constexpr char kChannel[] = "com.aw.huda/video_jobs";
constexpr ULONGLONG kTotal = 1000;

const flutter::EncodableValue* Find(const flutter::EncodableMap& map, const char* key) {
  const auto found = map.find(flutter::EncodableValue(key));
  return found == map.end() ? nullptr : &found->second;
}

std::string Text(const flutter::EncodableMap& map, const char* key) {
  const auto* value = Find(map, key);
  if (value == nullptr) return {};
  if (const auto* text = std::get_if<std::string>(value)) return *text;
  return {};
}

int64_t Number(const flutter::EncodableMap& map, const char* key, int64_t fallback) {
  const auto* value = Find(map, key);
  if (value == nullptr) return fallback;
  if (const auto* small = std::get_if<int32_t>(value)) return *small;
  if (const auto* large = std::get_if<int64_t>(value)) return *large;
  return fallback;
}
}  // namespace

VideoJobsTaskbar::VideoJobsTaskbar(flutter::BinaryMessenger* messenger, HWND window)
    : window_(window), button_created_(RegisterWindowMessageW(L"TaskbarButtonCreated")) {
  channel_ = std::make_unique<flutter::MethodChannel<Value>>(
      messenger, kChannel, &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<Value>& call,
             std::unique_ptr<flutter::MethodResult<Value>> result) {
        const auto& method = call.method_name();
        const auto* arguments = std::get_if<flutter::EncodableMap>(call.arguments());
        if (method == "begin") {
          error_ = false;
          result->Success(Value(true));
        } else if (method == "surface") {
          if (arguments != nullptr) Surface(*arguments);
          result->Success();
        } else if (method == "end") {
          if (!error_) Clear();
          result->Success();
        } else if (method == "liveActivity") {
          result->Success(Value(false));
        } else if (method == "update" || method == "dismiss" || method == "dismissSurface" ||
                   method == "backgroundTask" || method == "pendingOpen") {
          result->Success();
        } else {
          result->NotImplemented();
        }
      });
}

VideoJobsTaskbar::~VideoJobsTaskbar() {
  if (channel_) channel_->SetMethodCallHandler(nullptr);
  if (list_ != nullptr) {
    if (IsWindow(window_)) list_->SetProgressState(window_, TBPF_NOPROGRESS);
    Release();
  }
}

void VideoJobsTaskbar::HandleMessage(UINT message, WPARAM wparam) {
  if (button_created_ != 0 && message == button_created_) {
    // The old object spoke to the Explorer that is gone.
    Release();
    if (state_ != TBPF_NOPROGRESS) Apply();
    return;
  }
  if (message == WM_ACTIVATE && LOWORD(wparam) != WA_INACTIVE && error_) {
    error_ = false;
    Clear();
  }
}

ITaskbarList3* VideoJobsTaskbar::List() {
  if (list_ != nullptr || list_failed_) return list_;
  ITaskbarList3* list = nullptr;
  if (FAILED(CoCreateInstance(CLSID_TaskbarList, nullptr, CLSCTX_INPROC_SERVER,
                              IID_PPV_ARGS(&list))) ||
      list == nullptr) {
    // No taskbar (Server Core, some kiosks): progress lives in the app only.
    list_failed_ = true;
    return nullptr;
  }
  if (FAILED(list->HrInit())) {
    list->Release();
    list_failed_ = true;
    return nullptr;
  }
  list_ = list;
  return list_;
}

void VideoJobsTaskbar::Surface(const flutter::EncodableMap& arguments) {
  const auto stage = Text(arguments, "stage");
  const auto progress = Number(arguments, "progress", -1);
  const auto value = static_cast<ULONGLONG>(std::clamp<int64_t>(progress, 0, static_cast<int64_t>(kTotal)));
  error_ = stage == "failed";
  if (stage == "making") {
    Show(progress < 0 ? TBPF_INDETERMINATE : TBPF_NORMAL, value);
  } else if (stage == "waiting" || stage == "preparing") {
    Show(TBPF_INDETERMINATE, 0);
  } else if (stage == "paused") {
    // The bar keeps its place, in the paused colour.
    Show(TBPF_PAUSED, value);
  } else if (stage == "failed") {
    Show(TBPF_ERROR, kTotal);
  } else {
    // done, cancelled
    Clear();
  }
}

void VideoJobsTaskbar::Clear() { Show(TBPF_NOPROGRESS, 0); }

void VideoJobsTaskbar::Show(TBPFLAG state, ULONGLONG value) {
  // Kept even without a taskbar: Explorer may be restarting.
  state_ = state;
  value_ = value;
  if (state == TBPF_NOPROGRESS && list_ == nullptr) return;
  Apply();
}

void VideoJobsTaskbar::Apply() {
  ITaskbarList3* list = List();
  if (list == nullptr || !IsWindow(window_)) return;
  // SetProgressValue turns an indeterminate bar into a normal one, so the
  // state goes last.
  if (state_ != TBPF_NOPROGRESS && state_ != TBPF_INDETERMINATE) {
    list->SetProgressValue(window_, value_, kTotal);
  }
  list->SetProgressState(window_, state_);
}

void VideoJobsTaskbar::Release() {
  if (list_ != nullptr) list_->Release();
  list_ = nullptr;
  list_failed_ = false;
}
