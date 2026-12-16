#include "pch.h"
#include "MainPage.xaml.h"
#include "../ThumbTestUwp/FlutterHost.h"
#include "../ThumbTestUwp/FramePresenter.h"
#include "../ThumbTestUwp/RemoteControl.h"
#include "InstallChannel.h"
#include "LogServer.h"
#include <algorithm>
#include <array>
#include <chrono>
#include <collection.h>
#include <vector>
#include <mutex>
#include <thread>
#include <share.h>
#include <stdio.h>
#include <wincrypt.h>
#pragma comment(lib, "crypt32.lib")

using namespace FlutterRunnerUwp;
using namespace Platform;
using namespace Windows::Foundation;
using namespace Windows::UI::Xaml;
using namespace Windows::UI::Xaml::Controls;
using namespace Windows::Data::Json;

namespace
{
    std::mutex g_remoteMutex;
    std::wstring g_launchText;
    std::wstring g_lastResult;
    bool g_running = false;

    std::wstring LocalFolder()
    {
        return std::wstring(Windows::Storage::ApplicationData::Current->LocalFolder->Path->Data());
    }

    // The phone's Wi-Fi address, where a debug engine serves its VM service for `flutter attach`.
    std::wstring ConnectionAddress()
    {
        using namespace Windows::Networking;
        auto profile = Connectivity::NetworkInformation::GetInternetConnectionProfile();
        if (profile == nullptr || profile->NetworkAdapter == nullptr) return L"";
        for (auto name : Connectivity::NetworkInformation::GetHostNames())
        {
            if (name->Type == HostNameType::Ipv4 && name->IPInformation != nullptr &&
                name->IPInformation->NetworkAdapter != nullptr &&
                name->IPInformation->NetworkAdapter->NetworkAdapterId == profile->NetworkAdapter->NetworkAdapterId)
            {
                return name->CanonicalName->Data();
            }
        }
        return L"";
    }

    std::wstring Widen(const std::string& text)
    {
        if (text.empty()) return L"";
        int size = MultiByteToWideChar(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), nullptr, 0);
        std::wstring wide(size, L'\0');
        MultiByteToWideChar(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), &wide[0], size);
        return wide;
    }

    // The text field the Flutter app is editing, as the framework's flutter/textinput channel
    // describes it. TextEntry, a hidden TextBox, holds the text while the keyboard is up.
    int g_textClient = -1;
    String^ g_textAction = L"TextInputAction.done";
    bool g_textMultiline = false;
    bool g_textUpdating = false;
    std::wstring g_textSent;
    int g_selectionSent = -1, g_selectionEndSent = -1;
    int g_textMessages = 0;
    std::mutex g_textLogMutex;
    std::string g_textLog;

    // What the text input code did, for /textlog. Only test builds keep it, since it holds
    // what was typed.
    void TextLog(const std::wstring& line)
    {
#ifndef FLUTTER_RUNNER_REMOTE
        (void)line;
        return;
#endif
        std::lock_guard<std::mutex> lock(g_textLogMutex);
        if (g_textLog.size() >= 16384) return;
        std::string bytes = Utf8(line) + "\n";
        bool first = g_textLog.empty();
        g_textLog += bytes;
        // Also on disk, so a run that closes the app leaves it behind.
        FILE* f = _wfsopen((LocalFolder() + L"\\text-input.txt").c_str(), first ? L"wb" : L"ab", _SH_DENYNO);
        if (f == nullptr) return;
        fwrite(bytes.data(), 1, bytes.size(), f);
        fclose(f);
    }

    void SendTextState(TextBox^ entry)
    {
        if (g_textClient < 0) return;
        std::wstring text(entry->Text->Data());
        for (auto& c : text) if (c == L'\r') c = L'\n';
        int start = entry->SelectionStart, end = entry->SelectionStart + entry->SelectionLength;
        if (text == g_textSent && start == g_selectionSent && end == g_selectionEndSent) return;
        g_textSent = text;
        g_selectionSent = start;
        g_selectionEndSent = end;
        auto state = ref new JsonObject();
        state->SetNamedValue(L"text", JsonValue::CreateStringValue(ref new String(text.c_str())));
        state->SetNamedValue(L"selectionBase", JsonValue::CreateNumberValue(entry->SelectionStart));
        state->SetNamedValue(L"selectionExtent", JsonValue::CreateNumberValue(entry->SelectionStart + entry->SelectionLength));
        state->SetNamedValue(L"selectionAffinity", JsonValue::CreateStringValue(L"TextAffinity.downstream"));
        state->SetNamedValue(L"selectionIsDirectional", JsonValue::CreateBooleanValue(false));
        state->SetNamedValue(L"composingBase", JsonValue::CreateNumberValue(-1));
        state->SetNamedValue(L"composingExtent", JsonValue::CreateNumberValue(-1));
        auto args = ref new JsonArray();
        args->Append(JsonValue::CreateNumberValue(g_textClient));
        args->Append(state);
        auto message = ref new JsonObject();
        message->SetNamedValue(L"method", JsonValue::CreateStringValue(L"TextInputClient.updateEditingState"));
        message->SetNamedValue(L"args", args);
        FlutterSendTextInput(Utf8(message->Stringify()->Data())); TextLog(L"sent " + std::wstring(message->Stringify()->Data()).substr(0, 160));
    }

    void SendTextAction(String^ action)
    {
        if (g_textClient < 0) return;
        auto args = ref new JsonArray();
        args->Append(JsonValue::CreateNumberValue(g_textClient));
        args->Append(JsonValue::CreateStringValue(action));
        auto message = ref new JsonObject();
        message->SetNamedValue(L"method", JsonValue::CreateStringValue(L"TextInputClient.performAction"));
        message->SetNamedValue(L"args", args);
        FlutterSendTextInput(Utf8(message->Stringify()->Data()));
    }

    void HideKeyboard(Control^ focusSink)
    {
        // The keyboard stays while the box has focus, so focus goes to a hidden button.
        focusSink->Focus(FocusState::Programmatic);
        Windows::UI::ViewManagement::InputPane::GetForCurrentView()->TryHide();
    }

    void HandleTextInput(TextBox^ entry, String^ json);

    // One flutter/textinput message from the app, on the UI thread. An exception here would
    // close the app, so it is logged instead.
    void OnTextInput(TextBox^ entry, String^ json)
    {
        try
        {
            HandleTextInput(entry, json);
        }
        catch (Platform::Exception^ e)
        {
            wchar_t line[160];
            swprintf_s(line, L"failed with 0x%08X: ", static_cast<unsigned>(e->HResult));
            TextLog(line + std::wstring(json->Data()).substr(0, 200));
        }
    }

    void HandleTextInput(TextBox^ entry, String^ json)
    {
        g_textMessages++;
        JsonObject^ message;
        if (!JsonObject::TryParse(json, &message) || !message->HasKey(L"method")) return;
        String^ method = message->GetNamedString(L"method");
        TextLog(method->Data());
        IJsonValue^ args = message->HasKey(L"args") ? message->GetNamedValue(L"args") : nullptr;
        if (method == L"TextInput.setClient" && args != nullptr && args->ValueType == JsonValueType::Array)
        {
            auto list = message->GetNamedArray(L"args");
            g_textClient = static_cast<int>(list->GetNumberAt(0));
            // A new field starts empty until the app sends its text.
            g_textUpdating = true;
            entry->Text = L"";
            g_textUpdating = false;
            g_textSent.clear();
            g_selectionSent = g_selectionEndSent = 0;
            auto config = list->GetObjectAt(1);
            g_textAction = config->HasKey(L"inputAction") ? config->GetNamedString(L"inputAction") : L"TextInputAction.done";
            String^ type = config->HasKey(L"inputType") ? config->GetNamedObject(L"inputType")->GetNamedString(L"name") : L"";
            g_textMultiline = type == L"TextInputType.multiline";
            entry->AcceptsReturn = g_textMultiline;
            using Windows::UI::Xaml::Input::InputScopeNameValue;
            InputScopeNameValue scope = InputScopeNameValue::Default;
            if (type == L"TextInputType.number") scope = InputScopeNameValue::Number;
            else if (type == L"TextInputType.phone") scope = InputScopeNameValue::TelephoneNumber;
            else if (type == L"TextInputType.emailAddress") scope = InputScopeNameValue::EmailSmtpAddress;
            else if (type == L"TextInputType.url") scope = InputScopeNameValue::Url;
            auto name = ref new Windows::UI::Xaml::Input::InputScopeName();
            name->NameValue = scope;
            auto inputScope = ref new Windows::UI::Xaml::Input::InputScope();
            inputScope->Names->Append(name);
            entry->InputScope = inputScope;
        }
        else if (method == L"TextInput.setEditingState" && args != nullptr && args->ValueType == JsonValueType::Object)
        {
            auto state = message->GetNamedObject(L"args");
            g_textUpdating = true;
            entry->Text = state->GetNamedString(L"text");
            int base = static_cast<int>(state->GetNamedNumber(L"selectionBase"));
            int extent = static_cast<int>(state->GetNamedNumber(L"selectionExtent"));
            if (base >= 0 && extent >= 0) entry->Select(base < extent ? base : extent, base < extent ? extent - base : base - extent);
            g_textUpdating = false;
            // What the app set is what it knows, so the timer does not send it back.
            g_textSent = std::wstring(entry->Text->Data());
            for (auto& c : g_textSent) if (c == L'\r') c = L'\n';
            g_selectionSent = entry->SelectionStart;
            g_selectionEndSent = entry->SelectionStart + entry->SelectionLength;
            wchar_t line[96];
            swprintf_s(line, L"app selection %d-%d, box selection %d+%d", base, extent, entry->SelectionStart, entry->SelectionLength);
            TextLog(line);
        }
        else if (method == L"TextInput.show")
        {
            entry->Focus(FocusState::Programmatic);
            Windows::UI::ViewManagement::InputPane::GetForCurrentView()->TryShow();
        }
        else if (method == L"TextInput.hide")
        {
            HideKeyboard(safe_cast<Control^>(safe_cast<FrameworkElement^>(entry->Parent)->FindName(L"FocusSink")));
        }
        else if (method == L"TextInput.clearClient")
        {
            g_textClient = -1;
            HideKeyboard(safe_cast<Control^>(safe_cast<FrameworkElement^>(entry->Parent)->FindName(L"FocusSink")));
        }
    }

    std::string ReadLocalFile(const std::string& name)
    {
        bool allowed = name.find_first_of("\\/:") == std::string::npos && name.size() > 4 &&
            (name.compare(name.size() - 4, 4, ".txt") == 0 || name.compare(name.size() - 4, 4, ".ppm") == 0);
        if (!allowed) return "not served: " + name;
        std::wstring path = LocalFolder() + L"\\" + std::wstring(name.begin(), name.end());
        FILE* f = _wfsopen(path.c_str(), L"rb", _SH_DENYNO);
        if (f == nullptr) return "missing: " + name;
        std::string bytes;
        char buf[4096];
        size_t n;
        while ((n = fread(buf, 1, sizeof(buf), f)) > 0) bytes.append(buf, n);
        fclose(f);
        return bytes;
    }
}

