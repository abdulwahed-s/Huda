#include "huda_diagnostics.h"
#include <flutter/standard_method_codec.h>
#include <roapi.h>
#include <cstdio>
#include <winrt/Windows.Data.Json.h>
#include <winrt/Windows.Foundation.Collections.h>
#ifdef HUDA_LAB
#include <intrin.h>
#endif

#include <algorithm>
#include <atomic>
#include <charconv>
#include <chrono>
#include <condition_variable>
#include <deque>
#include <filesystem>
#include <fstream>
#include <mutex>
#include <optional>
#include <stdexcept>
#include <thread>

namespace fs = std::filesystem;
using namespace huda_diag;
using namespace winrt::Windows::Data::Json;

namespace huda_diag {
bool WriteAtomically(const std::wstring& path, const std::string& value) {
  const auto tmp = path + L".tmp-" + std::to_wstring(GetCurrentProcessId()) + L"-" + std::to_wstring(GetCurrentThreadId());
  HANDLE f = CreateFileW(tmp.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (f == INVALID_HANDLE_VALUE) return false;
  DWORD written = 0;
  const bool ok = WriteFile(f, value.data(), static_cast<DWORD>(value.size()), &written, nullptr) &&
                  written == value.size() && FlushFileBuffers(f);
  CloseHandle(f);
  if (ok && MoveFileExW(tmp.c_str(), path.c_str(), MOVEFILE_REPLACE_EXISTING | MOVEFILE_WRITE_THROUGH)) return true;
  DeleteFileW(tmp.c_str());
  return false;
}
}  // namespace huda_diag

namespace {
constexpr UINT kReply = WM_APP + 0x65, kPing = WM_APP + 0x66;
constexpr char channel[] = "com.aw.huda/diagnostics";
constexpr size_t kRead = 256 * 1024;
constexpr uint64_t kEpoch = 116444736000000000ULL;
constexpr auto ledgerName = L"windows_cursor.json";
struct TooLarge {};
std::string ReadFileBytes(const fs::path& path, size_t limit) {
  std::error_code ec;
  const auto size = fs::file_size(path, ec);
  if (ec) throw std::runtime_error("size unavailable");
  if (size > limit) throw TooLarge{};
  std::ifstream in(path, std::ios::binary);
  std::string s(static_cast<size_t>(size), '\0');
  if (!in.read(s.data(), static_cast<std::streamsize>(size))) throw std::runtime_error("read failed");
  return s;
}
fs::path Root(const wchar_t* name) { return fs::path(directory) / name; }
std::optional<JsonObject> Load(const fs::path& path, size_t limit = kRead) {
  std::error_code ec;
  const bool present = fs::exists(path, ec);
  if (ec) throw std::runtime_error("file status unavailable");
  if (!present) return {};
  return JsonObject::Parse(winrt::to_hstring(ReadFileBytes(path, limit)));
}
void Save(const fs::path& path, const JsonObject& obj) {
  if (!WriteAtomically(path.wstring(), winrt::to_string(obj.Stringify()))) throw std::runtime_error("save failed");
}
void Number(JsonObject& obj, const wchar_t* key, int64_t n) { obj.Insert(key, JsonValue::CreateNumberValue(static_cast<double>(n))); }
void String(JsonObject& obj, const wchar_t* key, const std::string& s) { obj.Insert(key, JsonValue::CreateStringValue(winrt::to_hstring(s))); }
void Stat(JsonObject& obj, const wchar_t* key, int64_t amount = 1) {
  if (!amount) return;
  auto stats = obj.GetNamedObject(L"stats", JsonObject{});
  Number(stats, key, static_cast<int64_t>(stats.GetNamedNumber(key, 0)) + amount);
  obj.Insert(L"stats", stats);
}
Value Decode(const IJsonValue& v) {
  switch (v.ValueType()) {
    case JsonValueType::Boolean: return Value(v.GetBoolean());
    case JsonValueType::Number: return Value(static_cast<int64_t>(v.GetNumber()));
    case JsonValueType::String: return Value(winrt::to_string(v.GetString()));
    case JsonValueType::Object: {
      Map out;
      for (auto entry : v.GetObject()) out[Value(winrt::to_string(entry.Key()))] = Decode(entry.Value());
      return Value(std::move(out));
    }
    default: return Value();
  }
}
int64_t Integer(const Value& v) {
  if (auto p = std::get_if<int64_t>(&v)) return *p;
  if (auto p = std::get_if<int32_t>(&v)) return *p;
  return 0;
}
const Value& Field(const Map& args, const char* name) {
  static const Value empty;
  const auto it = args.find(Value(name));
  return it == args.end() ? empty : it->second;
}
bool RecordName(const std::string& s) {
  if (s.size() > 110 || s.size() < 10 || s.substr(s.size()-5) != ".json") return false;
  const auto dash = s.find('-');
  if (dash == std::string::npos || (s.substr(0, dash) != "dotnet" && s.substr(0, dash) != "seh" &&
      s.substr(0, dash) != "winevt" && s.substr(0, dash) != "hang")) return false;
  const auto numbers = s.substr(dash + 1, s.size() - dash - 6);
  return !numbers.empty() && numbers.find_first_not_of("0123456789-") == std::string::npos;
}
struct Entry { std::string name; fs::file_time_type time; uintmax_t size; };
std::vector<Entry> Entries(bool require_all = false) {
  std::vector<Entry> entries;
  std::error_code ec;
  fs::directory_iterator it(Root(L"inbox"), ec), end;
  if (ec) throw std::runtime_error("inbox unavailable");
  while (it != end) {
    const auto wide = it->path().filename().native();
    // Never ask the STL to transcode a foreign NTFS name. Our names are ASCII.
    if (wide.size() <= 110 && std::all_of(wide.begin(), wide.end(),
        [](wchar_t c) { return static_cast<unsigned>(c) < 128; })) {
      std::string name;
      for (const auto c : wide) name.push_back(static_cast<char>(c));
      if (RecordName(name) && fs::is_regular_file(it->symlink_status(ec)) && !ec) {
        const auto time = it->last_write_time(ec);
        if (!ec) {
          const auto size = it->file_size(ec);
          if (!ec) entries.push_back({name, time, size});
        }
      }
      if (require_all && ec && ec != std::errc::no_such_file_or_directory)
        throw std::runtime_error("inbox metadata unavailable");
    }
    it.increment(ec);
    if (ec) throw std::runtime_error("inbox enumeration unavailable");
  }
  std::sort(entries.begin(), entries.end(), [](const Entry& a, const Entry& b) {
    return a.time != b.time ? a.time < b.time : a.name < b.name;
  });
  return entries;
}
uint64_t CursorNumber(const JsonObject& state, const wchar_t* key) {
  const auto s = winrt::to_string(state.GetNamedString(key));
  uint64_t n = 0;
  const auto parsed = std::from_chars(s.data(), s.data() + s.size(), n);
  if (parsed.ec != std::errc{} || parsed.ptr != s.data() + s.size())
    throw std::runtime_error("invalid log cursor");
  return n;
}
void SetAnchor(JsonObject& state, const wchar_t* id, const wchar_t* time, const LogAnchor& anchor) {
  String(state, id, std::to_string(anchor.id));
  String(state, time, std::to_string(anchor.time));
}

// Events copied into the native inbox are staged at a high-water mark. Only
// ack of the entire stage advances the OS cursor. Partial ack survives restart.
void FinishStage(JsonObject& state) {
  if (state.HasKey(L"pending_end") && !state.GetNamedObject(L"pending").Size()) {
    state.Insert(L"cursor", state.Lookup(L"pending_end"));
    // An old pending batch can finish after upgrading. Its numeric cursor
    // without a matching timestamp must be treated as unverified.
    if (state.HasKey(L"pending_time")) {
      state.Insert(L"cursor_time", state.Lookup(L"pending_time"));
      state.Remove(L"pending_time");
    } else if (state.HasKey(L"cursor_time")) state.Remove(L"cursor_time");
    state.Remove(L"pending_end");
    state.Remove(L"pending");
  }
}
void RememberState(JsonArray& history, const JsonObject& old) {
  // Re-entering the constructor after the history write and before replacing
  // process_state sees the same row. Preserve genuinely conflicting versions.
  for (const auto& entry : history) {
    const auto row = entry.GetObject();
    if (row.GetNamedNumber(L"pid", 0) != old.GetNamedNumber(L"pid", 0) ||
        row.GetNamedString(L"start_ticks", L"") != old.GetNamedString(L"start_ticks", L"") ||
        row.Size() != old.Size()) continue;
    bool identical = true;
    for (const auto& field : old) {
      if (!row.HasKey(field.Key()) || row.Lookup(field.Key()).Stringify() != field.Value().Stringify()) {
        identical = false;
        break;
      }
    }
    if (identical) return;
  }
  history.Append(old);
  while (history.Size() > 32) history.RemoveAt(0);
}

bool Drop(JsonObject& state, const std::string& name) {
  if (!RecordName(name)) return true;
  std::error_code ec;
  fs::remove(Root(L"inbox") / fs::u8path(name), ec);
  if (ec) return false;
  if (state.HasKey(L"pending")) {
    auto p = state.GetNamedObject(L"pending");
    auto key = winrt::to_hstring(name);
    if (p.HasKey(key)) p.Remove(key);
  }
  return true;
}

class Store {
 public:
  Store() {
    if (!EnsureInbox()) throw std::runtime_error("directory unavailable");
    state_ = Load(Root(ledgerName), 2 * 1024 * 1024).value_or(JsonObject{});
    if (!state_.HasKey(L"batch")) Number(state_, L"batch", NowMs());
    if (UsedPathFallback()) Stat(state_, L"windows_path_fallback");
    auto old = Load(Root(L"process_state"));
    JsonArray history = state_.GetNamedArray(L"history", JsonArray{});
    if (old && (old->GetNamedNumber(L"pid", 0) != GetCurrentProcessId() ||
        old->GetNamedString(L"start_ticks", L"") != winrt::to_hstring(std::to_string(started_ticks)))) {
      RememberState(history, *old);
      state_.Insert(L"history", history);
    }
    Save(Root(ledgerName), state_);
    Number(current_, L"pid", GetCurrentProcessId());
    Number(current_, L"build", FLUTTER_VERSION_BUILD);
    String(current_, L"version", FLUTTER_VERSION);
    String(current_, L"start_ticks", std::to_string(started_ticks));
    if (started_ticks >= kEpoch) Number(current_, L"started_ms", (started_ticks - kEpoch) / 10000);
    SaveCurrent(false);
  }
  void SaveCurrent(bool clean) {
    Number(current_, L"updated_ms", NowMs());
    current_.Insert(L"clean_exit", JsonValue::CreateBooleanValue(clean));
    Save(Root(L"process_state"), current_);
  }
  Value Execute(const std::string& method, const Map& args) {
    if (method == "collectPending") return Collect();
    if (method == "deviceSnapshot") return Value(DeviceSnapshot());
    if (method == "diagnosticsDir") return Value(winrt::to_string(directory));
    if (method == "discardPending") {
      // Forget an offline cursor when the log can't be read. Next successful
      // collection seeds at newest, including records produced while disabled.
      auto next = JsonObject::Parse(state_.Stringify());
      for (const auto& e : Entries(true)) Retire(next, e.name);
      next.Insert(L"discard_claims", JsonValue::CreateBooleanValue(true));
      for (auto key : {L"pending", L"pending_end", L"pending_time", L"cursor",
                       L"cursor_time", L"stats", L"history"})
        if (next.HasKey(key)) next.Remove(key);
      Number(next, L"batch", static_cast<int64_t>(next.GetNamedNumber(L"batch")) + 1);
      CommitRetirements(next);
      return Value(true);
    }
    if (method == "ack") {
      auto next = JsonObject::Parse(state_.Stringify());
      if (auto files = std::get_if<List>(&Field(args,"files"))) for (const auto& each : *files)
        if (auto name = std::get_if<std::string>(&each)) Retire(next, *name);
      const auto batch = Integer(Field(args, "count_batch"));
      if (batch == static_cast<int64_t>(state_.GetNamedNumber(L"batch"))) {
        auto stats = next.GetNamedObject(L"stats", JsonObject{});
        if (auto counts = std::get_if<Map>(&Field(args, "stats"))) {
          for (const auto& entry : *counts) if (auto name = std::get_if<std::string>(&entry.first)) {
            auto key = winrt::to_hstring(*name);
            auto left = static_cast<int64_t>(stats.GetNamedNumber(key, 0)) - Integer(entry.second);
            if (left > 0) Number(stats, key.c_str(), left);
            else if (stats.HasKey(key)) stats.Remove(key);
          }
        }
        next.Insert(L"stats", stats);
        Number(next, L"batch", batch + 1);
      }
      CommitRetirements(next);
      return Value(true);
    }
    if (method == "setProcessState") {
      for (auto key : {"route","session_id"}) {
        auto k = winrt::to_hstring(key);
        if (auto s = std::get_if<std::string>(&Field(args,key))) String(current_, k.c_str(), s->substr(0,200));
        else if (current_.HasKey(k)) current_.Remove(k);
      }
      if (auto f = std::get_if<bool>(&Field(args,"foreground"))) current_.Insert(L"foreground", JsonValue::CreateBooleanValue(*f));
      SaveCurrent(false);
      return Value(static_cast<int32_t>(GetCurrentProcessId()));
    }
    if (method == "processInfo") return Value(Map{
      {Value("boot_time_ms"), Value(NowMs() - static_cast<int64_t>(GetTickCount64()))},
      {Value("debugger_attached"), Value(IsDebuggerPresent() != FALSE)}});
    if (method == "crashLoopHint") {
      List hints;
      for (const auto& e : Entries()) if (e.name.rfind("seh-",0) == 0) {
        unsigned long pid = 0;
        long long ms = 0;
        if (sscanf_s(e.name.c_str(), "seh-%lu-%lld.json", &pid, &ms) == 2 && pid && ms > 0)
          hints.emplace_back(Map{{Value("type"),Value("seh")},{Value("file"),Value(e.name)},
                               {Value("pid"),Value(static_cast<int64_t>(pid))},{Value("timestamp"),Value(ms)}});
      }
      return Value(hints);
    }
    return Value();
  }
 private:
  void Commit(const JsonObject& next) {
    Save(Root(ledgerName), next);
    state_ = next;
  }
  void CommitRetirements(JsonObject& next) {
    FinishStage(next);
    Commit(next);  // Positive ack, explicit discard or policy eviction precedes unlink.
    Cleanup();
  }
  static void Retire(JsonObject& state, const std::string& name) {
    if (!RecordName(name)) return;
    const auto key = winrt::to_hstring(name);
    auto receipts = state.GetNamedObject(L"receipts", JsonObject{});
    receipts.Insert(key, JsonValue::CreateBooleanValue(true));
    state.Insert(L"receipts", receipts);
    const auto pending = state.GetNamedObject(L"pending", JsonObject{});
    if (pending.HasKey(key)) pending.Remove(key);
  }
  void Cleanup() {
    if (!state_.HasKey(L"receipts") && !state_.HasKey(L"discard_claims")) return;
    auto next = JsonObject::Parse(state_.Stringify());
    const bool discard_claims = next.HasKey(L"discard_claims");
    if (discard_claims) {
      for (const auto* file : {L"windows_death_claims.json", L"windows_incident_members.json"}) {
        std::error_code ec;
        fs::remove(Root(file), ec);
        if (ec) throw std::runtime_error("incident history removal unavailable");
      }
      next.Remove(L"discard_claims");
    }
    auto receipts = next.GetNamedObject(L"receipts", JsonObject{});
    std::vector<winrt::hstring> removed;
    for (const auto& item : receipts)
      if (Drop(next, winrt::to_string(item.Key()))) removed.push_back(item.Key());
    if (removed.empty() && !discard_claims) return;
    for (const auto& key : removed) receipts.Remove(key);
    if (!receipts.Size() && next.HasKey(L"receipts")) next.Remove(L"receipts");
    Commit(next);
  }
  void RepairPending() {
    auto pending = state_.GetNamedObject(L"pending", JsonObject{});
    std::map<std::string, std::string> recovered;
    std::vector<std::string> expired;
    for (const auto& item : pending) {
      if (item.Value().ValueType() == JsonValueType::String) continue;
      const auto name = winrt::to_string(item.Key());
      if (!RecordName(name)) throw std::runtime_error("invalid staged filename");
      const auto path = Root(L"inbox") / std::wstring(item.Key());
      try {
        std::error_code ec;
        const bool present = fs::exists(path, ec);
        if (ec) continue;
        auto json = present ? ReadFileBytes(path, kRead) : RecoverEvent(name);
        // Only legacy filename-only stages can lose both copies. An exact OS
        // query must confirm removal or reuse before counting retention loss.
        if (!present && json.empty()) expired.push_back(name);
        else if (!json.empty()) recovered.emplace(name, std::move(json));
      } catch (...) { Stat(state_, L"windows_eventlog_unavailable"); }
    }
    if (!expired.empty() || !recovered.empty()) {
      auto next = JsonObject::Parse(state_.Stringify());
      auto copy = next.GetNamedObject(L"pending");
      for (const auto& row : recovered) String(copy, winrt::to_hstring(row.first).c_str(), row.second);
      for (const auto& file : expired) Retire(next, file);
      Stat(next, L"native_evicted", static_cast<int64_t>(expired.size()));
      CommitRetirements(next);
    }
    for (const auto& item : state_.GetNamedObject(L"pending", JsonObject{})) {
      if (item.Value().ValueType() != JsonValueType::String) continue;
      if (!RecordName(winrt::to_string(item.Key()))) throw std::runtime_error("invalid staged filename");
      const auto path = Root(L"inbox") / std::wstring(item.Key());
      std::error_code ec;
      if (!fs::exists(path, ec) && !ec &&
          !WriteAtomically(path.wstring(), winrt::to_string(item.Value().GetString())))
        Stat(state_, L"native_write_failures");
    }
  }
  Value Collect() {
    Cleanup();
    Stat(state_, L"handler_replaced", TakeReplacements());
    Stat(state_, L"native_write_failures", TakeWriteFailures());
    if (!state_.HasKey(L"pending_end")) {
      try {
        const auto newest = NewestEvent();
        if (!state_.HasKey(L"cursor")) SetAnchor(state_, L"cursor", L"cursor_time", newest);
        else {
          const LogAnchor cursor{CursorNumber(state_, L"cursor"),
                                state_.HasKey(L"cursor_time") ? CursorNumber(state_, L"cursor_time") : 0};
          const auto page = CollectApplicationLog(cursor, newest);
          if (page.reset) Stat(state_, L"windows_log_reset");
          Stat(state_, L"native_parse_failures", page.skipped);
          JsonObject pending;
          const auto receipts = state_.GetNamedObject(L"receipts", JsonObject{});
          for (const auto& record : page.payloads) {
            const auto key = winrt::to_hstring(record.first);
            if (!receipts.HasKey(key)) String(pending, key.c_str(), record.second);
          }
          state_.Insert(L"pending",pending);
          SetAnchor(state_, L"pending_end", L"pending_time", page.end);
          FinishStage(state_);
        }
      } catch (...) { Stat(state_, L"windows_eventlog_unavailable"); }
    }
    Save(Root(ledgerName), state_);  // Stage the complete projections before publishing inbox files.
    RepairPending();
    auto entries = Entries();
    const auto receipts = state_.GetNamedObject(L"receipts", JsonObject{});
    entries.erase(std::remove_if(entries.begin(), entries.end(), [&](const Entry& e) {
      return receipts.HasKey(winrt::to_hstring(e.name));
    }), entries.end());
    uintmax_t bytes = 0;
    for (const auto& e : entries) bytes += e.size;
    size_t i = 0;
    for (; i < entries.size() && (entries.size()-i > 50 || bytes > 2 * 1024 * 1024); ++i) {
      bytes -= entries[i].size;
    }
    if (i) {
      auto next = JsonObject::Parse(state_.Stringify());
      for (size_t j = 0; j < i; ++j) Retire(next, entries[j].name);
      Stat(next, L"native_evicted", static_cast<int64_t>(i));
      CommitRetirements(next);
    }
    Save(Root(ledgerName), state_);
    List records, history;
    size_t returned_bytes = 0;
    for (; i < entries.size() && records.size() < 50; ++i) {
      const auto& e = entries[i];
      Map item{{Value("file"), Value(e.name)}};
      try {
        auto json = ReadFileBytes(Root(L"inbox") / fs::u8path(e.name), kRead);
        if (returned_bytes + json.size() > 2 * 1024 * 1024) continue;
        returned_bytes += json.size();
        item[Value("json")] = Value(std::move(json));
      }
      catch (const TooLarge&) { /* Dart counts and acknowledges unreadable files. */ }
      catch (...) { continue; }
      records.emplace_back(std::move(item));
    }
    for (auto v : state_.GetNamedArray(L"history", JsonArray{})) history.push_back(Decode(v));
    history.push_back(Decode(current_));  // A recovered hang can be collected in the same run.
    return Value(Map{{Value("records"),Value(records)}, {Value("process_states"), Value(history)},
        {Value("stats"), Decode(state_.GetNamedObject(L"stats", JsonObject{}))},
        {Value("count_batch"), Value(static_cast<int64_t>(state_.GetNamedNumber(L"batch")))}});
  }
  JsonObject state_;
  JsonObject current_;
};

uint64_t ActiveMs() {
  ULONGLONG ticks = 0;
  // Excludes sleep and hibernation. A laptop waking up isn't a platform hang.
  // https://learn.microsoft.com/windows/win32/api/realtimeapiset/nf-realtimeapiset-queryunbiasedinterrupttime
  return QueryUnbiasedInterruptTime(&ticks) ? ticks / 10000 : 0;
}
#ifdef HUDA_LAB
constexpr UINT kLab = WM_APP + 0x67;
__declspec(noinline) int Recurse(volatile int* depth) {
  volatile char stack[2048]{};
  const auto i = static_cast<unsigned>(*depth) % sizeof(stack);
  stack[i] = static_cast<char>(*depth);
  ++*depth;
  // An indirect volatile call prevents tail-recursion elimination.
  int (*volatile recurse)(volatile int*) = Recurse;
  return recurse(depth) + stack[i];
}
void Trigger(int mode) {
  switch (mode) {
    case 1: { volatile uintptr_t zero = 0; *reinterpret_cast<volatile int*>(zero) = 1; break; }
    case 2: __fastfail(7);
    case 3: { volatile int n = 0; Recurse(&n); break; }
    case 4: Sleep(10000); break;
  }
}
#endif
}  // namespace

struct HudaDiagnostics::Worker {
  using Bytes = std::vector<uint8_t>;
  struct Message { Bytes bytes; flutter::BinaryReply reply; };
  flutter::BinaryMessenger* messenger;
  HWND window;
  std::mutex lock;
  std::condition_variable cv;
  std::deque<Message> jobs, replies;
  bool stopping = false;
  std::atomic<bool> ping_pending{false};
  std::thread io, watchdog;
#ifdef HUDA_LAB
  std::atomic<int> lab{0};
#endif
  Worker(flutter::BinaryMessenger* m, HWND w) : messenger(m), window(w) {
    CheckFilter();
    try {
      io = std::thread([this]{ Run(); });
      watchdog = std::thread([this]{ Watch(); });
      messenger->SetMessageHandler(channel, [this](const uint8_t* data, size_t n, flutter::BinaryReply reply) {
        if (!data || n > 64 * 1024) { reply(nullptr, 0); return; }
        { std::lock_guard<std::mutex> guard(lock); jobs.push_back({Bytes(data, data+n), std::move(reply)}); }
        cv.notify_all();
      });
    } catch (...) { Stop(); throw; }
  }
  void Stop() {
    { std::lock_guard<std::mutex> guard(lock); stopping = true; }
    cv.notify_all();
    if (watchdog.joinable()) watchdog.join();
    if (io.joinable()) io.join();
  }
  ~Worker() {
    messenger->SetMessageHandler(channel, nullptr);
    Stop();
    Deliver();
  }
  void Deliver() {
    std::deque<Message> ready;
    { std::lock_guard<std::mutex> guard(lock); ready.swap(replies); }
    for (auto& each : ready) each.reply(each.bytes.empty() ? nullptr : each.bytes.data(), each.bytes.size());
  }
  void Watch() {
    uint64_t began = 0;
    bool reported = false;
    std::unique_lock<std::mutex> guard(lock);
    while (!cv.wait_for(guard, std::chrono::seconds(1), [this]{ return stopping; })) {
      guard.unlock();
      const auto now = ActiveMs();
      // A disabled owner during a modal dialog and a background/minimized app
      // are ineligible. Modal message loops that pump the ping remain healthy.
      if (!now || !IsWindowEnabled(window) || IsIconic(window) || GetForegroundWindow() != window) {
        began = 0; reported = false; ping_pending.store(false);
      } else if (!ping_pending.exchange(true)) {
        began = now; reported = false;
        if (!PostMessageW(window, kPing, 0, 0)) { began = 0; ping_pending.store(false); }
      } else if (began && !reported && now >= began + 5000) {
        try {
          const auto pid = GetCurrentProcessId();
          const int64_t duration = static_cast<int64_t>(now - began), at = NowMs() - duration;
          const auto file = L"hang-" + std::to_wstring(pid) + L"-" + std::to_wstring(at) + L".json";
          const std::string json = "{\"type\":\"windows_hang\",\"process\":\"huda.exe\",\"pid\":" + std::to_string(pid) +
              ",\"timestamp\":" + std::to_string(at) + ",\"duration_ms\":" + std::to_string(duration) +
              ",\"start_ticks_decimal\":\"" + std::to_string(started_ticks) + "\",\"build\":" +
              std::to_string(FLUTTER_VERSION_BUILD) + ",\"version\":\"" FLUTTER_VERSION "\"}";
          reported = EnsureInbox() && WriteAtomically((Root(L"inbox") / file).wstring(), json);
        } catch (...) {}
      }
      guard.lock();
    }
  }
  void Run() {
    const HRESULT apartment = RoInitialize(RO_INIT_MULTITHREADED);
    const auto& codec = flutter::StandardMethodCodec::GetInstance();
    std::unique_ptr<Store> store;
    while (true) {
      Message msg;
      {
        std::unique_lock<std::mutex> guard(lock);
        cv.wait(guard,[this]{ return stopping || !jobs.empty(); });
        if (jobs.empty()) break;
        msg = std::move(jobs.front()); jobs.pop_front();
      }
      std::unique_ptr<Bytes> result;
      try {
        if (FAILED(apartment)) throw std::runtime_error("COM unavailable");
        auto call = codec.DecodeMethodCall(msg.bytes);
        if (!call) throw std::invalid_argument("invalid method");
        const Map empty;
        const auto* args = call->arguments() ? std::get_if<Map>(call->arguments()) : nullptr;
        const auto& method = call->method_name();
        Value value;
#ifdef HUDA_LAB
        if (method == "labTrigger") {
          const auto mode = args ? std::get_if<std::string>(&Field(*args, "mode")) : nullptr;
          int n = !mode ? 0 : *mode == "null_write" ? 1 : *mode == "fastfail" ? 2 :
                  *mode == "stack_overflow" ? 3 : *mode == "hang" ? 4 : 0;
          lab.store(n);
          value = Value(n && PostMessageW(window, kLab, 0, 0));
        } else
#endif
        if (method == "diagnosticsDir") {
          value = directory.empty() ? Value() : Value(winrt::to_string(directory));
        } else {
          if (!store) store = std::make_unique<Store>();
          value = store->Execute(method, args ? *args : empty);
        }
        result = codec.EncodeSuccessEnvelope(&value);
      } catch (...) { result = codec.EncodeErrorEnvelope("diagnostics_unavailable", "Windows diagnostics unavailable"); }
      { std::lock_guard<std::mutex> guard(lock); replies.push_back({std::move(*result), std::move(msg.reply)}); }
      PostMessageW(window, kReply, 0, 0);
    }
    if (store) { try { store->SaveCurrent(true); } catch (...) {} }
    store.reset();
    if (SUCCEEDED(apartment)) RoUninitialize();
  }
};

HudaDiagnostics::HudaDiagnostics(flutter::BinaryMessenger* messenger, HWND window)
    : worker_(std::make_unique<Worker>(messenger, window)) {}
HudaDiagnostics::~HudaDiagnostics() = default;
bool HudaDiagnostics::HandleMessage(UINT message) {
  if (message == kPing) { worker_->ping_pending.store(false); return true; }
  if (message == kReply) { worker_->Deliver(); return true; }
#ifdef HUDA_LAB
  if (message == kLab) { Trigger(worker_->lab.exchange(0)); return true; }
#endif
  return false;
}
