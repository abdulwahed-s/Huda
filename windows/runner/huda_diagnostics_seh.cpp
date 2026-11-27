#define PSAPI_VERSION 2
#include "huda_diagnostics.h"
#include <psapi.h>
#include <shlobj.h>

#include <charconv>
#include <cstdio>
#include <cstring>
#include <iterator>

namespace huda_diag {
std::wstring directory;
uint64_t started_ticks = 0;
namespace {
constexpr uint64_t kEpoch = 116444736000000000ULL;
HANDLE wake = nullptr, done = nullptr;
LPTOP_LEVEL_EXCEPTION_FILTER previous = nullptr;
volatile LONG busy = 0, replaced = 0, failures = 0;
bool fallback = false;
CONTEXT fault_context{};
DWORD code = 0, tid = 0;
wchar_t parent[32768]{}, root[32768]{}, inbox[32768]{};
uint64_t Ticks(FILETIME t) {
  return (static_cast<uint64_t>(t.dwHighDateTime) << 32) | t.dwLowDateTime;
}
bool Mkdir(const wchar_t* path) {
  return CreateDirectoryW(path, nullptr) || GetLastError() == ERROR_ALREADY_EXISTS;
}

// The writer uses fixed buffers and never calls the loader for a module handle.
// K32GetMappedFileNameW resolves a mapped view through the memory manager.
// https://learn.microsoft.com/windows/win32/api/psapi/nf-psapi-getmappedfilenamew
struct Buffer {
  char data[49152]{};
  size_t used = 0;
  bool ok = true;
  void Add(const char* s) {
    const size_t n = strlen(s);
    if (n >= sizeof(data) - used) { ok = false; return; }
    memcpy(data + used, s, n);
    used += n;
  }
  void Number(uint64_t n, int radix = 10) {
    char v[32]{};
    const auto r = std::to_chars(v, v + sizeof(v) - 1, n, radix);
    if (r.ec != std::errc{}) { ok = false; return; }
    Add(v);
  }
};

bool Read(uintptr_t address, void* out, size_t count) {
  SIZE_T read = 0;
  return ReadProcessMemory(GetCurrentProcess(), reinterpret_cast<void*>(address),
                           out, count, &read) && read == count;
}

// AddressOfRawData is an RVA in the *mapped image*. Never trust file offsets or
// read the PDB filename following the fixed RSDS GUID + age.
// https://learn.microsoft.com/windows/win32/debug/pe-format#debug-directory-image-only
void CodeView(uintptr_t base, Buffer& b) {
  IMAGE_DOS_HEADER dos{};
  IMAGE_NT_HEADERS64 nt{};
  if (!Read(base, &dos, sizeof(dos)) || dos.e_magic != IMAGE_DOS_SIGNATURE ||
      dos.e_lfanew <= 0 || dos.e_lfanew > 1024 * 1024 ||
      !Read(base + dos.e_lfanew, &nt, sizeof(nt)) || nt.Signature != IMAGE_NT_SIGNATURE ||
      nt.FileHeader.SizeOfOptionalHeader < sizeof(IMAGE_OPTIONAL_HEADER64) ||
      nt.OptionalHeader.Magic != IMAGE_NT_OPTIONAL_HDR64_MAGIC ||
      nt.OptionalHeader.NumberOfRvaAndSizes <= IMAGE_DIRECTORY_ENTRY_DEBUG) return;
  const auto limit = nt.OptionalHeader.SizeOfImage;
  const auto dir = nt.OptionalHeader.DataDirectory[IMAGE_DIRECTORY_ENTRY_DEBUG];
  if (dir.VirtualAddress == 0 || dir.VirtualAddress >= limit ||
      dir.Size > limit - dir.VirtualAddress ||
      dir.Size % sizeof(IMAGE_DEBUG_DIRECTORY) != 0) return;
  for (size_t i = 0; i < dir.Size / sizeof(IMAGE_DEBUG_DIRECTORY) && i < 128; ++i) {
    IMAGE_DEBUG_DIRECTORY entry{};
    struct Rsds { DWORD signature; GUID guid; DWORD age; } rsds{};
    static_assert(sizeof(Rsds) == 24);
    if (!Read(base + dir.VirtualAddress + i * sizeof(entry), &entry, sizeof(entry))) return;
    if (entry.Type != IMAGE_DEBUG_TYPE_CODEVIEW || !entry.AddressOfRawData ||
        entry.AddressOfRawData >= limit || entry.SizeOfData < sizeof(rsds) ||
        entry.SizeOfData > limit - entry.AddressOfRawData ||
        !Read(base + entry.AddressOfRawData, &rsds, sizeof(rsds)) ||
        rsds.signature != 0x53445352) continue;
    wchar_t guid[40]{};
    if (!StringFromGUID2(rsds.guid, guid, static_cast<int>(std::size(guid)))) return;
    char ascii[37]{};
    for (int j = 0; j < 36; ++j) ascii[j] = static_cast<char>(guid[j + 1]);
    b.Add(",\"pdb_guid\":\""); b.Add(ascii); b.Add("\",\"pdb_age\":"); b.Number(rsds.age);
    return;
  }
}

void Frame(uintptr_t pc, Buffer& b) {
  MEMORY_BASIC_INFORMATION mem{};
  b.Add("{\"pc\":\"0x"); b.Number(pc, 16); b.Add("\"");
  if (VirtualQuery(reinterpret_cast<void*>(pc), &mem, sizeof(mem)) == sizeof(mem) &&
      mem.AllocationBase && mem.State == MEM_COMMIT) {
    const auto base = reinterpret_cast<uintptr_t>(mem.AllocationBase);
    b.Add(",\"rva\":\"0x"); b.Number(pc - base, 16); b.Add("\"");
    if (mem.Type == MEM_IMAGE) {
      wchar_t path[2048]{};
      const DWORD n = K32GetMappedFileNameW(GetCurrentProcess(), mem.AllocationBase,
                                            path, static_cast<DWORD>(std::size(path)));
      if (n && n < std::size(path)) {
        const wchar_t* name = wcsrchr(path, L'\\');
        name = name ? name + 1 : path;
        char ascii[161]{};
        size_t i = 0;
        for (; name[i] && i < sizeof(ascii)-1; ++i) {
          const auto c = name[i];
          ascii[i] = (c >= L'a' && c <= L'z') || (c >= L'A' && c <= L'Z') ||
              (c >= L'0' && c <= L'9') || c == L'.' || c == L'-' || c == L'_'
              ? static_cast<char>(c) : '_';
        }
        b.Add(",\"module\":\""); b.Add(ascii); b.Add("\"");
      }
      CodeView(base, b);
    } else {
      b.Add(",\"alloc_base\":\"0x"); b.Number(base, 16); b.Add("\"");
    }
  }
  b.Add("}");
}

// Each successful x64 unwind must consume stack. A leaf pops its return PC.
// The unwind routine can itself fault on corrupt metadata/stack: stop the walk
// at the last complete frame in that case.
// https://learn.microsoft.com/windows/win32/api/winnt/nf-winnt-rtlvirtualunwind
void Walk(Buffer& b) {
  CONTEXT c = fault_context;
#ifdef _M_X64
  __try {
    for (int i = 0; c.Rip && i < 64; ++i) {
      if (i) b.Add(",");
      Frame(c.Rip, b);
      const DWORD64 sp = c.Rsp;
      DWORD64 image = 0, establisher = 0;
      void* data = nullptr;
      auto* fn = RtlLookupFunctionEntry(c.Rip, &image, nullptr);
      if (fn) {
        RtlVirtualUnwind(UNW_FLAG_NHANDLER, image, c.Rip, fn, &c, &data,
                         &establisher, nullptr);
      } else {
        if (!Read(sp, &c.Rip, sizeof(c.Rip))) break;
        c.Rsp += sizeof(c.Rip);
      }
      if (c.Rsp <= sp) break;
    }
  } __except (EXCEPTION_EXECUTE_HANDLER) {}
#elif defined(_M_ARM64)
  Frame(c.Pc, b);
#endif
}

bool WriteCrash() {
  if (!EnsureInbox()) return false;
  const int64_t timestamp = NowMs();
  const DWORD pid = GetCurrentProcessId();
  wchar_t dest[32768]{}, temp[32768]{};
  if (swprintf_s(dest, L"%ls\\seh-%lu-%lld.json", inbox, pid, timestamp) < 0 ||
      swprintf_s(temp, L"%ls.tmp", dest) < 0) return false;
  Buffer b{};
  b.Add("{\"type\":\"windows_seh\",\"process\":\"huda.exe\",\"pid\":"); b.Number(pid);
  b.Add(",\"tid\":"); b.Number(tid);
  b.Add(",\"timestamp\":"); b.Number(timestamp);
  b.Add(",\"start_ticks\":\"0x"); b.Number(started_ticks, 16);
  b.Add("\",\"exception_code\":\"0x"); b.Number(code, 16);
  b.Add("\",\"build\":"); b.Number(FLUTTER_VERSION_BUILD);
  b.Add(",\"version\":\"" FLUTTER_VERSION "\",\"frames\":[");
  Walk(b);
  b.Add("]}");
  if (!b.ok) return false;
  HANDLE f = CreateFileW(temp, GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (f == INVALID_HANDLE_VALUE) return false;
  DWORD written = 0;
  const bool ok = WriteFile(f, b.data, static_cast<DWORD>(b.used), &written, nullptr) &&
                  written == b.used && FlushFileBuffers(f);
  CloseHandle(f);
  return ok && MoveFileExW(temp, dest, MOVEFILE_REPLACE_EXISTING | MOVEFILE_WRITE_THROUGH);
}

DWORD WINAPI Writer(void*) {
  if (WaitForSingleObject(wake, INFINITE) == WAIT_OBJECT_0) {
    if (!WriteCrash()) InterlockedIncrement(&failures);
    SetEvent(done);
  }
  return 0;
}
// Copy immediately: EXCEPTION_POINTERS and its pointees belong to Windows and
// may go out of scope after our bounded wait. Never acquire a process lock.
// https://learn.microsoft.com/windows/win32/api/errhandlingapi/nf-errhandlingapi-setunhandledexceptionfilter
LONG WINAPI Filter(EXCEPTION_POINTERS* p) {
  if (p && p->ContextRecord && p->ExceptionRecord && wake &&
      InterlockedCompareExchange(&busy, 1, 0) == 0) {
    fault_context = *p->ContextRecord;
    code = p->ExceptionRecord->ExceptionCode;
    tid = GetCurrentThreadId();
    if (SetEvent(wake)) WaitForSingleObject(done, 2000);
  }
  if (previous && previous != Filter) previous(p);
  return EXCEPTION_CONTINUE_SEARCH;
}
}  // namespace

bool EnsureInbox() { return root[0] && Mkdir(parent) && Mkdir(root) && Mkdir(inbox); }
int64_t NowMs() noexcept {
  FILETIME t{};
  GetSystemTimeAsFileTime(&t);
  return static_cast<int64_t>((Ticks(t) - kEpoch) / 10000);
}
void CheckFilter() noexcept {
  // There is no public getter. Restore the post-engine chain immediately.
  const auto current = SetUnhandledExceptionFilter(Filter);
  if (current != Filter) { SetUnhandledExceptionFilter(current); InterlockedIncrement(&replaced); }
}
LONG TakeReplacements() noexcept { return InterlockedExchange(&replaced, 0); }
LONG TakeWriteFailures() noexcept { return InterlockedExchange(&failures, 0); }
bool UsedPathFallback() noexcept { return fallback; }
}  // namespace huda_diag

void HudaDiagnostics::Install() noexcept {
  using namespace huda_diag;
  try {
    PWSTR local = nullptr;
    const HRESULT hr = SHGetKnownFolderPath(FOLDERID_LocalAppData, KF_FLAG_NO_PACKAGE_REDIRECTION, nullptr, &local);
    wchar_t env[32768]{};
    const wchar_t* folder = local;
    if (FAILED(hr) || !folder) {
      fallback = true;
      const auto length = GetEnvironmentVariableW(L"LOCALAPPDATA", env, static_cast<DWORD>(std::size(env)));
      folder = length && length < std::size(env) ? env : nullptr;
    }
    if (folder && wcslen(folder) + 80 < std::size(root)) {
      swprintf_s(parent, L"%ls\\Huda", folder);
      swprintf_s(root, L"%ls\\Diagnostics", parent);
      swprintf_s(inbox, L"%ls\\inbox", root);
      directory = root;
    }
    CoTaskMemFree(local);
    FILETIME creation{}, exit{}, kernel{}, user{};
    if (GetProcessTimes(GetCurrentProcess(), &creation, &exit, &kernel, &user))
      started_ticks = Ticks(creation);
    ULONG guarantee = 64 * 1024;
    if (!SetThreadStackGuarantee(&guarantee)) InterlockedIncrement(&failures);
    wake = CreateEventW(nullptr, FALSE, FALSE, nullptr);
    done = CreateEventW(nullptr, FALSE, FALSE, nullptr);
    HANDLE writer = wake && done ? CreateThread(nullptr, 0, Writer, nullptr, 0, nullptr) : nullptr;
    if (writer) CloseHandle(writer);
    else {
      if (wake) CloseHandle(wake);
      if (done) CloseHandle(done);
      wake = done = nullptr;
      InterlockedIncrement(&failures);
    }
    previous = SetUnhandledExceptionFilter(Filter);
  } catch (...) { InterlockedIncrement(&failures); }
}