MainPage::MainPage() : started(false)
{
    InitializeComponent();
    g_launchText = FlutterOnLaunch(LocalFolder());
#ifdef FLUTTER_RUNNER_REMOTE
    // Test builds wait for tools/phone-remote.ps1 to start Flutter, and keep the screen on.
    static auto keepScreenOn = ref new Windows::System::Display::DisplayRequest();
    keepScreenOn->RequestActive();
    StartRemoteControl([this](const std::string& path) { return Remote(path); });
#else
    Loaded += ref new RoutedEventHandler([this](Object^, RoutedEventArgs^) { Start(10, 0); });
#endif
}

// Paths, in test builds only: /ping, /onlaunch, /status, /result, /back,
// /run/flutter-full/<seconds>[/<script>], /file/<name>.txt from LocalFolder.
// lumia/url_launcher calls from the generated entry point's url_launcher (docs/how-it-works.md), run on the
// UI thread: canLaunch and launch, each with the URL as its argument.
// The app's background image, drawn by XAML under the swap chain where the app leaves its frame clear
// (winphone_ui's native_background.dart): set {"asset": key} loads a flutter_assets file and answers its size
// in pixels, place [x, y, width, height] stretches it over that rect in view pixels, clear drops it.
// UI thread only.
struct BackgroundImage
{
    std::wstring asset;
    bool loaded = false;
    int width = 0, height = 0;
    double placedWidth = 0, placedHeight = 0;  // Width did not read back equal to the value sent on the 920
    int load = 0;  // counts set calls, so a superseded image's events are ignored
    std::function<void(const std::string&)> pending;  // the set call still waiting for its image
};
static BackgroundImage g_background;

static void AnswerBackground(const std::string& json)
{
    if (!g_background.pending) return;
    auto reply = g_background.pending;
    g_background.pending = nullptr;
    reply(json);
}

static void OnBackground(const std::string& method, String^ json, std::function<void(const std::string&)> reply,
    Windows::UI::Xaml::Controls::Image^ image, Windows::UI::Xaml::Media::TranslateTransform^ pan)
{
    try
    {
        IJsonValue^ args = JsonObject::Parse(json)->GetNamedValue(L"args");
        if (method == "set")
        {
            std::wstring asset = args->GetObject()->GetNamedString(L"asset")->Data();
            TextLog(L"background set " + asset);
            AnswerBackground("[null]");
            if (asset == g_background.asset && g_background.loaded)
            {
                reply("[[" + std::to_string(g_background.width) + "," + std::to_string(g_background.height) + "]]");
                return;
            }
            g_background.asset = asset;
            g_background.loaded = false;
            g_background.pending = reply;
            const int load = ++g_background.load;
            auto bitmap = ref new Windows::UI::Xaml::Media::Imaging::BitmapImage();
            bitmap->ImageOpened += ref new RoutedEventHandler([load](Object^ sender, RoutedEventArgs^) {
                if (load != g_background.load) return;
                auto opened = safe_cast<Windows::UI::Xaml::Media::Imaging::BitmapImage^>(sender);
                g_background.loaded = true;
                g_background.width = opened->PixelWidth;
                g_background.height = opened->PixelHeight;
                wchar_t line[80];
                swprintf_s(line, L"background opened, %d x %d px", g_background.width, g_background.height);
                TextLog(line);
                AnswerBackground("[[" + std::to_string(g_background.width) + "," + std::to_string(g_background.height) + "]]");
            });
            bitmap->ImageFailed += ref new ExceptionRoutedEventHandler([load](Object^, ExceptionRoutedEventArgs^ e) {
                if (load != g_background.load) return;
                TextLog(L"background failed: " + std::wstring(e->ErrorMessage->Data()));
                g_background.asset.clear();
                AnswerBackground("[null]");
            });
            // The frame stays opaque over the image until the app places it and clears its area.
            image->Visibility = Visibility::Visible;
            bitmap->UriSource = ref new Uri(L"ms-appx:///flutter_assets/" + ref new String(asset.c_str()));
            image->Source = bitmap;
            return;
        }
        else if (method == "place")
        {
            JsonArray^ rect = args->GetArray();
            pan->X = rect->GetNumberAt(0);
            pan->Y = rect->GetNumberAt(1);
            const double width = rect->GetNumberAt(2), height = rect->GetNumberAt(3);
            if (width != g_background.placedWidth || height != g_background.placedHeight)
            {
                g_background.placedWidth = width;
                g_background.placedHeight = height;
                image->Width = width;
                image->Height = height;
                wchar_t line[120];
                swprintf_s(line, L"background placed at %.1f, %.1f, %.1f x %.1f view px", pan->X, pan->Y, width, height);
                TextLog(line);
            }
        }
        else if (method == "clear")
        {
            AnswerBackground("[null]");
            const int load = g_background.load + 1;
            g_background = BackgroundImage();
            g_background.load = load;
            image->Source = nullptr;
            image->Visibility = Visibility::Collapsed;
        }
        else
        {
            reply("");
            return;
        }
        reply("[null]");
    }
    catch (Exception^)
    {
        reply("[null]");
    }
}

