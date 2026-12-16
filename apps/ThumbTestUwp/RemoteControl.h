#pragma once

#include <functional>
#include <string>

// Serves the app's test controls over HTTP on the phone's Wi-Fi address, port 8820, so
// tools/phone-remote.ps1 on the PC can run tests and fetch results while nobody holds the
// phone. Anyone on the Wi-Fi can reach the port, so every path starts with /<token>, the first
// line of the package's flutter_assets\winphone-remote.txt (new for every build). Without that
// file the server does not start, and a request without the token gets 403. The handler gets
// the path after the token and returns the UTF-8 body; it runs on a thread pool thread.
void StartRemoteControl(std::function<std::string(const std::string&)> handler);
std::string Utf8(const std::wstring& text);
