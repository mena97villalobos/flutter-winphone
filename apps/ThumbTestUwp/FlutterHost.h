#pragma once

#include <functional>
#include <string>

// Loads flutter_engine.dll from the package and runs the Flutter app whose bundle is in the
// package's flutter_assets folder, with the software renderer (docs/engine.md). Frames go to
// FramePresenter, so call StartFrames on the UI thread first, and touches on the frame panel go
// to the engine. Runs for `seconds`. `script` 1 adds a scripted touch that circles the centre
// for 10 s, and 2 five taps on the counter app's + button. Blocks; call it off the UI thread. Writes
// flutter-report.txt, flutter-stage.txt, flutter-stderr.txt (the engine's log),
// flutter-log.txt (Dart print) and flutter-exceptions.txt to the local folder, and the
// last frame to flutter-frame.ppm. `upload` picks how frames reach the back buffer (0-5, see
// FlutterHost.cpp's PresentPixels); a negative value keeps the default. `spin` starts that many
// busy threads at idle priority, which use only CPU time the app leaves free. A debug engine
// serves its VM service on `serviceAddress`, port 8181, or on loopback when it is empty.
// With `reported`, the app runs full screen: after `seconds` the report goes to `reported`
// (on the platform thread) and Flutter keeps running until the app closes, so FlutterRun
// does not return.
std::wstring FlutterRun(const std::wstring& folder, const std::wstring& installFolder, int seconds, int script, int upload, int spin,
    const std::wstring& serviceAddress, std::function<void(const std::wstring&)> reported = nullptr);

// The view in physical pixels and the pixel ratio. Call from any thread, before or during a run.
void FlutterSetView(int width, int height, double ratio);

// The phone's theme, clock and first language (a tag such as "en-US"), and what to do when the
// app asks to close (SystemNavigator.pop). Call before FlutterRun.
void FlutterSetPhone(bool dark, bool use24h, const std::wstring& language, std::function<void()> exitRequest);

// Sets a variable in the process environment, which Dart reads. Call before FlutterRun.
bool FlutterSetEnvironment(const wchar_t* name, const wchar_t* value);

// Hands each flutter/textinput message (JSON) to `handler` on the platform thread, which
// replies for it. Without a handler the host answers that it does not handle text input.
// Call before FlutterRun.
void FlutterSetTextInput(std::function<void(const std::string&)> handler);

// Lets the app answer platform calls itself: the handler gets the channel, the method (for JSON
// method calls), the raw body and a reply function, and returns true when it will call reply
// exactly once, from any thread. Reply with "" for "not handled".
typedef std::function<bool(const std::string& channel, const std::string& method, const std::string& body,
    std::function<void(const std::string& json)> reply)> PlatformCallHandler;
void FlutterSetPlatformCalls(PlatformCallHandler handler);

// A JSON message for the app on flutter/textinput, such as TextInputClient.updateEditingState.
// Call from any thread during a run.
void FlutterSendTextInput(const std::string& message);

// A message for the app on `channel`, in whatever codec that channel uses. Call from any thread
// during a run.
void FlutterSendMessage(const std::string& channel, const std::string& message);

// The height of the on-screen keyboard in physical pixels, 0 when it is hidden. Call from any thread.
void FlutterSetKeyboard(int height);

// The back button: asks the app to pop its route. Call from any thread during a run.
void FlutterBack();

// A lifecycle state for the app, such as "AppLifecycleState.paused". Call from any thread.
void FlutterLifecycle(const char* state);

// The stage a previous run stopped in, if it closed the app.
std::wstring FlutterOnLaunch(const std::wstring& folder);
