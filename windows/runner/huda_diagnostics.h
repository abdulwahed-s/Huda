#ifndef RUNNER_HUDA_DIAGNOSTICS_H_
#define RUNNER_HUDA_DIAGNOSTICS_H_

#include <windows.h>
#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>

#include <memory>
#include <map>
#include <string>
#include <vector>

class HudaDiagnostics {
 public:
  static void Install() noexcept;
  HudaDiagnostics(flutter::BinaryMessenger* messenger, HWND window);
  ~HudaDiagnostics();
  bool HandleMessage(UINT message);
 private:
  struct Worker;
  std::unique_ptr<Worker> worker_;
};

namespace huda_diag {
using Value = flutter::EncodableValue;
using Map = flutter::EncodableMap;
using List = flutter::EncodableList;
extern std::wstring directory;
extern uint64_t started_ticks;
int64_t NowMs() noexcept;
void CheckFilter() noexcept;
LONG TakeReplacements() noexcept;
LONG TakeWriteFailures() noexcept;
bool UsedPathFallback() noexcept;
bool EnsureInbox();
bool WriteAtomically(const std::wstring& path, const std::string& value);
struct LogAnchor {
  uint64_t id = 0;
  uint64_t time = 0;  // System/TimeCreated/@SystemTime as an exact FILETIME.
};
struct LogPage {
  LogAnchor end;
  std::vector<std::string> files;
  std::map<std::string, std::string> payloads;
  int skipped = 0;
  bool reset = false;
};
LogPage CollectApplicationLog(LogAnchor cursor, LogAnchor newest);
LogAnchor NewestEvent();
std::string RecoverEvent(const std::string& file);
Map DeviceSnapshot();
}  // namespace huda_diag

#endif
