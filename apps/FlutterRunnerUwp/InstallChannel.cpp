#include "pch.h"
#include "InstallChannel.h"
#include "../ThumbTestUwp/FlutterHost.h"
#include "../ThumbTestUwp/RemoteControl.h"
#include "../a32-shared/A32Jit.h"
#include <algorithm>
#include <atomic>
#include <memory>
#include <set>
#include <share.h>
#include <stdio.h>

using namespace Platform;
using namespace Windows::Foundation;
using namespace Windows::Data::Json;
using namespace Windows::Management::Deployment;
using namespace Windows::Storage;

namespace
{
    typedef IAsyncOperationWithProgress<DeploymentResult^, DeploymentProgress> DeployOperation;

    const char kProgressChannel[] = "lumia/install/progress";
    std::atomic<bool> g_progressListening(false);

    std::wstring Widen(const std::string& text)
    {
        if (text.empty()) return L"";
        int size = MultiByteToWideChar(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), nullptr, 0);
        std::wstring wide(size, L'\0');
        MultiByteToWideChar(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), &wide[0], size);
        return wide;
    }

    std::wstring Hex(int value)
    {
        wchar_t text[16];
        swprintf_s(text, L"0x%08X", static_cast<unsigned int>(value));
        return text;
    }

    IJsonValue^ Text(const std::wstring& text) { return JsonValue::CreateStringValue(ref new String(text.c_str())); }
    IJsonValue^ HexOrNull(int value) { return value == 0 ? JsonValue::CreateNullValue() : Text(Hex(value)); }
    std::string Success(IJsonValue^ value) { return "[" + Utf8(value->Stringify()->Data()) + "]"; }

    // The JSON method codec's error envelope: code, message, details.
    std::string Error(const std::string& code, const std::wstring& message)
    {
        return "[\"" + code + "\"," + Utf8(Text(message)->Stringify()->Data()) + ",null]";
    }

    std::string NoCapability()
    {
        return Error("NO_CAPABILITY", L"The app's manifest does not declare packageManagement. Add it to pubspec.yaml as "
            L"flutter_winphone: capabilities: [packageManagement] and build again.");
    }

    // Whether the app's own manifest declares the restricted packageManagement capability, read once
    // from the installed AppxManifest.xml so the error is clear rather than an access denied later.
    bool HasPackageManagement()
    {
        static std::atomic<int> known(-1);
        if (known >= 0) return known == 1;
        std::wstring path(Windows::ApplicationModel::Package::Current->InstalledLocation->Path->Data());
        path += L"\\AppxManifest.xml";
        std::string text;
        FILE* f = _wfsopen(path.c_str(), L"rb", _SH_DENYNO);
        if (f)
        {
            char buffer[4096];
            size_t n;
            while ((n = fread(buffer, 1, sizeof(buffer), f)) > 0) text.append(buffer, n);
            fclose(f);
        }
        known = text.find("Name=\"packageManagement\"") != std::string::npos ? 1 : 0;
        return known == 1;
    }

    JsonObject^ Args(String^ json)
    {
        JsonObject^ message;
        if (!JsonObject::TryParse(json, &message) || !message->HasKey(L"args")) return nullptr;
        IJsonValue^ args = message->GetNamedValue(L"args");
        return args->ValueType == JsonValueType::Object ? args->GetObject() : nullptr;
    }

    std::wstring StringArg(JsonObject^ args, const wchar_t* key)
    {
        String^ name = ref new String(key);
        if (!args || !args->HasKey(name) || args->GetNamedValue(name)->ValueType != JsonValueType::String) return L"";
        return args->GetNamedString(name)->Data();
    }

    // The path when it names a file inside the app's local or temporary folder, otherwise empty.
    std::wstring AppFilePath(JsonObject^ args)
    {
        std::wstring path = StringArg(args, L"path");
        std::replace(path.begin(), path.end(), L'/', L'\\');
        if (path.find(L"\\..\\") != std::wstring::npos ||
            (path.size() >= 3 && path.compare(path.size() - 3, 3, L"\\..") == 0)) return L"";
        auto data = ApplicationData::Current;
        StorageFolder^ roots[] = { data->LocalFolder, data->TemporaryFolder };
        for (StorageFolder^ folder : roots)
        {
            std::wstring root = std::wstring(folder->Path->Data()) + L"\\";
            if (path.size() > root.size() && _wcsnicmp(path.c_str(), root.c_str(), root.size()) == 0) return path;
        }
        return L"";
    }

    bool EndsWith(std::wstring text, const std::wstring& end)
    {
        std::transform(text.begin(), text.end(), text.begin(), ::towlower);
        return text.size() > end.size() && text.compare(text.size() - end.size(), end.size(), end) == 0;
    }

    std::string BadPath(const wchar_t* what)
    {
        return Error("BAD_PATH", std::wstring(L"path must be ") + what + L" inside the app's local or temporary folder.");
    }

    // file:/// and the path with every byte outside the unreserved set escaped.
    Uri^ FileUri(const std::wstring& path)
    {
        std::string bytes = Utf8(path), uri = "file:///";
        for (unsigned char c : bytes)
        {
            if (c == '\\') uri += '/';
            else if ((c < 128 && isalnum(c)) || strchr("-._~:/", c)) uri += static_cast<char>(c);
            else
            {
                char escaped[4];
                sprintf_s(escaped, "%%%02X", c);
                uri += escaped;
            }
        }
        return ref new Uri(ref new String(Widen(uri).c_str()));
    }

    JsonObject^ PackageJson(Windows::ApplicationModel::Package^ package)
    {
        auto id = package->Id;
        auto v = id->Version;
        auto out = ref new JsonObject();
        out->SetNamedValue(L"name", JsonValue::CreateStringValue(id->Name));
        out->SetNamedValue(L"fullName", JsonValue::CreateStringValue(id->FullName));
        out->SetNamedValue(L"version", Text(std::to_wstring(v.Major) + L"." + std::to_wstring(v.Minor) + L"." +
            std::to_wstring(v.Build) + L"." + std::to_wstring(v.Revision)));
        out->SetNamedValue(L"publisher", JsonValue::CreateStringValue(id->Publisher));
        // Packages being installed or removed have no location yet or any more.
        try { out->SetNamedValue(L"installedLocation", JsonValue::CreateStringValue(package->InstalledLocation->Path)); }
        catch (Exception^) {}
        return out;
    }

    std::wstring Lower(std::wstring text)
    {
        std::transform(text.begin(), text.end(), text.begin(), ::towlower);
        return text;
    }

    // One install's reply, sent once: completion, the timeout and the completion that follows a
    // cancel race each other.
    struct PendingInstall
    {
        std::atomic<bool> answered{ false };
        std::function<void(const std::string&)> reply;
    };

    void Answer(const std::shared_ptr<PendingInstall>& pending, const wchar_t* status, int error, int extended, String^ text)
    {
        auto out = ref new JsonObject();
        out->SetNamedValue(L"status", Text(status));
        out->SetNamedValue(L"errorCode", HexOrNull(error));
        out->SetNamedValue(L"extendedErrorCode", HexOrNull(extended));
        out->SetNamedValue(L"errorText", text == nullptr || text->IsEmpty() ? JsonValue::CreateNullValue() : JsonValue::CreateStringValue(text));
        pending->reply(Success(out));
    }

    // AddPackageAsync with a timeout, since a downgrade on 10586 neither fails nor finishes.
    void Install(JsonObject^ args, DeploymentOptions options, std::function<void(const std::string&)> reply)
    {
        if (!HasPackageManagement()) { reply(NoCapability()); return; }
        std::wstring path = AppFilePath(args);
        if (path.empty() || !(EndsWith(path, L".appx") || EndsWith(path, L".appxbundle")))
        {
            reply(BadPath(L"an .appx or .appxbundle file"));
            return;
        }
        double seconds = 300;
        if (args->HasKey(L"timeoutSeconds") && args->GetNamedValue(L"timeoutSeconds")->ValueType == JsonValueType::Number)
            seconds = args->GetNamedNumber(L"timeoutSeconds");
        seconds = (std::min)((std::max)(seconds, 1.0), 3600.0);
        auto pending = std::make_shared<PendingInstall>();
        pending->reply = reply;
        DeployOperation^ op;
        try
        {
            op = (ref new PackageManager())->AddPackageAsync(FileUri(path), nullptr, options);
        }
        catch (Exception^ e)
        {
            pending->answered = true;
            Answer(pending, L"failed", e->HResult, 0, e->Message);
            return;
        }
        String^ pathText = ref new String(path.c_str());
        auto lastStep = std::make_shared<std::atomic<int>>(-1);
        op->Progress = ref new AsyncOperationProgressHandler<DeploymentResult^, DeploymentProgress>(
            [pathText, lastStep](DeployOperation^, DeploymentProgress progress) {
                const int percent = static_cast<int>(progress.percentage);
                const bool queued = progress.state == DeploymentProgressState::Queued;
                if (lastStep->exchange(percent * 2 + (queued ? 0 : 1)) == percent * 2 + (queued ? 0 : 1) || !g_progressListening) return;
                auto event = ref new JsonObject();
                event->SetNamedValue(L"path", JsonValue::CreateStringValue(pathText));
                event->SetNamedValue(L"percent", JsonValue::CreateNumberValue(percent));
                event->SetNamedValue(L"state", Text(queued ? L"queued" : L"processing"));
                FlutterSendMessage(kProgressChannel, Success(event));
            });
        TimeSpan delay;
        delay.Duration = static_cast<long long>(seconds * 10000000);
        auto timer = Windows::System::Threading::ThreadPoolTimer::CreateTimer(
            ref new Windows::System::Threading::TimerElapsedHandler([pending, op](Windows::System::Threading::ThreadPoolTimer^) {
                if (pending->answered.exchange(true)) return;
                Answer(pending, L"timeout", 0, 0, L"The install did not finish in time and was asked to stop.");
                try { op->Cancel(); } catch (Exception^) {}
            }), delay);
        op->Completed = ref new AsyncOperationWithProgressCompletedHandler<DeploymentResult^, DeploymentProgress>(
            [pending, timer](DeployOperation^ info, AsyncStatus status) {
                timer->Cancel();
                if (pending->answered.exchange(true)) return;
                if (status == AsyncStatus::Completed) { Answer(pending, L"installed", 0, 0, nullptr); return; }
                int extended = 0;
                String^ text = nullptr;
                try
                {
                    DeploymentResult^ result = info->GetResults();
                    if (result) { extended = result->ExtendedErrorCode.Value; text = result->ErrorText; }
                }
                catch (Exception^) {}
                if (status == AsyncStatus::Canceled && (text == nullptr || text->IsEmpty())) text = L"The install was canceled.";
                Answer(pending, L"failed", info->ErrorCode.Value, extended, text);
            });
    }

    void Find(JsonObject^ args, std::function<void(const std::string&)> reply)
    {
        if (!HasPackageManagement()) { reply(NoCapability()); return; }
        if (!args || !args->HasKey(L"names") || args->GetNamedValue(L"names")->ValueType != JsonValueType::Array)
        {
            reply(Error("BAD_ARGS", L"find takes {\"names\": [identity names]}."));
            return;
        }
        auto names = std::make_shared<std::set<std::wstring>>();
        JsonArray^ list = args->GetNamedArray(L"names");
        for (unsigned int i = 0; i < list->Size; i++)
            if (list->GetAt(i)->ValueType == JsonValueType::String) names->insert(Lower(list->GetStringAt(i)->Data()));
        // FindPackagesForUser walks every package on the phone, so it runs off the UI thread.
        concurrency::create_task([names, reply] {
            try
            {
                auto found = ref new JsonArray();
                for (auto package : (ref new PackageManager())->FindPackagesForUser(L""))
                    if (names->count(Lower(package->Id->Name->Data()))) found->Append(PackageJson(package));
                reply(Success(found));
            }
            catch (Exception^ e)
            {
                reply(Error("FAILED", L"FindPackagesForUser failed with " + Hex(e->HResult) + L"."));
            }
        });
    }

    // GetStagedPackageOrigin gives the origin Device Portal shows: 4 and 5 are sideloaded
    // (developer unsigned and signed). The 10586 SDK does not declare it for store apps.
    typedef LONG(WINAPI* PackageOriginFunction)(PCWSTR, int*);

    PackageOriginFunction PackageOrigin()
    {
        for (const wchar_t* module : { L"kernelbase.dll", L"kernel32.dll" })
        {
            HMODULE handle = static_cast<HMODULE>(A32FindModule(module));
            auto function = handle ? reinterpret_cast<PackageOriginFunction>(GetProcAddress(handle, "GetStagedPackageOrigin")) : nullptr;
            if (function) return function;
        }
        return nullptr;
    }

    void ListSideloaded(std::function<void(const std::string&)> reply)
    {
        if (!HasPackageManagement()) { reply(NoCapability()); return; }
        concurrency::create_task([reply] {
            try
            {
                auto out = ref new JsonObject();
                auto packages = ref new JsonArray();
                PackageOriginFunction origin = PackageOrigin();
                std::wstring reason = origin ? L"" : L"GetStagedPackageOrigin is missing.";
                int count = 0;
                for (auto package : (ref new PackageManager())->FindPackagesForUser(L""))
                {
                    if (!reason.empty()) break;
                    // Device Portal's app list, which the sideload limit is counted from, leaves these out.
                    if (package->IsFramework || package->IsResourcePackage) continue;
                    int kind = 0;
                    LONG error = origin(package->Id->FullName->Data(), &kind);
                    if (error != ERROR_SUCCESS)
                    {
                        reason = L"GetStagedPackageOrigin failed with " + std::to_wstring(error) + L".";
                        break;
                    }
                    if (kind != 4 && kind != 5) continue;
                    JsonObject^ item = PackageJson(package);
                    item->SetNamedValue(L"origin", JsonValue::CreateNumberValue(kind));
                    packages->Append(item);
                    count++;
                }
                out->SetNamedValue(L"count", reason.empty() ? JsonValue::CreateNumberValue(count) : JsonValue::CreateNullValue());
                out->SetNamedValue(L"packages", reason.empty() ? packages : ref new JsonArray());
                if (!reason.empty()) out->SetNamedValue(L"reason", Text(reason));
                reply(Success(out));
            }
            catch (Exception^ e)
            {
                reply(Error("FAILED", L"FindPackagesForUser failed with " + Hex(e->HResult) + L"."));
            }
        });
    }

    void LaunchFile(JsonObject^ args, std::function<void(const std::string&)> reply)
    {
        std::wstring path = AppFilePath(args);
        if (path.empty()) { reply(BadPath(L"a file")); return; }
        concurrency::create_task(StorageFile::GetFileFromPathAsync(ref new String(path.c_str())))
            .then([](StorageFile^ file) { return concurrency::create_task(Windows::System::Launcher::LaunchFileAsync(file)); })
            .then([reply](concurrency::task<bool> done) {
                bool launched = false;
                try { launched = done.get(); } catch (Exception^) {}
                reply(launched ? "[true]" : "[false]");
            });
    }

    // toDownloads saves into one folder of the app's own under Downloads, named after the app and
    // kept in the future access list so later runs find it again. The app cannot reach
    // Downloads\<app> itself (its parent comes back null and opening it by path is denied), but File
    // Explorer opens a folder the app made there.
    const wchar_t kDownloadsToken[] = L"winphone.downloads";

    concurrency::task<StorageFolder^> NewDownloadsFolder()
    {
        return concurrency::create_task(DownloadsFolder::CreateFolderAsync(Windows::ApplicationModel::Package::Current->DisplayName,
            CreationCollisionOption::GenerateUniqueName)).then([](StorageFolder^ folder) {
                Windows::Storage::AccessCache::StorageApplicationPermissions::FutureAccessList->AddOrReplace(ref new String(kDownloadsToken), folder);
                return folder;
            });
    }

    // The app's Downloads folder, made when `create` is set and it is missing or was deleted; null otherwise.
    concurrency::task<StorageFolder^> AppDownloadsFolder(bool create)
    {
        auto list = Windows::Storage::AccessCache::StorageApplicationPermissions::FutureAccessList;
        String^ token = ref new String(kDownloadsToken);
        if (!list->ContainsItem(token)) return create ? NewDownloadsFolder() : concurrency::task_from_result<StorageFolder^>(nullptr);
        return concurrency::create_task(list->GetFolderAsync(token)).then([create](concurrency::task<StorageFolder^> found) {
            try { return concurrency::task_from_result(found.get()); }
            catch (Exception^) {}
            return create ? NewDownloadsFolder() : concurrency::task_from_result<StorageFolder^>(nullptr);
        });
    }

    void ToDownloads(JsonObject^ args, std::function<void(const std::string&)> reply)
    {
        std::wstring path = AppFilePath(args);
        if (path.empty()) { reply(BadPath(L"a file")); return; }
        std::wstring name = StringArg(args, L"fileName");
        if (name.empty() || name.find_first_of(L"\\/:*?\"<>|") != std::wstring::npos)
        {
            reply(Error("BAD_ARGS", L"fileName must be a plain file name."));
            return;
        }
        String^ fileName = ref new String(name.c_str());
        concurrency::create_task(StorageFile::GetFileFromPathAsync(ref new String(path.c_str())))
            .then([fileName](StorageFile^ source) {
                return AppDownloadsFolder(true).then([source, fileName](StorageFolder^ folder) {
                    return concurrency::create_task(folder->CreateFileAsync(fileName, CreationCollisionOption::GenerateUniqueName));
                }).then([source](StorageFile^ target) {
                    return concurrency::create_task(source->CopyAndReplaceAsync(target)).then([target] { return target; });
                });
            })
            .then([reply](concurrency::task<StorageFile^> saved) {
                try
                {
                    auto out = ref new JsonObject();
                    out->SetNamedValue(L"savedPath", JsonValue::CreateStringValue(saved.get()->Path));
                    reply(Success(out));
                }
                catch (Exception^ e)
                {
                    reply(Error("FAILED", L"Saving to Downloads failed with " + Hex(e->HResult) + L"."));
                }
            });
    }

    concurrency::task<bool> Settled(concurrency::task<bool> launch)
    {
        return launch.then([](concurrency::task<bool> done) {
            try { return done.get(); } catch (Exception^) { return false; }
        });
    }

    // Windows 10 Mobile's inbox File Explorer, started through its app list entry. Finding it needs
    // the capability, and LaunchAsync answers false off the UI thread.
    concurrency::task<bool> LaunchFileExplorer()
    {
        if (!HasPackageManagement()) return concurrency::task_from_result(false);
        Windows::ApplicationModel::Package^ explorer = nullptr;
        try
        {
            for (auto package : (ref new PackageManager())->FindPackagesForUser(L"", L"c5e2524a-ea46-4f67-841f-6a9465d9d515_cw5n1h2txyewy"))
            {
                explorer = package;
                break;
            }
        }
        catch (Exception^) {}
        if (!explorer) return concurrency::task_from_result(false);
        return Settled(concurrency::create_task(explorer->GetAppListEntriesAsync())
            .then([](Windows::Foundation::Collections::IVectorView<Windows::ApplicationModel::Core::AppListEntry^>^ entries) {
                if (!entries || entries->Size == 0) return concurrency::task_from_result(false);
                return concurrency::create_task(entries->GetAt(0)->LaunchAsync());
            }, concurrency::task_continuation_context::use_current()));
    }

    // File Explorer at the app's Downloads folder, or at its start when there is none yet.
    void OpenFiles(std::function<void(const std::string&)> reply)
    {
        auto ui = concurrency::task_continuation_context::use_current();
        const bool canLaunchFolder =
            Windows::Foundation::Metadata::ApiInformation::IsMethodPresent(L"Windows.System.Launcher", L"LaunchFolderAsync");
        Settled(AppDownloadsFolder(false).then([canLaunchFolder](StorageFolder^ folder) {
            if (!folder || !canLaunchFolder) return concurrency::task_from_result(false);
            return concurrency::create_task(Windows::System::Launcher::LaunchFolderAsync(folder));
        }, ui))
            .then([](bool opened) { return opened ? concurrency::task_from_result(true) : LaunchFileExplorer(); }, ui)
            .then([reply](concurrency::task<bool> done) {
                bool opened = false;
                try { opened = done.get(); } catch (Exception^) {}
                reply(opened ? "[true]" : "[false]");
            });
    }
}

void OnInstallCall(const std::string& method, String^ json, std::function<void(const std::string&)> reply)
{
    try
    {
        JsonObject^ args = Args(json);
        if (method == "install" || method == "selfUpdate")
        {
            if (!args) { reply(Error("BAD_ARGS", L"install takes {\"path\": ..., \"timeoutSeconds\": ...}.")); return; }
            Install(args, method == "selfUpdate" ? DeploymentOptions::ForceApplicationShutdown : DeploymentOptions::None, reply);
        }
        else if (method == "find") Find(args, reply);
        else if (method == "listSideloaded") ListSideloaded(reply);
        else if (method == "launchFile") LaunchFile(args, reply);
        else if (method == "toDownloads") ToDownloads(args, reply);
        else if (method == "openFiles") OpenFiles(reply);
        else reply("");
    }
    catch (Exception^ e)
    {
        reply(Error("FAILED", std::wstring(L"lumia/install failed with ") + Hex(e->HResult) + L"."));
    }
}

void OnInstallProgressCall(const std::string& method, std::function<void(const std::string&)> reply)
{
    if (method == "listen") g_progressListening = true;
    else if (method == "cancel") g_progressListening = false;
    else { reply(""); return; }
    reply("[null]");
}
