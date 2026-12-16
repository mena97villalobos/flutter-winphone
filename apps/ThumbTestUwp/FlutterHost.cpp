#include <windows.h>
#include <share.h>
#include <stdio.h>
#include <algorithm>
#include <atomic>
#include <cmath>
#include <functional>
#include <mutex>
#include <set>
#include <string>
#include <thread>
#include <vector>

// winbase.h maps GetCurrentTime() to GetTickCount(), which would rename the proc table call.
#undef GetCurrentTime

#define FLUTTER_ENGINE_NO_PROTOTYPES
// collect.ps1 copies embedder.h from the Flutter checkout (docs/engine.md).
#include "../DartEngineUwp/out/embedder.h"
#include "../a32-shared/A32Jit.h"
#include "FlutterHost.h"
#include "FramePresenter.h"

namespace {

// The view in physical pixels and its pixel ratio. The square inside the test page is
// 720x720 at ratio 2; full screen takes the panel's size (FlutterSetView).
struct ViewMetrics
{
    int width, height;
    double ratio;
    int keyboard;
};
std::mutex g_view_mutex;
ViewMetrics g_view = { 720, 720, 2.0, 0 };
std::function<void(const std::string&)> g_text_input;
PlatformCallHandler g_platform_calls;
std::atomic<bool> g_metrics_dirty(false);
bool g_full = false;

// Messages for the app that the UI thread queues (back button, lifecycle), sent on the platform thread.
std::mutex g_outgoing_mutex;
std::vector<std::pair<std::string, std::string>> g_outgoing;
std::function<void()> g_exit_request;
bool g_dark = false, g_use_24h = false;
std::string g_language = "en", g_country = "US";
std::atomic<ULONGLONG> g_memory_peak(0);

std::wstring g_folder;
FlutterEngineProcTable g_engine_api;
FlutterEngine g_engine = nullptr;
DWORD g_platform_thread = 0;
uintptr_t g_engine_base = 0;

struct Pending
{
    FlutterTask task;
    uint64_t target;
};
std::mutex g_task_mutex;
std::vector<Pending> g_tasks;

std::mutex g_frame_mutex;
std::vector<uint32_t> g_frame;
// How Present uploads frames (FlutterRun's `upload`), and a request to keep the next frame.
// Heap (5), since Skia reads the frame back to blend and reads from a mapped texture are slow.
std::atomic<int> g_upload_method(5);
std::atomic<bool> g_capture(true);
std::vector<uint8_t> g_heap_frame;
std::atomic<int> g_surface_presents(0), g_layer_presents(0), g_backing_stores(0);
size_t g_frame_width = 0, g_frame_height = 0;
// Present times and the time spent uploading and flipping, guarded by g_frame_mutex.
std::vector<uint64_t> g_present_ns;
uint64_t g_upload_ns = 0, g_flip_ns = 0;
std::atomic<int> g_frames(0);
std::atomic<uint64_t> g_first_frame_ns(0);
std::atomic<uint64_t> g_last_frame_ns(0);
std::atomic<int> g_present_errors(0);

std::string Narrow(const std::wstring& text)
{
    std::string out;
    for (wchar_t c : text) out += c < 128 ? static_cast<char>(c) : '?';
    return out;
}

void WriteText(const wchar_t* name, const std::string& text, const wchar_t* mode = L"wb")
{
    FILE* f = _wfsopen((g_folder + L"\\" + name).c_str(), mode, _SH_DENYNO);
    if (f == nullptr) return;
    fwrite(text.data(), 1, text.size(), f);
    fclose(f);
}

std::wstring ReadText(const std::wstring& path, size_t limit = 20000)
{
    std::string bytes;
    FILE* f = _wfsopen(path.c_str(), L"rb", _SH_DENYNO);
    if (f == nullptr) return L"";
    char buf[1024];
    size_t n;
    while ((n = fread(buf, 1, sizeof(buf), f)) > 0 && bytes.size() < limit) bytes.append(buf, n);
    fclose(f);
    if (bytes.size() > limit) bytes = bytes.substr(0, limit) + "\n(cut)";
    return std::wstring(bytes.begin(), bytes.end());
}

// The report is rewritten after every line, so a crash leaves what came before it.
std::string g_report;
void Report(const std::string& line)
{
    g_report += line + "\n";
    WriteText(L"flutter-report.txt", g_report);
}

void Stage(const char* stage) { WriteText(L"flutter-stage.txt", stage); }

std::string Ms(uint64_t ns) { return std::to_string(ns / 1000000) + " ms"; }

// The app partition of the 10586 headers leaves out GetModuleHandleExW and its flags.
const DWORD kFromAddress = 0x4, kUnchangedRefcount = 0x2;
typedef BOOL(WINAPI * ModuleFromAddressFn)(DWORD, LPCWSTR, HMODULE*);
ModuleFromAddressFn g_module_from_address = nullptr;

// "module+offset" for an address, or the bare address outside every module.
std::string Where(uintptr_t address)
{
    char text[160];
    HMODULE module = nullptr;
    wchar_t path[MAX_PATH] = {};
    if (g_module_from_address != nullptr &&
        g_module_from_address(kFromAddress | kUnchangedRefcount,
            reinterpret_cast<LPCWSTR>(address), &module) &&
        GetModuleFileNameW(module, path, MAX_PATH) > 0)
    {
        const wchar_t* name = wcsrchr(path, L'\\');
        sprintf_s(text, "0x%08IX (%ls+0x%IX)", address, name ? name + 1 : path, address - reinterpret_cast<uintptr_t>(module));
    }
    else
    {
        sprintf_s(text, "0x%08IX (no module)", address);
    }
    return text;
}

// Copies stack words from sp up to the end of the stack's committed region.
int ReadStack(uintptr_t sp, uintptr_t* words, int count)
{
    MEMORY_BASIC_INFORMATION region = {};
    if (VirtualQuery(reinterpret_cast<void*>(sp), &region, sizeof(region)) != sizeof(region)) return 0;
    const uintptr_t end = reinterpret_cast<uintptr_t>(region.BaseAddress) + region.RegionSize;
    if (static_cast<int>((end - sp) / sizeof(uintptr_t)) < count) count = static_cast<int>((end - sp) / sizeof(uintptr_t));
    int read = 0;
    __try
    {
        for (; read < count; read++) words[read] = reinterpret_cast<const uintptr_t*>(sp)[read];
    }
    __except (EXCEPTION_EXECUTE_HANDLER)
    {
    }
    return read;
}

std::atomic<int> g_exceptions(0);
std::atomic<int> g_logged(0);
LONG CALLBACK OnException(EXCEPTION_POINTERS* info)
{
    // Thread names are raised on purpose and handled, so they are logged but not counted.
    if (info->ExceptionRecord->ExceptionCode != 0x406D1388) g_exceptions++;
    if (g_logged++ >= 40) return EXCEPTION_CONTINUE_SEARCH;
    std::string text;
    int depth = 0;
    for (EXCEPTION_RECORD* record = info->ExceptionRecord; record != nullptr && depth < 4; record = record->ExceptionRecord, depth++)
    {
        char line[200];
        sprintf_s(line, "%scode 0x%08lX at %s, thread %lu, info %IX %IX\n", depth ? "  nested: " : "",
            record->ExceptionCode, Where(reinterpret_cast<uintptr_t>(record->ExceptionAddress)).c_str(),
            GetCurrentThreadId(),
            record->NumberParameters > 0 ? record->ExceptionInformation[0] : 0,
            record->NumberParameters > 1 ? record->ExceptionInformation[1] : 0);
        text += line;
    }
    char regs[120];
    sprintf_s(regs, "  pc %s, lr %s, sp 0x%08lX\n", Where(info->ContextRecord->Pc).c_str(),
        Where(info->ContextRecord->Lr).c_str(), info->ContextRecord->Sp);
    text += regs;
    if (info->ExceptionRecord->ExceptionCode != 0x406D1388)
    {
        // A crash has no unwinder here, so the stack words that point into a module stand in for the callers.
        char line[200];
        sprintf_s(line, "  r0 0x%08lX r1 0x%08lX r2 0x%08lX r3 0x%08lX r4 0x%08lX r11 0x%08lX\n",
            info->ContextRecord->R0, info->ContextRecord->R1, info->ContextRecord->R2,
            info->ContextRecord->R3, info->ContextRecord->R4, info->ContextRecord->R11);
        text += line;
        MEMORY_BASIC_INFORMATION region = {};
        const uintptr_t target = info->ExceptionRecord->NumberParameters > 1 ? info->ExceptionRecord->ExceptionInformation[1] : 0;
        if (VirtualQuery(reinterpret_cast<void*>(target), &region, sizeof(region)) == sizeof(region))
        {
            sprintf_s(line, "  target 0x%08IX: region 0x%08IX+0x%IX, allocation 0x%08IX, state 0x%lX, protect 0x%lX\n",
                target, reinterpret_cast<uintptr_t>(region.BaseAddress), region.RegionSize,
                reinterpret_cast<uintptr_t>(region.AllocationBase), region.State, region.Protect);
            text += line;
        }
        static uintptr_t words[1024];
        const int count = ReadStack(info->ContextRecord->Sp, words, 1024);
        int shown = 0;
        for (int i = 0; i < count && shown < 80; i++)
        {
            const std::string where = Where(words[i]);
            if (where.find("no module") != std::string::npos) continue;
            sprintf_s(line, "  stack +0x%03X: %s\n", i * 4, where.c_str());
            text += line;
            shown++;
        }
    }
    WriteText(L"flutter-exceptions.txt", text, L"ab");
    return EXCEPTION_CONTINUE_SEARCH;
}

bool PresentPixels(const void* allocation, size_t width, size_t row_bytes, size_t height)
{
    const uint8_t* bytes = static_cast<const uint8_t*>(allocation);
    uint64_t now;
    {
        std::lock_guard<std::mutex> lock(g_frame_mutex);
        uint64_t begin = g_engine_api.GetCurrentTime();
        // Method 0 keeps every frame in g_frame; the others copy one only when the report asks.
        const int method = g_upload_method;
        if (method == 0 || g_capture)
        {
            g_frame.resize(width * height);
            g_frame_width = width;
            g_frame_height = height;
            for (size_t y = 0; y < height; y++)
                memcpy(&g_frame[y * width], bytes + y * row_bytes, width * 4);
            g_capture = false;
        }
        // The engine's software frames are BGRA in memory, which is what the swap chain takes.
        int uploaded_hr = method == 0
            ? FrameUpload(g_frame.data(), static_cast<int>(width), static_cast<int>(height))
            : method == 3 || method == 4
            ? FrameEndDraw()
            : FrameUploadRows(allocation, static_cast<int>(width), static_cast<int>(height),
                  static_cast<int>(row_bytes), method == 5 ? 2 : method);
        if (uploaded_hr != 0) g_present_errors++;
        uint64_t uploaded = g_engine_api.GetCurrentTime();
        if (FrameFlip() != 0) g_present_errors++;
        now = g_engine_api.GetCurrentTime();
        g_upload_ns += uploaded - begin;
        g_flip_ns += now - uploaded;
        if (g_present_ns.size() < 100000) g_present_ns.push_back(now);
    }
    if (g_frames++ == 0) g_first_frame_ns = now;
    g_last_frame_ns = now;
    return true;
}

bool Present(void*, const void* allocation, size_t row_bytes, size_t height)
{
    g_surface_presents++;
    size_t view_width;
    {
        std::lock_guard<std::mutex> lock(g_view_mutex);
        view_width = static_cast<size_t>(g_view.width);
    }
    size_t width = row_bytes / 4 < view_width ? row_bytes / 4 : view_width;
    return PresentPixels(allocation, width, row_bytes, height);
}

// Methods 3 to 5 give the engine a compositor, so Skia draws each frame into memory this
// app hands it: a mapped texture (3, 4) or the heap (5, which then copies like method 2).
bool CreateBackingStore(const FlutterBackingStoreConfig* config, FlutterBackingStore* out, void*)
{
    const int width = static_cast<int>(config->size.width);
    const int height = static_cast<int>(config->size.height);
    std::lock_guard<std::mutex> lock(g_frame_mutex);
    uint64_t begin = g_engine_api.GetCurrentTime();
    void* pixels;
    int row_bytes = width * 4;
    if (g_upload_method == 5)
    {
        g_heap_frame.resize(static_cast<size_t>(row_bytes) * height);
        pixels = g_heap_frame.data();
    }
    else
    {
        pixels = FrameBeginDraw(width, height, g_upload_method, &row_bytes);
    }
    g_upload_ns += g_engine_api.GetCurrentTime() - begin;
    g_backing_stores++;
    if (pixels == nullptr)
    {
        g_present_errors++;
        return false;
    }
    out->struct_size = sizeof(FlutterBackingStore);
    out->type = kFlutterBackingStoreTypeSoftware2;
    out->user_data = nullptr;
    out->software2.struct_size = sizeof(FlutterSoftwareBackingStore2);
    out->software2.allocation = pixels;
    out->software2.row_bytes = static_cast<size_t>(row_bytes);
    out->software2.height = static_cast<size_t>(height);
    out->software2.user_data = nullptr;
    out->software2.destruction_callback = [](void*) {};
    out->software2.pixel_format = kFlutterSoftwarePixelFormatBGRA8888;
    return true;
}

bool CollectBackingStore(const FlutterBackingStore*, void*) { return true; }

bool PresentLayers(const FlutterLayer** layers, size_t count, void*)
{
    g_layer_presents++;
    for (size_t i = 0; i < count; i++)
    {
        if (layers[i]->type != kFlutterLayerContentTypeBackingStore) continue;
        const FlutterSoftwareBackingStore2& store = layers[i]->backing_store->software2;
        return PresentPixels(store.allocation, static_cast<size_t>(layers[i]->size.width),
            store.row_bytes, store.height);
    }
    return true;
}

void Log(const char* tag, const char* message, void*)
{
    WriteText(L"flutter-log.txt", std::string(tag) + ": " + message + "\n", L"ab");
}

// The framework's messages to the host. Every message gets a reply, or its Dart future waits
// forever; an empty reply means the host does not handle it (MissingPluginException).
std::set<std::string> g_seen_messages;
void OnPlatformMessage(const FlutterPlatformMessage* message, void*)
{
    std::string channel = message->channel;
    std::string body(reinterpret_cast<const char*>(message->message), message->message_size);
    std::string method;
    size_t at = body.find("\"method\":\"");
    if (at != std::string::npos)
    {
        at += 10;
        method = body.substr(at, body.find('"', at) - at);
    }
    std::string key = channel + (method.empty() ? "" : " " + method);
    if (g_seen_messages.insert(key).second && g_seen_messages.size() <= 40) Report("platform message: " + key);
    static const char kNull[] = "[null]";
    if (g_platform_calls)
    {
        const FlutterPlatformMessageResponseHandle* handle = message->response_handle;
        auto reply = [handle](const std::string& json) {
            g_engine_api.SendPlatformMessageResponse(g_engine, handle,
                json.empty() ? nullptr : reinterpret_cast<const uint8_t*>(json.data()), json.size());
        };
        if (g_platform_calls(channel, method, body, reply)) return;
    }
    if (channel == "flutter/platform")
    {
        // SystemNavigator.pop is the app asking to close, for example back on its first route.
        if (method == "SystemNavigator.pop" && g_exit_request) g_exit_request();
        g_engine_api.SendPlatformMessageResponse(g_engine, message->response_handle,
            reinterpret_cast<const uint8_t*>(kNull), sizeof(kNull) - 1);
        return;
    }
    if (channel == "flutter/textinput" && g_text_input)
    {
        g_text_input(body);
        g_engine_api.SendPlatformMessageResponse(g_engine, message->response_handle,
            reinterpret_cast<const uint8_t*>(kNull), sizeof(kNull) - 1);
        return;
    }
    g_engine_api.SendPlatformMessageResponse(g_engine, message->response_handle, nullptr, 0);
}

void PostToDart(const std::string& channel, const std::string& data)
{
    FlutterPlatformMessage message = {};
    message.struct_size = sizeof(FlutterPlatformMessage);
    message.channel = channel.c_str();
    message.message = reinterpret_cast<const uint8_t*>(data.data());
    message.message_size = data.size();
    g_engine_api.SendPlatformMessage(g_engine, &message);
}

int g_metrics_sent = 0;
void SendMetrics()
{
    ViewMetrics view;
    {
        std::lock_guard<std::mutex> lock(g_view_mutex);
        view = g_view;
    }
    FlutterWindowMetricsEvent metrics = {};
    metrics.struct_size = sizeof(FlutterWindowMetricsEvent);
    metrics.width = view.width;
    metrics.height = view.height;
    metrics.pixel_ratio = view.ratio;
    metrics.physical_view_inset_bottom = view.keyboard;
    FlutterEngineResult result = g_engine_api.SendWindowMetricsEvent(g_engine, &metrics);
    if (g_metrics_sent++ < 10)
    {
        char line[120];
        sprintf_s(line, "window metrics: %dx%d, pixel ratio %.2f, keyboard %d: %d", view.width, view.height, view.ratio, view.keyboard, result);
        Report(line);
    }
}

// Sends what the UI thread queued: a new view size and messages.
void SendHostEvents()
{
    if (g_metrics_dirty.exchange(false)) SendMetrics();
    std::vector<std::pair<std::string, std::string>> outgoing;
    {
        std::lock_guard<std::mutex> lock(g_outgoing_mutex);
        outgoing.swap(g_outgoing);
    }
    for (const auto& message : outgoing)
    {
        if (g_seen_messages.insert("sent " + message.first + " " + message.second).second && g_seen_messages.size() <= 40)
            Report("sent " + message.first + ": " + message.second);
        PostToDart(message.first, message.second);
    }
}

void QueueForDart(const std::string& channel, const std::string& data)
{
    std::lock_guard<std::mutex> lock(g_outgoing_mutex);
    g_outgoing.push_back({ channel, data });
}

bool RunsOnCurrentThread(void*) { return GetCurrentThreadId() == g_platform_thread; }

void PostTask(FlutterTask task, uint64_t target, void*)
{
    std::lock_guard<std::mutex> lock(g_task_mutex);
    g_tasks.push_back({task, target});
}

// Runs the platform tasks that are due; returns how many ran.
size_t RunDueTasks()
{
    std::vector<FlutterTask> due;
    uint64_t now = g_engine_api.GetCurrentTime();
    {
        std::lock_guard<std::mutex> lock(g_task_mutex);
        for (auto it = g_tasks.begin(); it != g_tasks.end();)
        {
            if (it->target <= now)
            {
                due.push_back(it->task);
                it = g_tasks.erase(it);
            }
            else
            {
                ++it;
            }
        }
    }
    for (const FlutterTask& task : due) g_engine_api.RunTask(g_engine, &task);
    return due.size();
}

// Touches arrive on the UI thread in swap chain pixels, which are the engine's physical
// pixels; the platform thread sends them on.
struct Touch
{
    int x, y, kind;
};
std::mutex g_touch_mutex;
std::vector<Touch> g_touches;

void OnTouch(int x, int y, int kind)
{
    std::lock_guard<std::mutex> lock(g_touch_mutex);
    g_touches.push_back({ x, y, kind });
}

bool g_touch_down = false;
int g_touch_x = -1, g_touch_y = -1;
int g_touches_sent = 0, g_touch_errors = 0;

// kind 0 down, 1 move, 2 up. A move or up without a down is dropped.
void SendTouch(int x, int y, int kind)
{
    if (kind != 0 && !g_touch_down) return;
    // The sink has no finger ids, so a second finger's down is dropped.
    if (kind == 0 && g_touch_down) return;
    FlutterPointerEvent event = {};
    event.struct_size = sizeof(FlutterPointerEvent);
    event.phase = kind == 0 ? kDown : kind == 1 ? kMove : kUp;
    event.timestamp = static_cast<size_t>(g_engine_api.GetCurrentTime() / 1000);
    event.x = x;
    event.y = y;
    event.signal_kind = kFlutterPointerSignalKindNone;
    event.device_kind = kFlutterPointerDeviceKindTouch;
    if (g_engine_api.SendPointerEvent(g_engine, &event, 1) != kSuccess) g_touch_errors++;
    g_touches_sent++;
    g_touch_down = kind != 2;
    g_touch_x = x;
    g_touch_y = y;
}

// A scripted touch in physical pixels. Full screen sends it through the presenter's
// view-to-physical mapping, the path a finger takes.
void ScriptTouch(int x, int y, int kind)
{
    if (!g_full) { SendTouch(x, y, kind); return; }
    float scale = FramePresenterScale();
    FramePresenterPointer(x / scale, y / scale, kind);
}

void SendQueuedTouches()
{
    std::vector<Touch> touches;
    {
        std::lock_guard<std::mutex> lock(g_touch_mutex);
        touches.swap(g_touches);
    }
    for (const Touch& t : touches) SendTouch(t.x, t.y, t.kind);
}

// Frame intervals of the frames presented between from and to (ns), against a 60 Hz vsync.
std::string Intervals(const char* label, uint64_t from, uint64_t to)
{
    char line[460];
    std::vector<uint64_t> times;
    uint64_t upload, flip;
    {
        std::lock_guard<std::mutex> lock(g_frame_mutex);
        for (uint64_t t : g_present_ns)
            if (t >= from && t <= to) times.push_back(t);
        upload = g_upload_ns;
        flip = g_flip_ns;
    }
    if (times.size() < 2) return std::string(label) + ": " + std::to_string(times.size()) + " frames";
    std::vector<double> ms;
    int buckets[4] = {};
    double longest = 0;
    uint64_t longest_end = 0;
    for (size_t i = 1; i < times.size(); i++)
    {
        double interval = (times[i] - times[i - 1]) / 1e6;
        ms.push_back(interval);
        if (interval > longest)
        {
            longest = interval;
            longest_end = times[i];
        }
        int vsyncs = static_cast<int>(interval / 16.667 + 0.5);
        buckets[vsyncs <= 1 ? 0 : vsyncs >= 4 ? 3 : vsyncs - 1]++;
    }
    std::vector<double> sorted = ms;
    std::sort(sorted.begin(), sorted.end());
    double span = (times.back() - times.front()) / 1e9;
    sprintf_s(line, "%s: %Iu frames in %.1f s, %.1f fps; median interval %.1f ms, longest %.0f ms (ending %.2f s into this span); "
        "%d at 1 vsync, %d at 2, %d at 3, %d longer; per frame over the whole run: copy and upload %.1f ms, present %.1f ms",
        label, times.size(), span, (times.size() - 1) / span, sorted[sorted.size() / 2], sorted.back(),
        (longest_end - from) / 1e9,
        buckets[0], buckets[1], buckets[2], buckets[3],
        upload / 1e6 / g_frames.load(), flip / 1e6 / g_frames.load());
    return line;
}

// The colour under the last touch, where the app draws its orange square (0xFFF0A020).
std::string PixelUnderTouch()
{
    if (g_touch_x < 0) return "no touch was sent";
    std::lock_guard<std::mutex> lock(g_frame_mutex);
    if (g_frame.empty() || static_cast<size_t>(g_touch_x) >= g_frame_width ||
        static_cast<size_t>(g_touch_y) >= g_frame_height)
        return "last touch is outside the frame";
    char line[120];
    sprintf_s(line, "pixel under the last touch (%d, %d): 0x%08X", g_touch_x, g_touch_y,
        g_frame[g_touch_y * g_frame_width + g_touch_x]);
    return line;
}

// Colours, corner and centre of the last frame, and the frame itself as flutter-frame.ppm.
std::string DescribeFrame()
{
    std::lock_guard<std::mutex> lock(g_frame_mutex);
    if (g_frame.empty()) return "no frame";
    size_t width = g_frame_width;
    size_t height = g_frame_height;
    std::set<uint32_t> colours;
    size_t clear = 0, opaque = 0;
    std::string ppm = "P6\n" + std::to_string(width) + " " + std::to_string(height) + "\n255\n";
    ppm.reserve(ppm.size() + g_frame.size() * 3);
    for (uint32_t pixel : g_frame)
    {
        colours.insert(pixel & 0xFFFFFF);
        const uint32_t alpha = pixel >> 24;
        if (alpha == 0) ++clear; else if (alpha == 255) ++opaque;
        // BGRA in memory: blue is the low byte.
        ppm += static_cast<char>((pixel >> 16) & 0xFF);
        ppm += static_cast<char>((pixel >> 8) & 0xFF);
        ppm += static_cast<char>(pixel & 0xFF);
    }
    WriteText(L"flutter-frame.ppm", ppm);
    char line[260];
    sprintf_s(line, "last frame %Iux%Iu, %Iu colours, corner 0x%08X, centre 0x%08X (BGRA as a little-endian word); alpha 0 in %Iu pixels, 255 in %Iu, between in %Iu",
        width, height, colours.size(), g_frame[0], g_frame[(height / 2) * width + width / 2], clear, opaque,
        g_frame.size() - clear - opaque);
    return line;
}

}  // namespace

