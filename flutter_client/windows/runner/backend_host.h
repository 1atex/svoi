#pragma once

#include <windows.h>
#include <string>
#include <vector>

class BackendHost {
 public:
  BackendHost() = default;
  BackendHost(const BackendHost&) = delete;
  BackendHost& operator=(const BackendHost&) = delete;
  ~BackendHost();
  bool Attach(const std::wstring& directory, bool startup);
  bool Running() const;
  const std::string& Handshake() const { return handshake_; }
  void Stop();
  bool Transfer(const std::vector<uint8_t>& menu);
  bool Receive(HANDLE mapping, std::vector<uint8_t>& menu);
  bool Confirm();
  void Detach();

 private:
  HANDLE confirmation_ = nullptr;
  HANDLE process_ = nullptr;
  HANDLE input_ = nullptr;
  HANDLE output_ = nullptr;
  std::string pending_;
  std::string handshake_;
  bool Launch(const std::wstring& directory, bool startup);
};
