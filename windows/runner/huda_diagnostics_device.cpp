#include "huda_diagnostics.h"
#include <appmodel.h>
#include <dxgi.h>
#include <winternl.h>
#include <wrl/client.h>
#include <winrt/base.h>
#include <cstdio>
#include <cstring>
#include <iterator>

namespace huda_diag {
Map DeviceSnapshot() {
  Map out, windows;
  using RtlVersion = LONG(WINAPI*)(PRTL_OSVERSIONINFOW);
  const HMODULE ntdll = GetModuleHandleW(L"ntdll.dll");
  const auto address = ntdll ? GetProcAddress(ntdll, "RtlGetVersion") : nullptr;
  RtlVersion version = nullptr;
  static_assert(sizeof(version) == sizeof(address));
  memcpy(&version, &address, sizeof(version));
  RTL_OSVERSIONINFOW os{};
  os.dwOSVersionInfoSize = sizeof(os);
  const wchar_t* key = L"SOFTWARE\\Microsoft\\Windows NT\\CurrentVersion";
  if (version && version(&os) == 0) {
    out[Value("os_version")] = Value(std::to_string(os.dwMajorVersion) + "." + std::to_string(os.dwMinorVersion));
    std::string build = std::to_string(os.dwBuildNumber);
    DWORD revision = 0, size = sizeof(revision);
    if (RegGetValueW(HKEY_LOCAL_MACHINE, key, L"UBR", RRF_RT_REG_DWORD | RRF_SUBKEY_WOW6464KEY,
                     nullptr, &revision, &size) == ERROR_SUCCESS) build += "." + std::to_string(revision);
    out[Value("os_build")] = windows[Value("build")] = Value(build);
  }
  auto registry = [&](const wchar_t* name, const char* field) {
    wchar_t buf[100]{};
    DWORD size = sizeof(buf);
    if (RegGetValueW(HKEY_LOCAL_MACHINE, key, name, RRF_RT_REG_SZ | RRF_SUBKEY_WOW6464KEY,
                     nullptr, buf, &size) == ERROR_SUCCESS) windows[Value(field)] = Value(winrt::to_string(buf));
  };
  registry(L"DisplayVersion", "display_version");
  registry(L"EditionID", "edition");
  USHORT process = 0, native = 0;
  // NativeMachine names the host architecture even under x64 emulation.
  // https://learn.microsoft.com/windows/win32/api/wow64apiset/nf-wow64apiset-iswow64process2
  if (IsWow64Process2(GetCurrentProcess(), &process, &native)) {
    const char* arch = native == IMAGE_FILE_MACHINE_ARM64 ? "arm64" :
                       native == IMAGE_FILE_MACHINE_AMD64 ? "x64" :
                       native == IMAGE_FILE_MACHINE_I386 ? "x86" : "unknown";
    windows[Value("native_arch")] = Value(arch);
  }
  UINT32 chars = 0;
  const auto package = GetCurrentPackageFullName(&chars, nullptr);
  if (package == ERROR_INSUFFICIENT_BUFFER || package == APPMODEL_ERROR_NO_PACKAGE)
    windows[Value("packaged")] = Value(package == ERROR_INSUFFICIENT_BUFFER);
  Microsoft::WRL::ComPtr<IDXGIFactory1> factory;
  Microsoft::WRL::ComPtr<IDXGIAdapter1> adapter;
  DXGI_ADAPTER_DESC1 desc{};
  if (SUCCEEDED(CreateDXGIFactory1(IID_PPV_ARGS(factory.GetAddressOf()))) &&
      SUCCEEDED(factory->EnumAdapters1(0, adapter.GetAddressOf())) && SUCCEEDED(adapter->GetDesc1(&desc))) {
    Map gpu;
    char text[64]{};
    sprintf_s(text, "0x%04x", desc.VendorId); gpu[Value("vendor_id")] = Value(text);
    sprintf_s(text, "0x%04x", desc.DeviceId); gpu[Value("device_id")] = Value(text);
    LARGE_INTEGER driver{};
    // IDXGIDevice is the supported IID for retrieving the UMD version.
    // https://learn.microsoft.com/windows/win32/api/dxgi/nf-dxgi-idxgiadapter-checkinterfacesupport
    if (SUCCEEDED(adapter->CheckInterfaceSupport(__uuidof(IDXGIDevice), &driver))) {
      sprintf_s(text, "%u.%u.%u.%u", static_cast<unsigned>(HIWORD(driver.HighPart)),
                static_cast<unsigned>(LOWORD(driver.HighPart)), static_cast<unsigned>(HIWORD(driver.LowPart)),
                static_cast<unsigned>(LOWORD(driver.LowPart)));
      gpu[Value("driver_version")] = Value(text);
    }
    windows[Value("gpu")] = Value(gpu);
  }
  MEMORYSTATUSEX mem{};
  mem.dwLength = sizeof(mem);
  if (GlobalMemoryStatusEx(&mem)) {
    out[Value("mem_total_mb")] = Value(static_cast<int64_t>(mem.ullTotalPhys >> 20));
    out[Value("mem_avail_mb")] = Value(static_cast<int64_t>(mem.ullAvailPhys >> 20));
  }
  ULARGE_INTEGER free{};
  if (!directory.empty() && GetDiskFreeSpaceExW(directory.c_str(), &free, nullptr, nullptr))
    out[Value("disk_free_mb")] = Value(static_cast<int64_t>(free.QuadPart >> 20));
  SYSTEM_POWER_STATUS power{};
  if (GetSystemPowerStatus(&power)) out[Value("power_save")] = Value(power.SystemStatusFlag == 1);
  out[Value("windows")] = Value(windows);
  return out;
}
}  // namespace huda_diag
