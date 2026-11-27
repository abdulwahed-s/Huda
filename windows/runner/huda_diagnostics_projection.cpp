// Portable part of the Windows Event Log projection. Only typed fields leave
// this function. The same projection runs against synthetic XML fixtures on Mac.
#include <algorithm>
#include <cwchar>
#include <cwctype>
#include <map>
#include <sstream>
#include <stdexcept>
#include <vector>

namespace huda_diag {
using std::wstring;
namespace {
wstring Lower(wstring s) {
  std::transform(s.begin(), s.end(), s.begin(), [](wchar_t c) { return static_cast<wchar_t>(towlower(c)); });
  return s;
}
wstring Trim(wstring s) {
  auto a = s.find_first_not_of(L" \t\r\n");
  return a == wstring::npos ? L"" : s.substr(a, s.find_last_not_of(L" \t\r\n") - a + 1);
}
wstring Token(wstring s, const wchar_t* chars, size_t limit = 128) {
  return !s.empty() && s.size() <= limit && s.find_first_not_of(chars) == wstring::npos ? s : L"";
}
constexpr auto atom = L"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._-+";
constexpr auto hex = L"abcdefABCDEF0123456789xX";
wstring Base(wstring s) { auto pos = s.find_last_of(L"\\/"); return pos == wstring::npos ? s : s.substr(pos + 1); }
wstring App(const wstring& raw) {
  const auto s = Lower(Trim(raw));
  return s == L"huda.exe" ? L"huda.exe" : s == L"huda.prayertaskbar.exe" ? L"Huda.PrayerTaskbar.exe" : L"";
}
void Data(wstring& xml, const wchar_t* key, const wstring& value) {
  // All callers pass typed, alphabet-restricted values: never raw event text.
  if (!value.empty()) xml += wstring(L"<Data Name=\"") + key + L"\">" + value + L"</Data>";
}

}  // namespace

std::wstring ProjectFields(const std::wstring& id, const std::wstring& provider, const std::wstring& rawTime,
                           const std::wstring& systemPid, const std::map<std::wstring, std::wstring>& fields,
                           const std::vector<std::wstring>& positional) {
  const auto time = Token(rawTime, L"0123456789TZ.-:+");
  if (time.empty()) throw std::length_error("invalid timestamp");
  const bool crash = id == L"1000" && provider == L"Application Error";
  const bool hang = id == L"1002" && provider == L"Application Hang";
  const bool managed = id == L"1026" && provider == L".NET Runtime";
  const bool wer = id == L"1001" && provider == L"Windows Error Reporting";
  if (!crash && !hang && !managed && !wer) return {};
  auto field = [&](const wchar_t* name, size_t index) -> wstring {
    const auto it = fields.find(name);
    return it != fields.end() ? it->second : index < positional.size() ? positional[index] : L"";
  };
  wstring data, app;
  if (crash || hang) {
    app = App(field(L"AppName", 0));
    if (app.empty() && hang) app = App(field(L"ApplicationName", 0));
    if (app.empty()) return {};
    Data(data, L"AppVersion", Token(field(L"AppVersion", 1), L"0123456789."));
    Data(data, L"ProcessId", Token(field(L"ProcessId", crash ? 8 : 2), hex));
    auto start = field(crash ? L"ProcessCreationTime" : L"StartTime", crash ? 9 : 3);
    Data(data, L"ProcessCreationTime", Token(start, hex));
    Data(data, L"ReportId", Token(field(crash ? L"IntegratorReportId" : L"ReportId", crash ? 12 : 6), L"abcdefABCDEF0123456789-{}"));
    if (crash) {
      Data(data, L"ModuleName", Token(Base(field(L"ModuleName", 3)), atom));
      Data(data, L"ModuleVersion", Token(field(L"ModuleVersion", 4), L"0123456789."));
      Data(data, L"ExceptionCode", Token(field(L"ExceptionCode", 6), hex));
      Data(data, L"FaultingOffset", Token(field(L"FaultingOffset", 7), hex));
    }
  } else if (managed) {
    std::wistringstream lines(field(L"Message", 0));
    wstring line;
    // Only the runtime's application header identifies the publisher. An
    // exception message from another program can contain a second such line.
    do { if (!std::getline(lines, line)) return {}; line = Trim(line); } while (line.empty());
    if (line.rfind(L"Application: ", 0) != 0) return {};
    app = App(Trim(line.substr(13)));
    if (app.empty()) return {};
    int frames = 0;
    while (std::getline(lines, line)) {
      line = Trim(line);
      constexpr auto prefix = L"Exception Info: ";
      if (line.rfind(prefix, 0) == 0) {
        auto type = line.substr(wcslen(prefix));
        type = type.substr(0, type.find_first_of(L": ("));
        Data(data, L"ExceptionType", Token(type, atom));
      }
      if (frames < 32 && line.rfind(L"at ", 0) == 0) {
        auto name = line.substr(3);
        const auto paren = name.find(L'(');
        if (paren != wstring::npos) {
          Data(data, L"ManagedFrame", Token(name.substr(0, paren), atom));
          ++frames;
        }
      }
    }
    if (app.empty()) return {};
    // Here System/Execution is the runtime process that emitted 1026. In
    // Application Error and WER it may be the reporting service instead.
    Data(data, L"ExecutionPid", Token(systemPid, L"0123456789"));
  } else {
    const auto kind = field(L"EventName", 2);
    if (kind != L"APPCRASH" && kind != L"BEX64" && kind != L"AppHangB1" && kind != L"CLR20r3") return {};
    app = App(field(L"P1", 5));
    if (app.empty()) return {};
    Data(data, L"EventName", kind);
    Data(data, L"ReportId", Token(field(L"ReportId", 19), L"abcdefABCDEF0123456789-{}"));
    Data(data, L"AppVersion", Token(field(L"P2", 6), L"0123456789."));
    if (kind == L"APPCRASH" || kind == L"BEX64") {
      Data(data, L"ModuleName", Token(Base(field(L"P4", 8)), atom));
      Data(data, L"ModuleVersion", Token(field(L"P5", 9), L"0123456789."));
      // BEX64 uses P7 for the offset and P8 for the exception code.
      Data(data, L"ExceptionCode", Token(kind == L"BEX64" ? field(L"P8", 12) : field(L"P7", 11), hex));
      Data(data, L"FaultingOffset", Token(kind == L"BEX64" ? field(L"P7", 11) : field(L"P8", 12), hex));
    }
  }
  Data(data, L"AppName", app);
  return L"<Event><System><Provider Name=\"" + provider + L"\"/><EventID>" + id +
         L"</EventID><TimeCreated SystemTime=\"" + time + L"\"/></System><EventData>" + data + L"</EventData></Event>";
}
}  // namespace huda_diag
