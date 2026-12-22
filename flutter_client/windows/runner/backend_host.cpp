#include "backend_host.h"

#include <memory>
#include <vector>
#include <tlhelp32.h>

namespace {
struct Close {
  void operator()(HANDLE h) const {
    if (h != INVALID_HANDLE_VALUE) CloseHandle(h);
  }
};
using Handle = std::unique_ptr<void, Close>;

bool Pipe(Handle& read, Handle& write, SECURITY_ATTRIBUTES& attributes) {
  HANDLE reader, writer;
  if (!CreatePipe(&reader, &writer, &attributes, 0)) return false;
  read.reset(reader);
  write.reset(writer);
  return true;
}

bool Spawn(LPCWSTR binary, std::wstring& args, LPCWSTR folder, HANDLE* handles,
           SIZE_T size, HANDLE* streams, PROCESS_INFORMATION& info) {
  STARTUPINFOEXW si{};
  si.StartupInfo.cb = sizeof(si);
  if (streams) {
    si.StartupInfo.dwFlags = STARTF_USESTDHANDLES;
    si.StartupInfo.hStdInput = streams[0];
    si.StartupInfo.hStdOutput = streams[1];
    si.StartupInfo.hStdError = streams[2];
  }
  SIZE_T bytes = 0;
  InitializeProcThreadAttributeList(nullptr, 1, 0, &bytes);
  std::vector<unsigned char> buffer(bytes);
  si.lpAttributeList = reinterpret_cast<LPPROC_THREAD_ATTRIBUTE_LIST>(buffer.data());
  if (!InitializeProcThreadAttributeList(si.lpAttributeList, 1, 0, &bytes)) return false;
  const bool ok = UpdateProcThreadAttribute(si.lpAttributeList, 0,
      PROC_THREAD_ATTRIBUTE_HANDLE_LIST, handles, size, nullptr, nullptr) &&
      CreateProcessW(binary, args.data(), nullptr, nullptr, TRUE,
                     CREATE_NO_WINDOW | EXTENDED_STARTUPINFO_PRESENT, nullptr,
                     folder, &si.StartupInfo, &info);
  DeleteProcThreadAttributeList(si.lpAttributeList);
  return ok;
}

struct TransferState {
  DWORD parent;
  HANDLE ready;
  HANDLE process;
  HANDLE writer;
  size_t hello_length;
  size_t menu_length;
  char hello[4096];
  uint8_t menu[131072];
};

struct Unmap {
  void operator()(TransferState* state) const { UnmapViewOfFile(state); }
};
using View = std::unique_ptr<TransferState, Unmap>;

bool SameParent(DWORD expected) {
  Handle snapshot(CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0));
  PROCESSENTRY32W entry{};
  entry.dwSize = sizeof(entry);
  if (!Process32FirstW(snapshot.get(), &entry)) return false;
  while (entry.th32ProcessID != GetCurrentProcessId()) {
    if (!Process32NextW(snapshot.get(), &entry)) return false;
  }
  if (entry.th32ParentProcessID != expected) return false;
  Handle parent(OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, expected));
  wchar_t self[32768], path[32768];
  DWORD size = _countof(path);
  return parent && QueryFullProcessImageNameW(parent.get(), 0, path, &size) &&
         GetModuleFileNameW(nullptr, self, _countof(self)) == size &&
         _wcsicmp(self, path) == 0;
}
}

BackendHost::~BackendHost() { Stop(); }

bool BackendHost::Transfer(const std::vector<uint8_t>& menu) {
  if (!Running() || handshake_.empty() || handshake_.size() > sizeof(TransferState::hello) ||
      menu.empty() || menu.size() > sizeof(TransferState::menu)) return false;
  wchar_t path[32768];
  const DWORD length = GetModuleFileNameW(nullptr, path, _countof(path));
  if (!length || length >= _countof(path)) return false;
  SECURITY_ATTRIBUTES sa{sizeof(SECURITY_ATTRIBUTES), nullptr, TRUE};
  Handle mapping(CreateFileMappingW(INVALID_HANDLE_VALUE, &sa, PAGE_READWRITE, 0,
                                    sizeof(TransferState), nullptr));
  Handle ready(CreateEventW(&sa, TRUE, FALSE, nullptr));
  if (!mapping || !ready) return false;
  View state(static_cast<TransferState*>(MapViewOfFile(mapping.get(), FILE_MAP_WRITE, 0, 0, sizeof(TransferState))));
  if (!state) return false;
  const auto copy = [](HANDLE source, DWORD access) {
    HANDLE value = nullptr;
    DuplicateHandle(GetCurrentProcess(), source, GetCurrentProcess(), &value,
                    access, TRUE, access ? 0 : DUPLICATE_SAME_ACCESS);
    return Handle(value);
  };
  auto process = copy(process_, SYNCHRONIZE);
  auto writer = copy(input_, 0);
  if (!process || !writer) return false;
  state->parent = GetCurrentProcessId();
  state->ready = ready.get();
  state->process = process.get();
  state->writer = writer.get();
  state->hello_length = handshake_.size();
  state->menu_length = menu.size();
  memcpy(state->hello, handshake_.data(), handshake_.size());
  memcpy(state->menu, menu.data(), menu.size());

  std::wstring args = L"\"" + std::wstring(path) + L"\" --resume-tray " +
      std::to_wstring(reinterpret_cast<uintptr_t>(mapping.get()));
  HANDLE handles[] = {mapping.get(), ready.get(), process.get(), writer.get()};
  PROCESS_INFORMATION info{};
  if (!Spawn(path, args, nullptr, handles, sizeof(handles), nullptr, info)) return false;
  CloseHandle(info.hThread);
  Handle next(info.hProcess);
  HANDLE events[] = {ready.get(), next.get()};
  if (WaitForMultipleObjects(2, events, FALSE, 5000) != WAIT_OBJECT_0) {
    if (WaitForSingleObject(next.get(), 0) == WAIT_TIMEOUT) {
      TerminateProcess(next.get(), EXIT_FAILURE);
      WaitForSingleObject(next.get(), 1000);
    }
    return false;
  }
  Detach();
  return true;
}