std::wstring FlutterOnLaunch(const std::wstring& folder)
{
    std::wstring stage = ReadText(folder + L"\\flutter-stage.txt");
    if (stage.empty() || stage == L"done") return L"";
    WriteText(L"flutter-stage.txt", "done");
    return L"The previous Flutter run closed the app during: " + stage + L"\n";
}

// The report's last line and the logs, as FlutterRun returns them.
std::wstring FinishReport(const std::wstring& folder, ULONGLONG start)
{
    Report("app memory peak " + std::to_string(g_memory_peak >> 20) + " MB, limit " +
        std::to_string(Windows::System::MemoryManager::AppMemoryUsageLimit >> 20) + " MB; " +
        std::to_string(g_exceptions.load()) + " exceptions other than thread names; " +
        std::to_string((GetTickCount64() - start) / 1000) + " s in all");
    Stage("done");
    fflush(stderr);
    std::wstring text(g_report.begin(), g_report.end());
    std::wstring engineLog = ReadText(folder + L"\\flutter-stderr.txt", 6000);
    if (!engineLog.empty()) text += L"\nEngine log:\n" + engineLog;
    std::wstring log = ReadText(folder + L"\\flutter-log.txt", 4000);
    if (!log.empty()) text += L"\nDart log:\n" + log;
    std::wstring exceptions = ReadText(folder + L"\\flutter-exceptions.txt", 4000);
    if (!exceptions.empty()) text += L"\nExceptions:\n" + exceptions;
    return text;
}