static void OnUrlLauncher(const std::string& method, String^ json, std::function<void(const std::string&)> reply)
{
    try
    {
        auto uri = ref new Uri(JsonObject::Parse(json)->GetNamedString(L"args"));
        if (method == "canLaunch")
        {
            reply(uri->SchemeName->IsEmpty() ? "[false]" : "[true]");
            return;
        }
        if (method == "launch")
        {
            concurrency::create_task(Windows::System::Launcher::LaunchUriAsync(uri)).then([reply](concurrency::task<bool> done) {
                bool ok = false;
                try { ok = done.get(); } catch (Exception^) {}
                reply(ok ? "[true]" : "[false]");
            });
            return;
        }
        reply("");
    }
    catch (Exception^)
    {
        reply("[false]");
    }
}

// What the app last asked to share. The share UI asks for it in DataRequested once it opens.
struct ShareData { std::wstring title, text, uri; std::vector<std::wstring> files; };
static ShareData g_share;
static bool g_shareHooked = false;

static void OnShareRequested(Windows::ApplicationModel::DataTransfer::DataRequestedEventArgs^ e)
{
    auto request = e->Request;
    auto package = request->Data;
    package->Properties->Title = ref new String(g_share.title.empty() ? L"Share" : g_share.title.c_str());
    if (!g_share.text.empty()) package->SetText(ref new String(g_share.text.c_str()));
    if (!g_share.uri.empty()) package->SetWebLink(ref new Uri(ref new String(g_share.uri.c_str())));
    if (g_share.files.empty()) return;
    auto deferral = request->GetDeferral();
    auto items = ref new Platform::Collections::Vector<Windows::Storage::IStorageItem^>();
    concurrency::task<void> chain = concurrency::task_from_result();
    for (const std::wstring& path : g_share.files)
    {
        String^ p = ref new String(path.c_str());
        chain = chain.then([p] { return concurrency::create_task(Windows::Storage::StorageFile::GetFileFromPathAsync(p)); })
            .then([items](Windows::Storage::StorageFile^ file) { items->Append(file); });
    }
    chain.then([package, items, deferral](concurrency::task<void> done) {
        try { done.get(); package->SetStorageItems(items); } catch (Exception^) {}
        deferral->Complete();
    });
}

// lumia/share from the entry point's share_plus replacement: opens the phone's share UI.
// The share UI does not say what the user picked, so the reply only says whether it opened.
static void OnShare(const std::string& method, String^ json, std::function<void(const std::string&)> reply)
{
    using namespace Windows::ApplicationModel::DataTransfer;
    try
    {
        if (method != "share") { reply(""); return; }
        auto args = JsonObject::Parse(json)->GetNamedObject(L"args");
        ShareData data;
        data.title = args->GetNamedString(L"title", L"")->Data();
        data.text = args->GetNamedString(L"text", L"")->Data();
        data.uri = args->GetNamedString(L"uri", L"")->Data();
        auto files = args->GetNamedArray(L"files", ref new JsonArray());
        for (unsigned int i = 0; i < files->Size; i++) data.files.push_back(files->GetStringAt(i)->Data());
        g_share = data;
        if (!g_shareHooked)
        {
            g_shareHooked = true;
            DataTransferManager::GetForCurrentView()->DataRequested +=
                ref new TypedEventHandler<DataTransferManager^, DataRequestedEventArgs^>(
                    [](DataTransferManager^, DataRequestedEventArgs^ e) { OnShareRequested(e); });
        }
        DataTransferManager::ShowShareUI();
        reply("[true]");
    }
    catch (Exception^)
    {
        reply("[false]");
    }
}

// Flutter's standard method codec, as much of it as the plugin channels below need. A plugin
// whose Windows code is C++ talks over these channels, so the runner can answer them in its
// place without a Dart replacement.
static std::string StandardMethod(const std::string& body)
{
    if (body.size() < 2 || static_cast<uint8_t>(body[0]) != 7) return "";
    size_t size = static_cast<uint8_t>(body[1]);
    size_t at = 2;
    if (size == 254 && body.size() >= 4) { size = static_cast<uint8_t>(body[2]) | static_cast<uint8_t>(body[3]) << 8; at = 4; }
    else if (size >= 254) return "";
    return body.size() < at + size ? "" : body.substr(at, size);
}

static std::string StandardString(const std::string& text)
{
    std::string out(1, '\x07');
    if (text.size() < 254) out += static_cast<char>(text.size());
    else { out += '\xFE'; out += static_cast<char>(text.size() & 0xFF); out += static_cast<char>(text.size() >> 8); }
    return out + text;
}

static std::string StandardInt(int32_t value)
{
    std::string out(1, '\x03');
    out.append(reinterpret_cast<const char*>(&value), 4);
    return out;
}

// The success envelope around a value.
static std::string StandardReply(const std::string& value) { return std::string(1, '\0') + value; }

static const char* BatteryState(Windows::Devices::Power::BatteryReport^ report)
{
    using Windows::System::Power::BatteryStatus;
    const BatteryStatus status = report->Status;
    return status == BatteryStatus::Charging ? "charging"
        : status == BatteryStatus::Discharging ? "discharging"
        : status == BatteryStatus::Idle ? "full" : "unknown";
}

static std::string ConnectivityKind()
{
    try
    {
        auto profile = Windows::Networking::Connectivity::NetworkInformation::GetInternetConnectionProfile();
        if (profile == nullptr) return "none";
        return profile->IsWlanConnectionProfile ? "wifi" : profile->IsWwanConnectionProfile ? "mobile" : "other";
    }
    catch (Exception^)
    {
        return "none";
    }
}

static std::string ConnectivityList() { return std::string("\x0C\x01", 2) + StandardString(ConnectivityKind()); }

// battery_plus: the level and state of the phone's battery, and whether Battery saver is on.
static void OnBattery(const std::string& method, std::function<void(const std::string&)> reply)
{
    try
    {
        auto report = Windows::Devices::Power::Battery::AggregateBattery->GetReport();
        if (method == "getBatteryLevel")
        {
            auto remaining = report->RemainingCapacityInMilliwattHours;
            auto full = report->FullChargeCapacityInMilliwattHours;
            if (remaining == nullptr || full == nullptr || full->Value <= 0) { reply(StandardReply(StandardInt(-1))); return; }
            reply(StandardReply(StandardInt(static_cast<int32_t>(remaining->Value * 100.0 / full->Value + 0.5))));
            return;
        }
        if (method == "getBatteryState")
        {
            reply(StandardReply(StandardString(BatteryState(report))));
            return;
        }
        reply("");
    }
    catch (Exception^)
    {
        reply("");
    }
}

// connectivity_plus: what the internet connection goes through, as a list of one name.
static void OnConnectivity(const std::string& method, std::function<void(const std::string&)> reply)
{
    if (method != "check") { reply(""); return; }
    reply(StandardReply(ConnectivityList()));
}

