#ifndef RUNNER_WINDOWS_NOTIFICATION_ACTIVATOR_H_
#define RUNNER_WINDOWS_NOTIFICATION_ACTIVATOR_H_

#include <windows.h>

#include <optional>
#include <string>

namespace WindowsNotificationActivator {

constexpr UINT kMessage = WM_APP + 0x64;

bool Register();
void Unregister();

void SetWindow(HWND window);

std::optional<std::string> TakePayload();

}

#endif