std::wstring FlutterRun(const std::wstring& folder, const std::wstring& installFolder, int seconds, int script, int upload, int spin,
    const std::wstring& serviceAddress, std::function<void(const std::wstring&)> reported)
{
    g_folder = folder;
    g_full = reported != nullptr;
    static std::atomic<bool> started(false);
    if (started.exchange(true)) return L"Flutter already ran in this launch. Close the app and open it again.";
    for (const wchar_t* name : { L"flutter-log.txt", L"flutter-exceptions.txt", L"flutter-frame.ppm" })
        DeleteFileW((folder + L"\\" + name).c_str());
    g_report.clear();
    g_capture = true;

    // The engine logs with fprintf(stderr); the app and the engine share the UCRT's stderr.
    // _wfreopen_s would open the file unshared, so the remote could not read the engine log.
#pragma warning(suppress : 4996)
    FILE* reopened = _wfreopen((folder + L"\\flutter-stderr.txt").c_str(), L"w", stderr);
    Report(std::string("stderr to file: ") + (reopened != nullptr ? "yes" : "no"));

    typedef PVOID(WINAPI * AddHandlerFn)(ULONG, PVECTORED_EXCEPTION_HANDLER);
    HMODULE kernelbase = static_cast<HMODULE>(A32FindModule(L"kernelbase.dll"));
    auto addHandler = kernelbase ? reinterpret_cast<AddHandlerFn>(GetProcAddress(kernelbase, "AddVectoredExceptionHandler")) : nullptr;
    if (kernelbase != nullptr)
        g_module_from_address = reinterpret_cast<ModuleFromAddressFn>(GetProcAddress(kernelbase, "GetModuleHandleExW"));
    if (addHandler != nullptr) addHandler(1, OnException);
    Report(std::string("exception log: ") + (addHandler ? "on" : "unavailable"));

    if (upload >= 0 && upload <= 5) g_upload_method = upload;
    static const char* kUploadNames[] = { "copy, then UpdateSubresource", "UpdateSubresource from the engine's buffer",
        "dynamic texture, then CopyResource", "compositor draws into a mapped dynamic texture",
        "compositor draws into a mapped staging texture", "compositor draws into the heap, then method 2" };
    Report(std::string("frame upload: method ") + std::to_string(g_upload_method.load()) + ", " + kUploadNames[g_upload_method]);
    Report("assets path: " + Narrow(installFolder) + "\\flutter_assets");
    Report("app memory before the engine: " +
        std::to_string(Windows::System::MemoryManager::AppMemoryUsage >> 20) + " MB");

    Stage("LoadPackagedLibrary(flutter_engine.dll)");
    ULONGLONG start = GetTickCount64();
    HMODULE dll = LoadPackagedLibrary(L"flutter_engine.dll", 0);
    if (dll == nullptr)
    {
        Report("LoadPackagedLibrary(flutter_engine.dll): FAIL, error " + std::to_string(GetLastError()));
        Stage("done");
        return std::wstring(g_report.begin(), g_report.end());
    }
    g_engine_base = reinterpret_cast<uintptr_t>(dll);
    char base[64];
    sprintf_s(base, " at 0x%08IX", g_engine_base);
    Report("LoadPackagedLibrary(flutter_engine.dll): ok in " + std::to_string(GetTickCount64() - start) + " ms" + base);

    typedef FlutterEngineResult (*GetProcAddressesFn)(FlutterEngineProcTable*);
    auto getProcs = reinterpret_cast<GetProcAddressesFn>(GetProcAddress(dll, "FlutterEngineGetProcAddresses"));
    g_engine_api.struct_size = sizeof(FlutterEngineProcTable);
    if (getProcs == nullptr || getProcs(&g_engine_api) != kSuccess)
    {
        Report("FlutterEngineGetProcAddresses: FAIL");
        Stage("done");
        return std::wstring(g_report.begin(), g_report.end());
    }
    Report("FlutterEngineGetProcAddresses: ok");

    std::string assets = Narrow(installFolder) + "\\flutter_assets";
    std::string icu = Narrow(installFolder) + "\\icudtl.dat";

    std::thread platform([&] {
        g_platform_thread = GetCurrentThreadId();

        FlutterRendererConfig renderer = {};
        renderer.type = kSoftware;
        renderer.software.struct_size = sizeof(FlutterSoftwareRendererConfig);
        renderer.software.surface_present_callback = Present;

        FlutterTaskRunnerDescription runner = {};
        runner.struct_size = sizeof(FlutterTaskRunnerDescription);
        runner.runs_task_on_current_thread_callback = RunsOnCurrentThread;
        runner.post_task_callback = PostTask;
        runner.identifier = 1;
        FlutterCustomTaskRunners runners = {};
        runners.struct_size = sizeof(FlutterCustomTaskRunners);
        runners.platform_task_runner = &runner;

        // A debug engine serves its VM service on the phone's Wi-Fi address, so the Flutter tool
        // on the PC can attach. The service answers only requests that name the address it is
        // bound to, so 0.0.0.0 would refuse the PC; it keeps its auth code.
        std::string service_host = "--vm-service-host=" + (serviceAddress.empty() ? "127.0.0.1" : Narrow(serviceAddress));
        const char* argv[] = { "flutter_host", "--verbose-logging", service_host.c_str(), "--vm-service-port=8181" };
        FlutterProjectArgs args = {};
        args.struct_size = sizeof(FlutterProjectArgs);
        args.assets_path = assets.c_str();
        args.icu_data_path = icu.c_str();
        args.command_line_argc = g_engine_api.RunsAOTCompiledDartCode() ? 2 : 4;
        // Shutting the VM down closes its service and makes collecting the AOT data below safe.
        args.shutdown_dart_vm_when_done = true;
        args.command_line_argv = argv;
        args.log_message_callback = Log;
        args.custom_task_runners = &runners;
        args.platform_message_callback = OnPlatformMessage;

        // A cached backing store would keep one mapping across frames, so every frame gets a new one.
        FlutterCompositor compositor = {};
        compositor.struct_size = sizeof(FlutterCompositor);
        compositor.create_backing_store_callback = CreateBackingStore;
        compositor.collect_backing_store_callback = CollectBackingStore;
        compositor.present_layers_callback = PresentLayers;
        compositor.avoid_backing_store_cache = true;
        if (g_upload_method >= 3) args.compositor = &compositor;

        // A release engine runs only AOT code, which it loads from the app's ELF snapshot.
        FlutterEngineAOTData aot = nullptr;
        const bool aot_mode = g_engine_api.RunsAOTCompiledDartCode();
        Report(std::string("engine runs AOT code: ") + (aot_mode ? "yes" : "no"));
        if (aot_mode)
        {
            Stage("FlutterEngineCreateAOTData");
            std::string elf = assets + "\\app.so";
            FlutterEngineAOTDataSource source = {};
            source.type = kFlutterEngineAOTDataSourceTypeElfPath;
            source.elf_path = elf.c_str();
            uint64_t aot_start = g_engine_api.GetCurrentTime();
            FlutterEngineResult loaded = g_engine_api.CreateAOTData(&source, &aot);
            Report("FlutterEngineCreateAOTData(app.so): " + std::to_string(loaded) + " in " +
                Ms(g_engine_api.GetCurrentTime() - aot_start));
            if (loaded != kSuccess) return;
            args.aot_data = aot;
        }

        Stage("FlutterEngineRun");
        uint64_t run_start = g_engine_api.GetCurrentTime();
        FlutterEngineResult result =
            g_engine_api.Run(FLUTTER_ENGINE_VERSION, &renderer, &args, nullptr, &g_engine);
        Report("FlutterEngineRun: " + std::to_string(result) + " in " + Ms(g_engine_api.GetCurrentTime() - run_start));
        if (result != kSuccess) return;

        Stage("FlutterEngineSendWindowMetricsEvent");
        g_metrics_dirty = false;
        SendMetrics();
        FlutterLocale locale = {};
        locale.struct_size = sizeof(FlutterLocale);
        locale.language_code = g_language.c_str();
        locale.country_code = g_country.empty() ? nullptr : g_country.c_str();
        const FlutterLocale* locales[] = { &locale };
        result = g_engine_api.UpdateLocales(g_engine, locales, 1);
        Report("locale " + g_language + (g_country.empty() ? "" : "-" + g_country) + ": " + std::to_string(result));
        std::string settings = std::string("{\"textScaleFactor\":1.0,\"alwaysUse24HourFormat\":") +
            (g_use_24h ? "true" : "false") + ",\"platformBrightness\":\"" + (g_dark ? "dark" : "light") + "\"}";
        PostToDart("flutter/settings", settings);
        PostToDart("flutter/lifecycle", "AppLifecycleState.resumed");
        Report("sent flutter/settings " + settings + " and AppLifecycleState.resumed");

        FramePresenterSetPointerSink(OnTouch);
        Stage("running");
        // The scripted drag circles the centre once every 4 s for 10 s, starting 2 s after the
        // first frame, with a move every 16 ms; it stands in for a finger on remote runs.
        // The scripted taps press the counter app's + button (56 logical pixels square, 16 from the
        // bottom right corner) for 80 ms, five times 600 ms apart, also starting 2 s after the first frame.
        const uint64_t kDragNs = 10000000000ULL;
        const bool drag = script == 1;
        uint64_t drag_start = 0, drag_end = 0, next_move = 0;
        int taps = 0;
        bool tap_queued = false;
        ULONGLONG deadline = GetTickCount64() + seconds * 1000ULL;
        size_t tasks_run = 0;
        ULONGLONG next_progress = 0;
        while (GetTickCount64() < deadline)
        {
            size_t n = RunDueTasks();
            tasks_run += n;
            SendQueuedTouches();
            SendHostEvents();
            uint64_t now = g_engine_api.GetCurrentTime();
            ViewMetrics view;
            {
                std::lock_guard<std::mutex> lock(g_view_mutex);
                view = g_view;
            }
            if (GetTickCount64() >= next_progress)
            {
                next_progress = GetTickCount64() + 1000;
                char progress[160];
                sprintf_s(progress, "running: %llu ms after FlutterEngineRun, %d frames, %d touches sent",
                    (now - run_start) / 1000000, g_frames.load(), g_touches_sent);
                Stage(progress);
            }
            if (drag && g_frames > 0 && drag_end == 0)
            {
                if (drag_start == 0) drag_start = now + 2000000000ULL;
                if (now >= drag_start && now >= next_move)
                {
                    double t = (now - drag_start) / 1e9;
                    double angle = t * 2 * 3.14159265358979 / 4;
                    int x = view.width / 2 + static_cast<int>(250 * cos(angle));
                    int y = view.height / 2 + static_cast<int>(250 * sin(angle));
                    if (now - drag_start >= kDragNs)
                    {
                        ScriptTouch(g_touch_x, g_touch_y, 2);
                        drag_end = now;
                    }
                    else
                    {
                        ScriptTouch(x, y, g_touch_down ? 1 : 0);
                    }
                    next_move = now + 16000000ULL;
                }
            }
            if (script == 2 && g_frames > 0 && taps < 5)
            {
                if (drag_start == 0) drag_start = now + 2000000000ULL;
                uint64_t tap_at = drag_start + taps * 600000000ULL;
                int x = view.width - static_cast<int>(44 * view.ratio);
                int y = view.height - static_cast<int>(44 * view.ratio);
                if (!g_touch_down && !tap_queued && now >= tap_at)
                {
                    ScriptTouch(x, y, 0);
                    tap_queued = true;
                }
                else if (g_touch_down && now >= tap_at + 80000000ULL)
                {
                    ScriptTouch(x, y, 2);
                    tap_queued = false;
                    taps++;
                }
            }
            if (n == 0) Sleep(1);
        }
        // An app with nothing moving draws no more frames, so ask for one to capture the screen as it is.
        // A slow frame (a blur on the CPU) can take a second or more.
        g_capture = true;
        int frames_before_capture = g_frames;
        const uint64_t last_frame_ns = g_last_frame_ns;
        g_engine_api.ScheduleFrame(g_engine);
        for (ULONGLONG wait = GetTickCount64() + 5000; g_capture && GetTickCount64() < wait;)
            if (RunDueTasks() == 0) Sleep(1);
        if (g_capture) Report("the last frame below is an earlier one: no frame came in the 5 s after the run");
        FramePresenterSetPointerSink(nullptr);
        int frames = frames_before_capture;
        std::string line = "frames presented: " + std::to_string(frames);
        if (frames > 0)
        {
            uint64_t span = last_frame_ns - g_first_frame_ns;
            line += ", first " + Ms(g_first_frame_ns - run_start) + " after FlutterEngineRun, last " +
                Ms(last_frame_ns - run_start);
            if (frames > 1 && span > 0)
            {
                char fps[32];
                sprintf_s(fps, ", %.1f fps between them", (frames - 1) * 1e9 / span);
                line += fps;
            }
        }
        Report(line + "; " + std::to_string(tasks_run) + " platform tasks; " +
            std::to_string(g_present_errors.load()) + " present errors; " +
            std::to_string(g_surface_presents.load()) + " surface presents, " + std::to_string(g_layer_presents.load()) +
            " layer presents, " + std::to_string(g_backing_stores.load()) + " backing stores");
        if (frames > 1)
        {
            Report(Intervals("whole run", g_first_frame_ns, last_frame_ns));
            if (drag_end > 0) Report(Intervals("during the drag", drag_start, drag_end));
        }
        Report("touch events sent: " + std::to_string(g_touches_sent) + ", " +
            std::to_string(g_touch_errors) + " refused" + (drag ? " (scripted drag)" : script == 2 ? " (5 scripted taps)" : ""));
        Stage("frame check");
        Report(DescribeFrame());
        Report(PixelUnderTouch());
        std::wstring check = FramePresenterCheck();
        Report(Narrow(check.substr(0, check.find_last_not_of(L"\n") + 1)));

        if (g_full)
        {
            // A phone app runs until it is closed, so full screen keeps the engine and touch input
            // after the report.
            FramePresenterSetPointerSink(OnTouch);
            Report("the app keeps running; close it to stop Flutter");
            if (reported) reported(FinishReport(folder, start));
            for (;;)
            {
                size_t n = RunDueTasks();
                SendQueuedTouches();
                SendHostEvents();
                if (n == 0) Sleep(1);
            }
        }

        Stage("FlutterEngineShutdown");
        result = g_engine_api.Shutdown(g_engine);
        Report("FlutterEngineShutdown: " + std::to_string(result));
        if (aot != nullptr) g_engine_api.CollectAOTData(aot);
    });

    // Busy threads at idle priority keep the cores from idling, which shows whether the CPU
    // clocking down slows the engine when the host does less work.
    std::atomic<bool> spinning(true);
    std::atomic<uint64_t> spins(0);
    std::vector<std::thread> spinners;
    for (int i = 0; i < spin && i < 4; i++)
        spinners.emplace_back([&] {
            SetThreadPriority(GetCurrentThread(), THREAD_PRIORITY_IDLE);
            volatile uint64_t local = 0;
            while (spinning)
                for (int j = 0; j < 100000; j++) local++;
            spins += local;
        });
    std::atomic<bool> polling(true);
    std::thread poller([&] {
        while (polling)
        {
            ULONGLONG used = Windows::System::MemoryManager::AppMemoryUsage;
            if (used > g_memory_peak) g_memory_peak = used;
            Sleep(100);
        }
    });
    platform.join();
    spinning = false;
    for (std::thread& spinner : spinners) spinner.join();
    if (spin > 0)
        Report(std::to_string(spin) + " idle-priority spinners: " + std::to_string(spins.load() / 1000000) + " million loops");
    polling = false;
    poller.join();
    return FinishReport(folder, start);
}