// The two plugins' event channels: on listen, the current state, then each change, as the
// desktop plugins do. Change events arrive on other threads; a repeat of the last state is
// not sent.
static const char kChargingChannel[] = "dev.fluttercommunity.plus/charging";
static const char kConnectivityChannel[] = "dev.fluttercommunity.plus/connectivity_status";
static Windows::Foundation::EventRegistrationToken g_batteryToken, g_networkToken;
static bool g_batteryListening = false, g_networkListening = false;
static std::mutex g_eventMutex;
static std::string g_lastBattery, g_lastNetwork;

static void SendEvent(const char* channel, std::string& last, const std::string& value)
{
    {
        std::lock_guard<std::mutex> lock(g_eventMutex);
        if (value == last) return;
        last = value;
    }
    FlutterSendMessage(channel, StandardReply(value));
}

static void SendBatteryEvent()
{
    try
    {
        SendEvent(kChargingChannel, g_lastBattery,
            StandardString(BatteryState(Windows::Devices::Power::Battery::AggregateBattery->GetReport())));
    }
    catch (Exception^) {}
}

static void SendNetworkEvent() { SendEvent(kConnectivityChannel, g_lastNetwork, ConnectivityList()); }

static void OnPlusEvents(bool battery, const std::string& method, std::function<void(const std::string&)> reply)
{
    using namespace Windows::Devices::Power;
    using Windows::Networking::Connectivity::NetworkInformation;
    using Windows::Networking::Connectivity::NetworkStatusChangedEventHandler;
    const std::string null = StandardReply(std::string(1, '\0'));
    try
    {
        if (method == "listen")
        {
            if (battery && !g_batteryListening)
                g_batteryToken = Battery::AggregateBattery->ReportUpdated +=
                    ref new Windows::Foundation::TypedEventHandler<Battery^, Object^>([](Battery^, Object^) { SendBatteryEvent(); });
            if (!battery && !g_networkListening)
                g_networkToken = NetworkInformation::NetworkStatusChanged +=
                    ref new NetworkStatusChangedEventHandler([](Object^) { SendNetworkEvent(); });
            (battery ? g_batteryListening : g_networkListening) = true;
            {
                std::lock_guard<std::mutex> lock(g_eventMutex);
                (battery ? g_lastBattery : g_lastNetwork).clear();
            }
            reply(null);
            if (battery) SendBatteryEvent(); else SendNetworkEvent();
            return;
        }
        if (method == "cancel")
        {
            if (battery && g_batteryListening) Battery::AggregateBattery->ReportUpdated -= g_batteryToken;
            if (!battery && g_networkListening) NetworkInformation::NetworkStatusChanged -= g_networkToken;
            (battery ? g_batteryListening : g_networkListening) = false;
            reply(null);
            return;
        }
    }
    catch (Exception^) {}
    reply("");
}

// geolocator: answers geolocator_windows' channels from Windows.Devices.Geolocation, as its C++
// code does on the desktop. The codec aligns a double to 8 bytes from the message's start.
static void PutKey(std::string& out, const char* key) { out += StandardString(key); }

static void PutDouble(std::string& out, double value)
{
    if (value != value) value = 0;
    out += '\x06';
    while (out.size() % 8 != 0) out += '\0';
    out.append(reinterpret_cast<const char*>(&value), 8);
}

static double BoxedDouble(Platform::IBox<double>^ value) { return value == nullptr ? 0 : value->Value; }

static std::string StandardError(const char* code, const std::string& message)
{
    return std::string(1, '\x01') + StandardString(code) + StandardString(message) + std::string(1, '\0');
}

static std::string PositionReply(Windows::Devices::Geolocation::Geoposition^ position)
{
    auto coordinate = position->Coordinate;
    auto point = coordinate->Point->Position;
    // DateTime counts 100 ns from 1601; Dart wants milliseconds from 1970.
    const int64_t ms = (coordinate->Timestamp.UniversalTime - 116444736000000000LL) / 10000;
    std::string out(1, '\0');
    out += '\x0D';
    out += static_cast<char>(9);
    PutKey(out, "latitude"); PutDouble(out, point.Latitude);
    PutKey(out, "longitude"); PutDouble(out, point.Longitude);
    PutKey(out, "timestamp"); out += '\x04'; out.append(reinterpret_cast<const char*>(&ms), 8);
    PutKey(out, "altitude"); PutDouble(out, point.Altitude);
    PutKey(out, "altitude_accuracy"); PutDouble(out, BoxedDouble(coordinate->AltitudeAccuracy));
    PutKey(out, "accuracy"); PutDouble(out, coordinate->Accuracy);
    PutKey(out, "heading"); PutDouble(out, BoxedDouble(coordinate->Heading));
    PutKey(out, "speed"); PutDouble(out, BoxedDouble(coordinate->Speed));
    PutKey(out, "is_mocked"); out += '\x02';
    return out;
}

static std::string ErrorText(Exception^ e)
{
    char text[32];
    sprintf_s(text, "HRESULT 0x%08X", static_cast<unsigned>(e->HResult));
    return text;
}

static std::string PositionError(Exception^ e)
{
    return StandardError(e->HResult == static_cast<int>(0x80070005) ? "PERMISSION_DENIED" : "UNKNOWN_ERROR", ErrorText(e));
}

static const char kGeolocatorChannel[] = "flutter.baseflow.com/geolocator";
static const char kPositionChannel[] = "flutter.baseflow.com/geolocator_updates";
static const char kLocationServiceChannel[] = "flutter.baseflow.com/geolocator_service_updates";
static Windows::Devices::Geolocation::Geolocator^ g_positionWatch;
static Windows::Devices::Geolocation::Geolocator^ g_serviceWatch;
static Windows::Foundation::EventRegistrationToken g_positionToken, g_serviceToken;

static void OnGeolocator(const std::string& method, std::function<void(const std::string&)> reply)
{
    using namespace Windows::Devices::Geolocation;
    try
    {
        if (method == "isLocationServiceEnabled")
        {
            const PositionStatus status = (ref new Geolocator())->LocationStatus;
            reply(StandardReply(std::string(1, status != PositionStatus::Disabled && status != PositionStatus::NotAvailable ? '\x01' : '\x02')));
            return;
        }
        if (method == "checkPermission" || method == "requestPermission")
        {
            // As on the desktop: the phone asks the user the first time, and remembers the answer.
            concurrency::create_task(Geolocator::RequestAccessAsync()).then([reply](concurrency::task<GeolocationAccessStatus> task) {
                try
                {
                    const GeolocationAccessStatus access = task.get();
                    reply(StandardReply(StandardInt(access == GeolocationAccessStatus::Allowed ? 2 : access == GeolocationAccessStatus::Denied ? 0 : 1)));
                }
                catch (Exception^ e)
                {
                    reply(StandardError("PERMISSION_DEFINITIONS_NOT_FOUND", ErrorText(e)));
                }
            });
            return;
        }
        if (method == "getLocationAccuracy")
        {
            reply(StandardReply(StandardInt(0)));
            return;
        }
        if (method == "getCurrentPosition" || method == "getLastKnownPosition")
        {
            auto locator = ref new Geolocator();
            Windows::Foundation::TimeSpan age{ 36000000000LL }, timeout{ 300000000LL };
            auto operation = method == "getCurrentPosition" ? locator->GetGeopositionAsync() : locator->GetGeopositionAsync(age, timeout);
            concurrency::create_task(operation).then([reply, locator](concurrency::task<Geoposition^> task) {
                try
                {
                    reply(PositionReply(task.get()));
                }
                catch (Exception^ e)
                {
                    reply(PositionError(e));
                }
            });
            return;
        }
        if (method == "openAppSettings" || method == "openLocationSettings")
        {
            concurrency::create_task(Windows::System::Launcher::LaunchUriAsync(ref new Uri(L"ms-settings:privacy-location")))
                .then([reply](concurrency::task<bool> task) {
                    bool opened = false;
                    try { opened = task.get(); } catch (Exception^) {}
                    reply(StandardReply(std::string(1, opened ? '\x01' : '\x02')));
                });
            return;
        }
    }
    catch (Exception^ e)
    {
        reply(PositionError(e));
        return;
    }
    reply("");
}

