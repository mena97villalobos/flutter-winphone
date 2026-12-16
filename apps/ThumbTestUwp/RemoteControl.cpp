#include "pch.h"
#include "RemoteControl.h"
#include <vector>

using namespace concurrency;
using namespace Platform;
using namespace Windows::Foundation;
using namespace Windows::Networking::Sockets;
using namespace Windows::Storage::Streams;

static StreamSocketListener^ listener;
static std::function<std::string(const std::string&)> handle;
static std::string prefix;

std::string Utf8(const std::wstring& text)
{
    int size = WideCharToMultiByte(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), nullptr, 0, nullptr, nullptr);
    std::string result(size, '\0');
    if (size > 0)
        WideCharToMultiByte(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), &result[0], size, nullptr, nullptr);
    return result;
}

static std::string PathOf(const std::string& request)
{
    size_t start = request.find(' ');
    if (start == std::string::npos) return "/";
    size_t end = request.find(' ', start + 1);
    return request.substr(start + 1, end == std::string::npos ? std::string::npos : end - start - 1);
}

static void Serve(StreamSocket^ socket)
{
    auto reader = ref new DataReader(socket->InputStream);
    reader->InputStreamOptions = InputStreamOptions::Partial;
    create_task(reader->LoadAsync(4096)).then([socket, reader](unsigned int count) {
        std::vector<unsigned char> bytes(count);
        if (count > 0) reader->ReadBytes(ArrayReference<unsigned char>(bytes.data(), count));
        const std::string path = PathOf(std::string(bytes.begin(), bytes.end()));
        const bool allowed = path.size() > prefix.size() && path.compare(0, prefix.size(), prefix) == 0 &&
            path[prefix.size()] == '/';
        std::string body;
        if (allowed)
        {
            try
            {
                body = handle(path.substr(prefix.size()));
            }
            catch (...)
            {
                body = "handler threw";
            }
        }
        std::string reply = std::string(allowed ? "HTTP/1.1 200 OK" : "HTTP/1.1 403 Forbidden") +
            "\r\nContent-Type: text/plain; charset=utf-8\r\nContent-Length: " +
            std::to_string(body.size()) + "\r\nConnection: close\r\n\r\n" + body;
        auto writer = ref new DataWriter(socket->OutputStream);
        std::vector<unsigned char> out(reply.begin(), reply.end());
        writer->WriteBytes(ArrayReference<unsigned char>(out.data(), static_cast<unsigned int>(out.size())));
        return create_task(writer->StoreAsync()).then([writer](unsigned int) { return writer->FlushAsync(); });
    }).then([socket](task<bool> done) {
        try { done.get(); } catch (Platform::Exception^) {}
        delete socket;
    });
}

static std::string ReadToken()
{
    const std::wstring file = std::wstring(Windows::ApplicationModel::Package::Current->InstalledLocation->Path->Data()) +
        L"\\flutter_assets\\winphone-remote.txt";
    FILE* f = nullptr;
    if (_wfopen_s(&f, file.c_str(), L"r") != 0 || f == nullptr) return "";
    char line[128] = {};
    std::string token = fgets(line, sizeof(line), f) ? line : "";
    fclose(f);
    token.erase(token.find_last_not_of("\r\n ") + 1);
    for (char c : token)
        if (!isalnum(static_cast<unsigned char>(c)) && c != '-' && c != '_') return "";
    return token.size() >= 16 ? token : "";
}

void StartRemoteControl(std::function<std::string(const std::string&)> handler)
{
    const std::string token = ReadToken();
    if (token.empty()) return;
    prefix = "/" + token;
    handle = handler;
    listener = ref new StreamSocketListener();
    listener->ConnectionReceived += ref new TypedEventHandler<StreamSocketListener^, StreamSocketListenerConnectionReceivedEventArgs^>(
        [](StreamSocketListener^, StreamSocketListenerConnectionReceivedEventArgs^ args) { Serve(args->Socket); });
    create_task(listener->BindServiceNameAsync(L"8820")).then([](task<void> bound) {
        try { bound.get(); } catch (Platform::Exception^) {}
    });
}