void FlutterSetView(int width, int height, double ratio)
{
    {
        std::lock_guard<std::mutex> lock(g_view_mutex);
        if (g_view.width == width && g_view.height == height && g_view.ratio == ratio) return;
        g_view = { width, height, ratio, g_view.keyboard };
    }
    g_metrics_dirty = true;
}

void FlutterSetPhone(bool dark, bool use24h, const std::wstring& language, std::function<void()> exitRequest)
{
    g_dark = dark;
    g_use_24h = use24h;
    std::string tag = Narrow(language);
    size_t dash = tag.find('-');
    g_language = tag.substr(0, dash);
    g_country = dash == std::string::npos ? "" : tag.substr(dash + 1);
    g_exit_request = exitRequest;
}

bool FlutterSetEnvironment(const wchar_t* name, const wchar_t* value)
{
    // The SDK hides SetEnvironmentVariableW from apps, but the phone has it.
    typedef BOOL(WINAPI* SetFn)(LPCWSTR, LPCWSTR);
    HMODULE kernelbase = static_cast<HMODULE>(A32FindModule(L"kernelbase.dll"));
    auto set = kernelbase ? reinterpret_cast<SetFn>(GetProcAddress(kernelbase, "SetEnvironmentVariableW")) : nullptr;
    return set != nullptr && set(name, value) != FALSE;
}

void FlutterSetPlatformCalls(PlatformCallHandler handler)
{
    g_platform_calls = handler;
}

void FlutterSetTextInput(std::function<void(const std::string&)> handler)
{
    g_text_input = handler;
}

void FlutterSendTextInput(const std::string& message)
{
    QueueForDart("flutter/textinput", message);
}

void FlutterSendMessage(const std::string& channel, const std::string& message)
{
    QueueForDart(channel, message);
}

void FlutterSetKeyboard(int height)
{
    {
        std::lock_guard<std::mutex> lock(g_view_mutex);
        g_view.keyboard = height;
    }
    g_metrics_dirty = true;
}

void FlutterBack()
{
    QueueForDart("flutter/navigation", "{\"method\":\"popRoute\",\"args\":null}");
}

void FlutterLifecycle(const char* state)
{
    QueueForDart("flutter/lifecycle", state);
}
