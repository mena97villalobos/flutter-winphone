#define WIN32_LEAN_AND_MEAN
#include <winsock2.h>
#include <ws2tcpip.h>
#include <windows.h>
#include <share.h>
#include <stdio.h>
#include <chrono>
#include <string>
#include <thread>
#include "LogServer.h"
#pragma comment(lib, "ws2_32.lib")

namespace
{
    struct Tail
    {
        std::wstring path;
        char kind;
        long long offset;
        std::string partial;
    };

    // Adds the file's new complete lines to `out`. The host deletes the log files when Flutter
    // starts, so a file shorter than what was read is read again from the start.
    void ReadNew(Tail& tail, std::string& out)
    {
        FILE* f = _wfsopen(tail.path.c_str(), L"rb", _SH_DENYNO);
        if (f == nullptr) return;
        _fseeki64(f, 0, SEEK_END);
        const long long size = _ftelli64(f);
        if (size < tail.offset)
        {
            tail.offset = 0;
            tail.partial.clear();
        }
        if (size > tail.offset)
        {
            _fseeki64(f, tail.offset, SEEK_SET);
            std::string chunk(static_cast<size_t>(size - tail.offset), '\0');
            chunk.resize(fread(&chunk[0], 1, chunk.size(), f));
            tail.offset += static_cast<long long>(chunk.size());
            tail.partial += chunk;
            size_t start = 0;
            size_t end;
            while ((end = tail.partial.find('\n', start)) != std::string::npos)
            {
                size_t length = end - start;
                if (length > 0 && tail.partial[end - 1] == '\r') length--;
                out += tail.kind;
                out += ' ';
                out.append(tail.partial, start, length);
                out += '\n';
                start = end + 1;
            }
            tail.partial.erase(0, start);
        }
        fclose(f);
    }

    bool SendAll(SOCKET socket, const std::string& data)
    {
        size_t sent = 0;
        while (sent < data.size())
        {
            const int n = send(socket, data.data() + sent, static_cast<int>(data.size() - sent), 0);
            if (n <= 0) return false;
            sent += static_cast<size_t>(n);
        }
        return true;
    }

    void Serve(SOCKET client, std::wstring folder, std::string token)
    {
        DWORD timeout = 5000;
        setsockopt(client, SOL_SOCKET, SO_RCVTIMEO, reinterpret_cast<const char*>(&timeout), sizeof(timeout));
        std::string line;
        char c;
        while (line.size() < 128 && recv(client, &c, 1, 0) == 1 && c != '\n') line += c;
        if (!line.empty() && line.back() == '\r') line.pop_back();
        if (token.empty() || line != token)
        {
            closesocket(client);
            return;
        }
        Tail tails[] = { { folder + L"\\flutter-log.txt", 'L', 0, "" }, { folder + L"\\flutter-stderr.txt", 'E', 0, "" } };
        int quiet = 0;
        for (;;)
        {
            std::string out;
            for (Tail& tail : tails) ReadNew(tail, out);
            // A line now and then shows the PC the app is still there when it prints nothing.
            if (out.empty() && ++quiet >= 8)
            {
                out = "K\n";
                quiet = 0;
            }
            if (!out.empty() && !SendAll(client, out)) break;
            std::this_thread::sleep_for(std::chrono::milliseconds(250));
        }
        closesocket(client);
    }
}

void StartLogServer(const std::wstring& folder, const std::string& token, const std::string& address, unsigned short port)
{
    std::thread([folder, token, address, port] {
        WSADATA data;
        if (WSAStartup(MAKEWORD(2, 2), &data) != 0) return;
        SOCKET listener = socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
        if (listener == INVALID_SOCKET) return;
        sockaddr_in where = {};
        where.sin_family = AF_INET;
        where.sin_port = htons(port);
        if (inet_pton(AF_INET, address.c_str(), &where.sin_addr) != 1 ||
            bind(listener, reinterpret_cast<sockaddr*>(&where), sizeof(where)) != 0 || listen(listener, 4) != 0)
        {
            closesocket(listener);
            return;
        }
        for (;;)
        {
            SOCKET client = accept(listener, nullptr, nullptr);
            if (client == INVALID_SOCKET) break;
            std::thread(Serve, client, folder, token).detach();
        }
        closesocket(listener);
    }).detach();
}