// The position stream and the service status stream. Arguments to listen (accuracy, distance
// filter) are not read: the stream asks for high accuracy and every move.
static void OnGeolocatorEvents(bool positions, const std::string& method, std::function<void(const std::string&)> reply)
{
    using namespace Windows::Devices::Geolocation;
    const std::string null = StandardReply(std::string(1, '\0'));
    try
    {
        if (method == "listen" && positions)
        {
            if (g_positionWatch != nullptr) g_positionWatch->PositionChanged -= g_positionToken;
            g_positionWatch = ref new Geolocator();
            g_positionWatch->DesiredAccuracy = PositionAccuracy::High;
            g_positionWatch->MovementThreshold = 0;
            g_positionToken = g_positionWatch->PositionChanged += ref new Windows::Foundation::TypedEventHandler<Geolocator^, PositionChangedEventArgs^>(
                [](Geolocator^, PositionChangedEventArgs^ e) { FlutterSendMessage(kPositionChannel, PositionReply(e->Position)); });
            reply(null);
            return;
        }
        if (method == "listen")
        {
            if (g_serviceWatch != nullptr) g_serviceWatch->StatusChanged -= g_serviceToken;
            g_serviceWatch = ref new Geolocator();
            g_serviceToken = g_serviceWatch->StatusChanged += ref new Windows::Foundation::TypedEventHandler<Geolocator^, StatusChangedEventArgs^>(
                [](Geolocator^, StatusChangedEventArgs^ e) {
                    const bool on = e->Status != PositionStatus::Disabled && e->Status != PositionStatus::NotAvailable;
                    FlutterSendMessage(kLocationServiceChannel, StandardReply(StandardInt(on ? 1 : 0)));
                });
            reply(null);
            return;
        }
        if (method == "cancel")
        {
            if (positions && g_positionWatch != nullptr) g_positionWatch->PositionChanged -= g_positionToken;
            if (!positions && g_serviceWatch != nullptr) g_serviceWatch->StatusChanged -= g_serviceToken;
            (positions ? g_positionWatch : g_serviceWatch) = nullptr;
            reply(null);
            return;
        }
    }
    catch (Exception^ e)
    {
        reply(StandardError("LOCATION_UPDATE_FAILURE", ErrorText(e)));
        return;
    }
    reply("");
}

// lumia/wakelock from the entry point's wakelock_plus replacement: keeps the screen on while
// the app asks for it.
static Windows::System::Display::DisplayRequest^ g_displayRequest;
static bool g_screenKeptOn = false;

static void OnWakelock(const std::string& method, String^ json, std::function<void(const std::string&)> reply)
{
    try
    {
        if (method != "toggle") { reply(""); return; }
        const bool enable = JsonObject::Parse(json)->GetNamedBoolean(L"args");
        if (!g_displayRequest) g_displayRequest = ref new Windows::System::Display::DisplayRequest();
        if (enable && !g_screenKeptOn) g_displayRequest->RequestActive();
        if (!enable && g_screenKeptOn) g_displayRequest->RequestRelease();
        g_screenKeptOn = enable;
        reply("[true]");
    }
    catch (Exception^)
    {
        reply("[false]");
    }
}

// SystemChrome.setPreferredOrientations. Flutter's landscapeLeft is the phone turned counterclockwise,
// which Windows calls Landscape. An empty list lets the phone turn freely.
static void OnPreferredOrientations(String^ json, std::function<void(const std::string&)> reply)
{
    using Windows::Graphics::Display::DisplayOrientations;
    try
    {
        DisplayOrientations wanted = DisplayOrientations::None;
        JsonArray^ list = JsonObject::Parse(json)->GetNamedArray(L"args");
        for (unsigned i = 0; i < list->Size; ++i)
        {
            String^ name = list->GetStringAt(i);
            if (name == L"DeviceOrientation.portraitUp") wanted = wanted | DisplayOrientations::Portrait;
            else if (name == L"DeviceOrientation.portraitDown") wanted = wanted | DisplayOrientations::PortraitFlipped;
            else if (name == L"DeviceOrientation.landscapeLeft") wanted = wanted | DisplayOrientations::Landscape;
            else if (name == L"DeviceOrientation.landscapeRight") wanted = wanted | DisplayOrientations::LandscapeFlipped;
        }
        Windows::Graphics::Display::DisplayInformation::AutoRotationPreferences = wanted;
        TextLog(L"preferred orientations " + std::to_wstring(static_cast<int>(wanted)));
        reply("[null]");
    }
    catch (Exception^)
    {
        reply("[null]");
    }
}

// Clipboard calls from flutter/platform, run on the UI thread. Replies use the JSON method
// codec's success envelope, a one-element list.
static void OnClipboard(const std::string& method, String^ json, std::function<void(const std::string&)> reply)
{
    using namespace Windows::ApplicationModel::DataTransfer;
    try
    {
        if (method == "Clipboard.setData")
        {
            JsonObject^ args = JsonObject::Parse(json)->GetNamedObject(L"args");
            auto package = ref new DataPackage();
            package->SetText(args->GetNamedString(L"text", L""));
            Clipboard::SetContent(package);
            reply("[null]");
            return;
        }
        DataPackageView^ content = Clipboard::GetContent();
        const bool hasText = content != nullptr && content->Contains(StandardDataFormats::Text);
        if (method == "Clipboard.hasStrings")
        {
            reply(hasText ? "[{\"value\":true}]" : "[{\"value\":false}]");
            return;
        }
        if (method == "Clipboard.getData" && hasText)
        {
            concurrency::create_task(content->GetTextAsync()).then([reply](concurrency::task<String^> got) {
                try
                {
                    reply("[{\"text\":" + Utf8(JsonValue::CreateStringValue(got.get())->Stringify()->Data()) + "}]");
                }
                catch (Exception^)
                {
                    reply("[null]");
                }
            });
            return;
        }
        reply("[null]");
    }
    catch (Exception^ e)
    {
        reply("[null]");
    }
}

