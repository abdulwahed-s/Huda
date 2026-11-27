#include "huda_diagnostics.h"
#include <winevt.h>
#include <winrt/Windows.Data.Json.h>
#include <winrt/Windows.Data.Xml.Dom.h>
#include <winrt/Windows.Foundation.Collections.h>

#include <algorithm>
#include <charconv>
#include <cwctype>
#include <map>
#include <sstream>
#include <stdexcept>

namespace huda_diag {
std::wstring ProjectFields(const std::wstring& id, const std::wstring& provider, const std::wstring& rawTime,
                           const std::wstring& systemPid, const std::map<std::wstring, std::wstring>& fields,
                           const std::vector<std::wstring>& positional);
namespace {
using namespace winrt::Windows::Data::Xml::Dom;
using namespace winrt::Windows::Data::Json;
using std::wstring;
struct EventHandle {
  EVT_HANDLE h;
  ~EventHandle() { if (h) EvtClose(h); }
};
void Check(BOOL result) { if (!result) throw std::runtime_error("event log unavailable"); }
LogAnchor RecordAnchor(EVT_HANDLE event) {
  // These system properties render as UInt64 and FILETIME, respectively.
  // https://learn.microsoft.com/windows/win32/api/winevt/ne-winevt-evt_system_property_id
  LPCWSTR fields[] = {L"Event/System/EventRecordID", L"Event/System/TimeCreated/@SystemTime"};
  EventHandle ctx{EvtCreateRenderContext(2, fields, EvtRenderContextValues)};
  Check(ctx.h != nullptr);
  EVT_VARIANT values[2]{};
  DWORD used = 0, count = 0;
  Check(EvtRender(ctx.h, event, EvtRenderEventValues, sizeof(values), values, &used, &count));
  Check(count == 2 && values[0].Type == EvtVarTypeUInt64 && values[1].Type == EvtVarTypeFileTime);
  return {values[0].UInt64Val, values[1].FileTimeVal};
}
wstring ChildText(const XmlDocument& doc, const wchar_t* tag, const wchar_t* attr = nullptr) {
  const auto nodes = doc.GetElementsByTagName(tag);
  if (!nodes.Length()) return {};
  const auto e = nodes.Item(0).as<XmlElement>();
  return wstring(attr ? e.GetAttribute(attr) : e.InnerText());
}
// EvtRender XML is transient in worker memory. Rebuild a small projection
// from selected values. No formatted description, command line, security SID,
// computer name, binary payload, account, executable path or user strings.
// https://learn.microsoft.com/windows/win32/wes/rendering-events
wstring Project(EVT_HANDLE event) {
  DWORD bytes = 0, count = 0;
  EvtRender(nullptr, event, EvtRenderEventXml, 0, nullptr, &bytes, &count);
  Check(GetLastError() == ERROR_INSUFFICIENT_BUFFER);
  if (bytes > 512 * 1024 || bytes < sizeof(wchar_t)) throw std::length_error("render cap");
  std::vector<wchar_t> text((bytes + sizeof(wchar_t) - 1) / sizeof(wchar_t));
  Check(EvtRender(nullptr, event, EvtRenderEventXml, bytes, text.data(), &bytes, &count));
  XmlDocument doc;
  doc.LoadXml(text.data());
  auto id = ChildText(doc, L"EventID"), time = ChildText(doc, L"TimeCreated", L"SystemTime");
  auto provider = ChildText(doc, L"Provider", L"Name");
  std::map<wstring, wstring> fields;
  std::vector<wstring> positional;
  const auto nodes = doc.GetElementsByTagName(L"Data");
  for (uint32_t i = 0; i < nodes.Length() && i < 64; ++i) {
    auto element = nodes.Item(i).as<XmlElement>();
    wstring value(element.InnerText()), name(element.GetAttribute(L"Name"));
    if (name.empty()) positional.push_back(value);
    else fields.emplace(name, value);
  }
  return ProjectFields(id, provider, time, ChildText(doc, L"Execution", L"ProcessID"), fields, positional);
}
LogAnchor FindEvent(const wchar_t* xpath) {
  EventHandle q{EvtQuery(nullptr, L"Application", xpath, EvtQueryChannelPath | EvtQueryReverseDirection)};
  Check(q.h != nullptr);
  EventHandle event{};
  DWORD count = 0;
  if (EvtNext(q.h, 1, &event.h, 200, 0, &count)) return RecordAnchor(event.h);
  Check(GetLastError() == ERROR_NO_MORE_ITEMS);
  return {};
}
}  // namespace

LogAnchor NewestEvent() { return FindEvent(L"*"); }
namespace {
std::pair<std::string, std::string> ProjectRecord(EVT_HANDLE event, uint64_t id) {
  const auto projection = Project(event);
  if (projection.empty()) return {};
  const auto at = projection.find(L"SystemTime=\"") + 12;
  auto stamp = projection.substr(at, projection.find(L'"', at) - at);
  stamp.erase(std::remove_if(stamp.begin(), stamp.end(), [](wchar_t c){ return c < '0' || c > '9'; }), stamp.end());
  const auto name = L"winevt-" + std::to_wstring(id) + L"-" + stamp + L".json";
  JsonObject record;
  record.Insert(L"type", JsonValue::CreateStringValue(L"windows_event"));
  record.Insert(L"xml", JsonValue::CreateStringValue(projection));
  return {winrt::to_string(name), winrt::to_string(record.Stringify())};
}

bool AnchorMatches(LogAnchor expected) {
  const auto xpath = L"*[System[EventRecordID=" + std::to_wstring(expected.id) + L"]]";
  const auto found = FindEvent(xpath.c_str());
  return found.id == expected.id && found.time == expected.time;
}

LogPage ReadApplicationLog(LogAnchor cursor, LogAnchor newest) {
  // A structured query keeps each Select below the XPath expression limit.
  // https://learn.microsoft.com/windows/win32/wes/consuming-events
  wstring query = L"<QueryList><Query Id='0' Path='Application'>";
  for (const auto& predicate : {L"Provider[@Name='Application Error'] and EventID=1000",
          L"Provider[@Name='Application Hang'] and EventID=1002", L"Provider[@Name='.NET Runtime'] and EventID=1026",
          L"Provider[@Name='Windows Error Reporting'] and EventID=1001"}) {
    query += L"<Select Path='Application'>*[System[(" + wstring(predicate) +
             L") and EventRecordID &gt; " + std::to_wstring(cursor.id) + L" and EventRecordID &lt;= " +
             std::to_wstring(newest.id) + L"]]</Select>";
  }
  query += L"</Query></QueryList>";
  EventHandle q{EvtQuery(nullptr, nullptr, query.c_str(), EvtQueryChannelPath | EvtQueryForwardDirection)};
  Check(q.h != nullptr);
  LogPage page;
  page.end = cursor;
  for (int i = 0; i < 128 && page.files.size() < 32; ++i) {
    EventHandle event{};
    DWORD count = 0;
    if (!EvtNext(q.h, 1, &event.h, 200, 0, &count)) {
      if (GetLastError() == ERROR_NO_MORE_ITEMS) {
        page.end = newest;  // All matching events through this snapshot are covered.
        break;
      }
      throw std::runtime_error("event enumeration unavailable");
    }
    const auto anchor = RecordAnchor(event.h);
    try {
      auto record = ProjectRecord(event.h, anchor.id);
      if (!record.first.empty()) {
        page.files.push_back(record.first);
        page.payloads.emplace(std::move(record));
      }
    }
    catch (const std::length_error&) { ++page.skipped; }
    page.end = anchor;
  }
  return page;
}
}  // namespace

// Old stages stored a filename only. Re-read exactly that OS event and check
// the full timestamp in its name before returning a projection.
std::string RecoverEvent(const std::string& file) {
  const auto dash = file.find('-', 7);
  uint64_t id = 0;
  if (file.rfind("winevt-", 0) != 0 || dash == std::string::npos) return {};
  const auto n = std::from_chars(file.data() + 7, file.data() + dash, id);
  if (n.ec != std::errc{} || n.ptr != file.data() + dash) return {};
  const auto xpath = L"*[System[EventRecordID=" + std::to_wstring(id) + L"]]";
  EventHandle q{EvtQuery(nullptr, L"Application", xpath.c_str(), EvtQueryChannelPath | EvtQueryForwardDirection)};
  Check(q.h != nullptr);
  EventHandle event{};
  DWORD count = 0;
  if (!EvtNext(q.h, 1, &event.h, 200, 0, &count)) {
    Check(GetLastError() == ERROR_NO_MORE_ITEMS);
    return {};
  }
  const auto record = ProjectRecord(event.h, RecordAnchor(event.h).id);
  return record.first == file ? record.second : std::string{};
}

LogPage CollectApplicationLog(LogAnchor cursor, LogAnchor newest) {
  // A cleared channel can already be larger than the old one. A rolled-out
  // anchor or legacy numeric-only cursor also requires scanning retained rows.
  const bool reset = cursor.id && (cursor.id > newest.id || !cursor.time || !AnchorMatches(cursor));
  if (reset) cursor = {};
  auto page = ReadApplicationLog(cursor, newest);
  // Event Log queries are live. Reject a generation change during enumeration
  // before the caller can commit the page. Its published files are replayable.
  // https://learn.microsoft.com/windows/win32/wes/consuming-events
  if ((cursor.id && !AnchorMatches(cursor)) || (newest.id && !AnchorMatches(newest)))
    throw std::runtime_error("Application log changed during collection");
  page.reset = reset;
  return page;
}
}  // namespace huda_diag
