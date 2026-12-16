#pragma once

#include <string>

// Serves the app's log to the PC over TCP on `address`:`port`. A client sends `token` and a
// newline, then receives every line of flutter-log.txt (Dart print, prefixed "L ") and
// flutter-stderr.txt (the engine's log, prefixed "E ") in `folder`, from the start of the run and
// then as they are written. A client with another token is closed at once. Returns at once.
void StartLogServer(const std::wstring& folder, const std::string& token, const std::string& address, unsigned short port);