std::string MainPage::Remote(const std::string& path)
{
    if (path == "/ping")
    {
        auto id = Windows::ApplicationModel::Package::Current->Id;
        auto v = id->Version;
        return Utf8(id->Name->Data()) + " " + std::to_string(v.Major) + "." + std::to_string(v.Minor) + "." +
            std::to_string(v.Build) + "." + std::to_string(v.Revision);
    }
    if (path.compare(0, 6, "/file/") == 0) return ReadLocalFile(path.substr(6));
    if (path == "/certstores")
    {
        // How many certificates each system store shows this app (docs/how-it-works.md, HTTPS).
        std::string out;
        const DWORD locations[] = { CERT_SYSTEM_STORE_CURRENT_USER, CERT_SYSTEM_STORE_LOCAL_MACHINE };
        const char* locationNames[] = { "CurrentUser", "LocalMachine" };
        const wchar_t* stores[] = { L"ROOT", L"AuthRoot", L"CA" };
        for (int l = 0; l < 2; l++)
        {
            for (const wchar_t* store : stores)
            {
                HCERTSTORE h = CertOpenStore(CERT_STORE_PROV_SYSTEM_W, 0, 0,
                    locations[l] | CERT_STORE_READONLY_FLAG | CERT_STORE_OPEN_EXISTING_FLAG, store);
                int count = 0;
                if (h != nullptr)
                {
                    PCCERT_CONTEXT cert = nullptr;
                    while ((cert = CertEnumCertificatesInStore(h, cert)) != nullptr) count++;
                    CertCloseStore(h, 0);
                }
                out += std::string(locationNames[l]) + "\\" + Utf8(store) + ": " +
                    (h == nullptr ? "cannot open, error " + std::to_string(GetLastError()) : std::to_string(count)) + "\n";
            }
        }
        return out;
    }
    if (path == "/textlog")
    {
        std::lock_guard<std::mutex> lock(g_textLogMutex);
        return g_textLog;
    }
    if (path == "/back")
    {
        FlutterBack();
        return "sent";
    }
    if (path.compare(0, 5, "/tap/") == 0)
    {
        // A tap at x/y in view pixels, as a finger would make it.
        float x = static_cast<float>(atof(path.c_str() + 5));
        size_t slash = path.find('/', 5);
        float y = slash == std::string::npos ? 0 : static_cast<float>(atof(path.c_str() + slash + 1));
        Dispatcher->RunAsync(Windows::UI::Core::CoreDispatcherPriority::Normal,
            ref new Windows::UI::Core::DispatchedHandler([x, y] {
                FramePresenterPointer(x, y, 0);
                FramePresenterPointer(x, y, 2);
            }));
        return "sent";
    }
    if (path.compare(0, 13, "/renderscale/") == 0)
    {
        // Overrides the package's render scale from the next start on; 0 goes back to it.
        const double r = atof(path.c_str() + 13);
        auto values = Windows::Storage::ApplicationData::Current->LocalSettings->Values;
        if (r > 0 && r <= 1) values->Insert(L"RenderScale", r);
        else values->Remove(L"RenderScale");
        return "render scale " + path.substr(13);
    }
    if (path.compare(0, 8, "/upload/") == 0)
    {
        // The frame upload method (FlutterHost) from the next start on; -1 goes back to the default.
        const int method = atoi(path.c_str() + 8);
        auto values = Windows::Storage::ApplicationData::Current->LocalSettings->Values;
        if (method >= 0 && method <= 5) values->Insert(L"UploadMethod", method);
        else values->Remove(L"UploadMethod");
        return "upload method " + path.substr(8);
    }
    if (path.compare(0, 13, "/orientation/") == 0)
    {
        // Turns the screen as the phone's sensor would: landscape, portrait or any.
        using Windows::Graphics::Display::DisplayOrientations;
        const std::string want = path.substr(13);
        const DisplayOrientations o = want == "landscape" ? DisplayOrientations::Landscape
            : want == "portrait" ? DisplayOrientations::Portrait
            : DisplayOrientations::None;
        Dispatcher->RunAsync(Windows::UI::Core::CoreDispatcherPriority::Normal,
            ref new Windows::UI::Core::DispatchedHandler([o] {
                Windows::Graphics::Display::DisplayInformation::AutoRotationPreferences = o;
            }));
        return "orientation " + want;
    }
    if (path.compare(0, 6, "/drag/") == 0)
    {
        // A finger drag from x1/y1 to x2/y2 in view pixels over ms milliseconds, one move per 16 ms.
        std::array<float, 5> v = { { 0, 0, 0, 0, 300 } };
        size_t at = 6;
        for (int i = 0; i < 5 && at != std::string::npos && at < path.size(); i++)
        {
            v[i] = static_cast<float>(atof(path.c_str() + at));
            at = path.find('/', at);
            if (at != std::string::npos) at++;
        }
        auto dispatcher = Dispatcher;
        std::thread([dispatcher, v] {
            const int steps = (std::max)(1, static_cast<int>(v[4] / 16));
            for (int i = 0; i <= steps; i++)
            {
                const float t = static_cast<float>(i) / steps;
                const float x = v[0] + (v[2] - v[0]) * t, y = v[1] + (v[3] - v[1]) * t;
                const int kind = i == 0 ? 0 : 1;
                dispatcher->RunAsync(Windows::UI::Core::CoreDispatcherPriority::Normal,
                    ref new Windows::UI::Core::DispatchedHandler([x, y, kind] { FramePresenterPointer(x, y, kind); }));
                std::this_thread::sleep_for(std::chrono::milliseconds(16));
            }
            const float x = v[2], y = v[3];
            dispatcher->RunAsync(Windows::UI::Core::CoreDispatcherPriority::Normal,
                ref new Windows::UI::Core::DispatchedHandler([x, y] { FramePresenterPointer(x, y, 2); }));
        }).detach();
        return "sent";
    }
    if (path.compare(0, 6, "/type/") == 0)
    {
        // Text typed on the keyboard, %20 for a space; "/type/%0A" presses Enter.
        std::string text;
        for (size_t i = 6; i < path.size(); i++)
        {
            if (path[i] == '%' && i + 2 < path.size())
            {
                text += static_cast<char>(strtol(path.substr(i + 1, 2).c_str(), nullptr, 16));
                i += 2;
            }
            else text += path[i];
        }
        auto entry = TextEntry;
        String^ typed = ref new String(Widen(text).c_str());
        Dispatcher->RunAsync(Windows::UI::Core::CoreDispatcherPriority::Normal,
            ref new Windows::UI::Core::DispatchedHandler([entry, typed] {
                if (typed == L"\n" && !g_textMultiline)
                {
                    SendTextAction(g_textAction);
                    return;
                }
                // Like a keyboard: replace the box's selection, then put the caret after the text.
                std::wstring box(entry->Text->Data());
                size_t start = (std::min)(static_cast<size_t>((std::max)(entry->SelectionStart, 0)), box.size());
                size_t length = (std::min)(static_cast<size_t>((std::max)(entry->SelectionLength, 0)), box.size() - start);
                box.replace(start, length, typed->Data());
                entry->Text = ref new String(box.c_str());
                entry->Select(static_cast<int>(start + typed->Length()), 0);
                TextLog(L"typed, the box holds \"" + std::wstring(entry->Text->Data()) + L"\"");
            }));
        return "typed into client " + std::to_string(g_textClient) + " after " + std::to_string(g_textMessages) + " text input messages";
    }
    std::lock_guard<std::mutex> lock(g_remoteMutex);
    if (path == "/onlaunch") return Utf8(g_launchText);
    if (path == "/status") return g_running ? "running" : (g_lastResult.empty() ? "idle" : "done");
    if (path == "/result") return Utf8(g_lastResult);
    if (path.compare(0, 18, "/run/flutter-full/") == 0)
    {
        if (g_running || started) return "busy";
        g_running = true;
        int seconds = atoi(path.c_str() + 18);
        size_t slash = path.find('/', 18);
        int script = slash == std::string::npos ? 0 : atoi(path.c_str() + slash + 1);
        Dispatcher->RunAsync(Windows::UI::Core::CoreDispatcherPriority::Normal,
            ref new Windows::UI::Core::DispatchedHandler([this, seconds, script] { Start(seconds, script); }));
        return "started";
    }
    return "unknown path " + path;
}

// Shows the Flutter app on the whole screen: the status bar is hidden, the view follows the
// flutter-lumia.ps1 -RenderScale writes the fraction of the screen's resolution that Flutter
// draws at; the GPU stretches the frames to the screen. The test server's /renderscale/ overrides it.
static float RenderScale()
{
    auto values = Windows::Storage::ApplicationData::Current->LocalSettings->Values;
    if (values->HasKey(L"RenderScale"))
        return static_cast<float>(safe_cast<double>(values->Lookup(L"RenderScale")));
    std::wstring file(Windows::ApplicationModel::Package::Current->InstalledLocation->Path->Data());
    file += L"\\flutter_assets\\lumia-render-scale.txt";
    FILE* f = nullptr;
    float r = 1;
    if (_wfopen_s(&f, file.c_str(), L"r") == 0 && f)
    {
        if (fscanf_s(f, "%f", &r) != 1) r = 1;
        fclose(f);
    }
    return r > 0 && r <= 1 ? r : 1;
}