bool BackendHost::Receive(HANDLE mapping, std::vector<uint8_t>& menu) {
  Handle memory(mapping);
  View state(static_cast<TransferState*>(MapViewOfFile(memory.get(), FILE_MAP_READ, 0, 0, sizeof(TransferState))));
  if (!state || !SameParent(state->parent) || !state->hello_length ||
      state->hello_length > sizeof(state->hello) || !state->menu_length ||
      state->menu_length > sizeof(state->menu)) return false;
  for (auto handle : {state->ready, state->process, state->writer}) {
    if (!SetHandleInformation(handle, HANDLE_FLAG_INHERIT, 0)) return false;
  }
  confirmation_ = state->ready;
  process_ = state->process;
  input_ = state->writer;
  handshake_.assign(state->hello, state->hello_length);
  menu.assign(state->menu, state->menu + state->menu_length);
  return Running();
}

bool BackendHost::Confirm() {
  if (!confirmation_ || !SetEvent(confirmation_)) return false;
  CloseHandle(confirmation_);
  confirmation_ = nullptr;
  return true;
}

bool BackendHost::Running() const {
  return process_ && WaitForSingleObject(process_, 0) == WAIT_TIMEOUT;
}

bool BackendHost::Launch(const std::wstring& directory, bool startup) {
  if (directory.empty() || directory.find(L'"') != std::wstring::npos) return false;
  wchar_t path[32768];
  const DWORD length = GetModuleFileNameW(nullptr, path, _countof(path));
  if (!length || length >= _countof(path)) return false;
  const std::wstring desktop(path, length);
  const auto folder = desktop.substr(0, desktop.find_last_of(L'\\')) + L"\\backend";
  const auto binary = folder + L"\\svoi-backend.exe";
  auto args = L"\"" + binary + L"\" -native-backend -desktop-exe \"" + desktop +
      L"\" -listen 127.0.0.1:0 -data \"" + directory + L"\\groups.json\"";
  if (startup) args += L" -startup";

  SECURITY_ATTRIBUTES sa{sizeof(SECURITY_ATTRIBUTES), nullptr, TRUE};
  Handle in, writer, reader, out;
  Handle err(CreateFileW(L"NUL", GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE,
                          &sa, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr));
  if (err.get() == INVALID_HANDLE_VALUE || !Pipe(in, writer, sa) ||
      !Pipe(reader, out, sa) || !SetHandleInformation(writer.get(), HANDLE_FLAG_INHERIT, 0) ||
      !SetHandleInformation(reader.get(), HANDLE_FLAG_INHERIT, 0)) return false;

  HANDLE handles[] = {in.get(), out.get(), err.get()};
  PROCESS_INFORMATION info{};
  if (!Spawn(binary.c_str(), args, folder.c_str(), handles, sizeof(handles), handles, info)) return false;
  CloseHandle(info.hThread);
  process_ = info.hProcess;
  input_ = writer.release();
  output_ = reader.release();
  return true;
}

bool BackendHost::Attach(const std::wstring& directory, bool startup) {
  if (!process_) return Launch(directory, startup);
  if (!Running()) return false;
  if (!handshake_.empty()) return true;
  DWORD available = 0;
  if (!PeekNamedPipe(output_, nullptr, 0, nullptr, &available, nullptr)) return false;
  if (!available) return true;
  char buffer[4096];
  DWORD count = 0;
  if (available > sizeof(buffer) || pending_.size() + available > sizeof(buffer) ||
      !ReadFile(output_, buffer, available, &count, nullptr)) return false;
  pending_.append(buffer, count);
  const auto end = pending_.find('\n');
  if (end != std::string::npos) {
    handshake_ = pending_.substr(0, end);
    pending_.clear();
    CloseHandle(output_);
    output_ = nullptr;
  }
  return true;
}

void BackendHost::Stop() {
  if (process_ && !confirmation_) {
    CloseHandle(input_);
    input_ = nullptr;
    WaitForSingleObject(process_, 10000);
  }
  Detach();
}

void BackendHost::Detach() {
  if (confirmation_) CloseHandle(confirmation_);
  confirmation_ = nullptr;
  if (input_) CloseHandle(input_);
  if (output_) CloseHandle(output_);
  if (process_) CloseHandle(process_);
  input_ = output_ = process_ = nullptr;
  handshake_.clear();
  pending_.clear();
}
