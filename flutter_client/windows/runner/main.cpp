#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>
#include <algorithm>
#include <cstdlib>

#include "flutter_window.h"
#include "utils.h"
#include "elevation.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {

  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  std::vector<std::string> command_line_arguments = GetCommandLineArguments();
  const bool demo = std::find(command_line_arguments.begin(), command_line_arguments.end(), "--demo") != command_line_arguments.end();
  const wchar_t* title = demo ? L"SVOI — Демо" : L"SVOI";
  const bool transfer = command_line_arguments.size() == 2 &&
      command_line_arguments[0] == "--resume-tray";
  if (!transfer) {
    HWND previous = FindWindowW(nullptr, title);
    if (previous) {
      ShowWindow(previous, SW_RESTORE);
      SetForegroundWindow(previous);
      return EXIT_SUCCESS;
    }
  }
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
  if (!transfer && !demo && RelaunchElevatedIfRequested(command_line, show_command)) {
    ::CoUninitialize();
    return EXIT_SUCCESS;
  }
  HANDLE instance_mutex = CreateMutexW(nullptr, FALSE,
      demo ? L"Local\\SVOI.DemoDesktop" : L"Local\\SVOI.FlutterDesktop");
  const bool existing = instance_mutex && GetLastError() == ERROR_ALREADY_EXISTS;
  if (existing && !transfer) {
    HWND previous = FindWindowW(nullptr, title);
    if (previous) { ShowWindow(previous, SW_RESTORE); SetForegroundWindow(previous); }
    CloseHandle(instance_mutex);
    ::CoUninitialize();
    return EXIT_SUCCESS;
  }

  flutter::DartProject project(L"data");

  const bool start_hidden = std::find(command_line_arguments.begin(), command_line_arguments.end(), "--startup") != command_line_arguments.end();
  if (!transfer) project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project, start_hidden);
  if (transfer) {
    if (!existing) return EXIT_FAILURE;
    const auto value = std::strtoull(command_line_arguments[1].c_str(), nullptr, 10);
    if (!value || !window.ReceiveBackend(reinterpret_cast<HANDLE>(value))) return EXIT_FAILURE;
  }
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1080, 760);
  if (!window.Create(title, origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  if (instance_mutex) CloseHandle(instance_mutex);
  return EXIT_SUCCESS;
}