// panel's size, the back button and suspend and resume go to the app, and Flutter runs until
// the app closes. A report goes to the local folder after `seconds`.
void MainPage::Start(int seconds, int script)
{
    if (started) return;
    started = true;
    {
        std::lock_guard<std::mutex> lock(g_remoteMutex);
        g_running = true;
    }
    auto view = Windows::UI::ViewManagement::ApplicationView::GetForCurrentView();
    bool fullScreen = view->TryEnterFullScreenMode();
    // A lock from an earlier run (the test server's /orientation route) must not outlive it.
    Windows::Graphics::Display::DisplayInformation::AutoRotationPreferences = Windows::Graphics::Display::DisplayOrientations::None;
    auto display = Windows::Graphics::Display::DisplayInformation::GetForCurrentView();
    display->OrientationChanged += ref new TypedEventHandler<Windows::Graphics::Display::DisplayInformation^, Object^>(
        [](Windows::Graphics::Display::DisplayInformation^ d, Object^) {
            TextLog(L"orientation " + std::to_wstring(static_cast<int>(d->CurrentOrientation)));
        });
    float scale = static_cast<float>(display->RawPixelsPerViewPixel);
    if (scale <= 0) scale = 1;
    const float renderScale = RenderScale();
    FramePresenterSetRenderScale(renderScale);
    scale *= renderScale;
    auto bounds = Window::Current->Bounds;
    int width = static_cast<int>(bounds.Width * scale + 0.5f);
    int height = static_cast<int>(bounds.Height * scale + 0.5f);
    FlutterSetView(width, height, scale);
    FullPanel->SizeChanged += ref new SizeChangedEventHandler([](Object^, SizeChangedEventArgs^ e) {
        float s = FramePresenterScale();
        FlutterSetView(static_cast<int>(e->NewSize.Width * s + 0.5f), static_cast<int>(e->NewSize.Height * s + 0.5f), s);
    });
    auto panel = FullPanel;
    panel->ManipulationMode = Windows::UI::Xaml::Input::ManipulationModes::All;
    panel->PointerPressed += ref new Windows::UI::Xaml::Input::PointerEventHandler(
        [panel](Object^, Windows::UI::Xaml::Input::PointerRoutedEventArgs^ e) {
            auto at = e->GetCurrentPoint(panel)->Position;
            panel->CapturePointer(e->Pointer);
            FramePresenterPointer(at.X, at.Y, 0);
            e->Handled = true;
        });
    panel->PointerMoved += ref new Windows::UI::Xaml::Input::PointerEventHandler(
        [panel](Object^, Windows::UI::Xaml::Input::PointerRoutedEventArgs^ e) {
            auto point = e->GetCurrentPoint(panel);
            if (!point->IsInContact) return;
            FramePresenterPointer(point->Position.X, point->Position.Y, 1);
            e->Handled = true;
        });
    panel->PointerReleased += ref new Windows::UI::Xaml::Input::PointerEventHandler(
        [panel](Object^, Windows::UI::Xaml::Input::PointerRoutedEventArgs^ e) {
            auto at = e->GetCurrentPoint(panel)->Position;
            FramePresenterPointer(at.X, at.Y, 2);
            e->Handled = true;
        });
    Windows::UI::Core::SystemNavigationManager::GetForCurrentView()->BackRequested +=
        ref new EventHandler<Windows::UI::Core::BackRequestedEventArgs^>([](Object^, Windows::UI::Core::BackRequestedEventArgs^ e) {
            FlutterBack();
            e->Handled = true;
        });
    Application::Current->Suspending += ref new SuspendingEventHandler([](Object^, Windows::ApplicationModel::SuspendingEventArgs^) {
        FlutterLifecycle("AppLifecycleState.paused");
    });
    Application::Current->Resuming += ref new EventHandler<Object^>([](Object^, Object^) {
        FlutterLifecycle("AppLifecycleState.resumed");
    });

    auto colours = ref new Windows::UI::ViewManagement::UISettings();
    auto background = colours->GetColorValue(Windows::UI::ViewManagement::UIColorType::Background);
    bool dark = background.R + background.G + background.B < 384;
    auto clocks = Windows::System::UserProfile::GlobalizationPreferences::Clocks;
    bool use24h = clocks->Size > 0 && clocks->GetAt(0) == L"24HourClock";
    auto languages = Windows::System::UserProfile::GlobalizationPreferences::Languages;
    std::wstring language = languages->Size > 0 ? languages->GetAt(0)->Data() : L"en-US";
    auto dispatcher = Dispatcher;
    auto entry = TextEntry;
    auto nativeBackground = NativeBackground;
    auto backgroundPan = BackgroundPan;
    FlutterSetPlatformCalls([dispatcher, nativeBackground, backgroundPan](const std::string& channel, const std::string& method,
        const std::string& body, std::function<void(const std::string&)> reply) {
        String^ json = ref new String(Widen(body).c_str());
        if (channel == "winphone/background")
        {
            dispatcher->RunAsync(Windows::UI::Core::CoreDispatcherPriority::High,
                ref new Windows::UI::Core::DispatchedHandler([method, json, reply, nativeBackground, backgroundPan] {
                    OnBackground(method, json, reply, nativeBackground, backgroundPan);
                }));
            return true;
        }
        if (channel == "lumia/url_launcher")
        {
            dispatcher->RunAsync(Windows::UI::Core::CoreDispatcherPriority::Normal,
                ref new Windows::UI::Core::DispatchedHandler([method, json, reply] { OnUrlLauncher(method, json, reply); }));
            return true;
        }
        if (channel == "lumia/install")
        {
            dispatcher->RunAsync(Windows::UI::Core::CoreDispatcherPriority::Normal,
                ref new Windows::UI::Core::DispatchedHandler([method, json, reply] { OnInstallCall(method, json, reply); }));
            return true;
        }
        if (channel == "lumia/install/progress")
        {
            OnInstallProgressCall(method, reply);
            return true;
        }
        if (channel == "lumia/share")
        {
            dispatcher->RunAsync(Windows::UI::Core::CoreDispatcherPriority::Normal,
                ref new Windows::UI::Core::DispatchedHandler([method, json, reply] { OnShare(method, json, reply); }));
            return true;
        }
        if (channel == "dev.fluttercommunity.plus/battery" || channel == "dev.fluttercommunity.plus/connectivity")
        {
            const std::string call = StandardMethod(body);
            const bool battery = channel == "dev.fluttercommunity.plus/battery";
            dispatcher->RunAsync(Windows::UI::Core::CoreDispatcherPriority::Normal,
                ref new Windows::UI::Core::DispatchedHandler([call, battery, reply] {
                    if (battery) OnBattery(call, reply); else OnConnectivity(call, reply);
                }));
            return true;
        }
        if (channel == kChargingChannel || channel == kConnectivityChannel)
        {
            const std::string call = StandardMethod(body);
            const bool battery = channel == kChargingChannel;
            dispatcher->RunAsync(Windows::UI::Core::CoreDispatcherPriority::Normal,
                ref new Windows::UI::Core::DispatchedHandler([call, battery, reply] { OnPlusEvents(battery, call, reply); }));
            return true;
        }
        if (channel == kGeolocatorChannel || channel == kPositionChannel || channel == kLocationServiceChannel)
        {
            const std::string call = StandardMethod(body);
            const int kind = channel == kGeolocatorChannel ? 0 : channel == kPositionChannel ? 1 : 2;
            dispatcher->RunAsync(Windows::UI::Core::CoreDispatcherPriority::Normal,
                ref new Windows::UI::Core::DispatchedHandler([call, kind, reply] {
                    if (kind == 0) OnGeolocator(call, reply); else OnGeolocatorEvents(kind == 1, call, reply);
                }));
            return true;
        }
        if (channel == "lumia/wakelock")
        {
            dispatcher->RunAsync(Windows::UI::Core::CoreDispatcherPriority::Normal,
                ref new Windows::UI::Core::DispatchedHandler([method, json, reply] { OnWakelock(method, json, reply); }));
            return true;
        }
        if (channel == "flutter/platform" && method == "SystemChrome.setPreferredOrientations")
        {
            dispatcher->RunAsync(Windows::UI::Core::CoreDispatcherPriority::Normal,
                ref new Windows::UI::Core::DispatchedHandler([json, reply] { OnPreferredOrientations(json, reply); }));
            return true;
        }
        if (channel != "flutter/platform" || method.compare(0, 10, "Clipboard.") != 0) return false;
        dispatcher->RunAsync(Windows::UI::Core::CoreDispatcherPriority::Normal,
            ref new Windows::UI::Core::DispatchedHandler([method, json, reply] { OnClipboard(method, json, reply); }));
        return true;
    });
    FlutterSetTextInput([dispatcher, entry](const std::string& json) {
        String^ text = ref new String(Widen(json).c_str());
        dispatcher->RunAsync(Windows::UI::Core::CoreDispatcherPriority::Normal,
            ref new Windows::UI::Core::DispatchedHandler([entry, text] { OnTextInput(entry, text); }));
    });
    // The box's TextChanged and SelectionChanged events did not fire on the 920 (docs/how-it-works.md), so
    // a timer compares the box with what the app last saw while a field is being edited.
    auto textTimer = ref new DispatcherTimer();
    TimeSpan interval;
    interval.Duration = 500000;
    textTimer->Interval = interval;
    textTimer->Tick += ref new EventHandler<Object^>([entry](Object^, Object^) {
        if (g_textClient < 0 || g_textUpdating) return;
        try { SendTextState(entry); }
        catch (Platform::Exception^ e) { TextLog(L"sending the text failed: " + std::to_wstring(e->HResult)); }
    });
    textTimer->Start();
    entry->KeyDown += ref new Windows::UI::Xaml::Input::KeyEventHandler([](Object^, Windows::UI::Xaml::Input::KeyRoutedEventArgs^ e) {
        if (e->Key == Windows::System::VirtualKey::Enter && !g_textMultiline)
        {
            SendTextAction(g_textAction);
            e->Handled = true;
        }
    });
    // The keyboard covers the bottom of the app; the app moves its fields up itself.
    auto keyboard = Windows::UI::ViewManagement::InputPane::GetForCurrentView();
    keyboard->Showing += ref new TypedEventHandler<Windows::UI::ViewManagement::InputPane^, Windows::UI::ViewManagement::InputPaneVisibilityEventArgs^>(
        [](Windows::UI::ViewManagement::InputPane^, Windows::UI::ViewManagement::InputPaneVisibilityEventArgs^ e) {
            e->EnsuredFocusedElementInView = true;
            FlutterSetKeyboard(static_cast<int>(e->OccludedRect.Height * FramePresenterScale() + 0.5f));
            TextLog(L"keyboard shown, " + std::to_wstring(static_cast<int>(e->OccludedRect.Height)) + L" view pixels");
        });
    keyboard->Hiding += ref new TypedEventHandler<Windows::UI::ViewManagement::InputPane^, Windows::UI::ViewManagement::InputPaneVisibilityEventArgs^>(
        [](Windows::UI::ViewManagement::InputPane^, Windows::UI::ViewManagement::InputPaneVisibilityEventArgs^ e) {
            e->EnsuredFocusedElementInView = true;
            FlutterSetKeyboard(0);
        });
    FlutterSetPhone(dark, use24h, language, [dispatcher] {
        dispatcher->RunAsync(Windows::UI::Core::CoreDispatcherPriority::Normal,
            ref new Windows::UI::Core::DispatchedHandler([] { Application::Current->Exit(); }));
    });

    wchar_t setup[400];
    swprintf_s(setup, L"full screen: %ls; window %.0fx%.0f view pixels, %.2f frame pixels per view pixel (render scale %.2f); "
        L"%ls theme, %ls clock, %ls\n",
        fullScreen ? L"yes" : L"no", bounds.Width, bounds.Height, scale, renderScale,
        dark ? L"dark" : L"light", use24h ? L"24-hour" : L"12-hour", language.c_str());
    std::wstring frameSetup = std::wstring(setup) + FramePresenterInit(panel, width, height, true) + L"\n";
    std::wstring local = LocalFolder();
    // The entry point flutter-lumia.ps1 writes gives these folders to path_provider (docs/how-it-works.md).
    FlutterSetEnvironment(L"FLUTTER_LUMIA_LOCAL", local.c_str());
    FlutterSetEnvironment(L"FLUTTER_LUMIA_TEMP", Windows::Storage::ApplicationData::Current->TemporaryFolder->Path->Data());
    // With the windowsPhone platform patch, a debug build compiled without its define reads this.
    FlutterSetEnvironment(L"FLUTTER_WINDOWS_PHONE", L"true");
    std::wstring install(Windows::ApplicationModel::Package::Current->InstalledLocation->Path->Data());
    // A debug build carries the VM service's auth code, which the PC chose, because the phone
    // has no channel that could tell the PC a random one (docs/how-it-works.md).
    // A second line "usb" puts the service on the phone's loopback, which the PC reaches through
    // an IP-over-USB port mapping, so the phone needs no Wi-Fi.
    FILE* codeFile = nullptr;
    bool overUsb = false;
    if (_wfopen_s(&codeFile, (install + L"\\flutter_assets\\winphone-vm-service.txt").c_str(), L"r") == 0 && codeFile)
    {
        wchar_t code[32] = {};
        if (fgetws(code, 32, codeFile))
        {
            std::wstring value(code);
            value.erase(value.find_last_not_of(L"\r\n ") + 1);
            FlutterSetEnvironment(L"DART_VM_SERVICE_AUTH_CODE", value.c_str());
        }
        wchar_t route[16] = {};
        if (fgetws(route, 16, codeFile)) overUsb = wcsncmp(route, L"usb", 3) == 0;
        fclose(codeFile);
    }
    std::wstring address = overUsb ? L"" : ConnectionAddress();
    // A build with a log token serves the app's log to the PC on port 8182, over USB with a
    // second line "usb" or on the Wi-Fi address otherwise (LogServer.h).
    FILE* logFile = nullptr;
    if (_wfopen_s(&logFile, (install + L"\\flutter_assets\\winphone-log.txt").c_str(), L"r") == 0 && logFile)
    {
        char token[64] = {};
        char route[16] = {};
        if (fgets(token, sizeof(token), logFile))
        {
            std::string value(token);
            value.erase(value.find_last_not_of("\r\n ") + 1);
            const bool logOverUsb = fgets(route, sizeof(route), logFile) && strncmp(route, "usb", 3) == 0;
            std::wstring wifi = logOverUsb ? L"" : ConnectionAddress();
            std::string logAddress = logOverUsb ? "127.0.0.1" : std::string(wifi.begin(), wifi.end());
            if (!value.empty() && !logAddress.empty()) StartLogServer(local, value, logAddress, 8182);
        }
        fclose(logFile);
    }
    auto settings = Windows::Storage::ApplicationData::Current->LocalSettings->Values;
    const int upload = settings->HasKey(L"UploadMethod") ? safe_cast<int>(settings->Lookup(L"UploadMethod")) : -1;
    concurrency::create_task([local, install, frameSetup, seconds, script, address, upload] {
        FlutterRun(local, install, seconds, script, upload, 0, address, [frameSetup](const std::wstring& text) {
            std::lock_guard<std::mutex> lock(g_remoteMutex);
            g_running = false;
            g_lastResult = frameSetup + text;
        });
    });
}
