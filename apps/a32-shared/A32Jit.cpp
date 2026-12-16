#include <windows.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <string>
#include <vector>
#include "A32Jit.h"

// The SDK declares these for desktop apps only. Importing them statically stopped the app from
// launching on W10M, so they are looked up at run time and a missing one becomes a message.
typedef BOOLEAN (NTAPI *AddTableFn)(PRUNTIME_FUNCTION, DWORD, DWORD);
typedef BOOLEAN (NTAPI *DeleteTableFn)(PRUNTIME_FUNCTION);
typedef BOOL (WINAPI *FlushFn)(HANDLE, LPCVOID, SIZE_T);
static AddTableFn g_addTable = nullptr;
static DeleteTableFn g_deleteTable = nullptr;

struct UStr { USHORT Length; USHORT MaximumLength; PWSTR Buffer; };

HMODULE FindModule(const wchar_t* name);

// Walks the 32-bit PEB loader list: TEB+0x30 PEB, PEB+0x0C Ldr, Ldr+0x0C InLoadOrderModuleList;
// each entry has DllBase at +0x18 and BaseDllName at +0x2C.
void* A32FindModule(const wchar_t* name)
{
    return FindModule(name);
}

HMODULE FindModule(const wchar_t* name)
{
    unsigned char* teb = reinterpret_cast<unsigned char*>(NtCurrentTeb());
    unsigned char* peb = *reinterpret_cast<unsigned char**>(teb + 0x30);
    unsigned char* ldr = *reinterpret_cast<unsigned char**>(peb + 0x0C);
    LIST_ENTRY* head = reinterpret_cast<LIST_ENTRY*>(ldr + 0x0C);
    size_t len = wcslen(name);
    for (LIST_ENTRY* e = head->Flink; e != head; e = e->Flink)
    {
        unsigned char* entry = reinterpret_cast<unsigned char*>(e);
        const UStr* base = reinterpret_cast<const UStr*>(entry + 0x2C);
        if (base->Buffer != nullptr && base->Length / 2 == len && _wcsnicmp(base->Buffer, name, len) == 0)
            return *reinterpret_cast<HMODULE*>(entry + 0x18);
    }
    return nullptr;
}

static const unsigned int kSum[] = { 0xE3A01000, 0xE0811000, 0xE2500001, 0x1AFFFFFC, 0xE1A00001, 0xE12FFF1E };
// push {r4, lr}; mov r4, r1; blx r4; add r0, r0, #1; pop {r4, pc}
static const unsigned int kCall[] = { 0xE92D4010, 0xE1A04001, 0xE12FFF34, 0xE2800001, 0xE8BD8010 };
static const DWORD kCallOffset = 0x20;
// Packed unwind data: Flag 1, function length 20 bytes (10 halfwords), Ret 0 (pop {pc}), Reg 0 (r4), L 1 (lr saved).
static const DWORD kCallUnwind = 1u | (10u << 2) | (1u << 20);

typedef unsigned (*SumFn)(unsigned);
typedef unsigned (*Callback)(unsigned);
typedef unsigned (*CallFn)(unsigned, Callback);

static unsigned char* g_page = nullptr;
static std::wstring g_setup;
static RUNTIME_FUNCTION g_table[1];

__declspec(noinline) static unsigned Twice(unsigned x) { return x * 2; }

__declspec(noinline) static unsigned Fault(unsigned x)
{
    *reinterpret_cast<volatile unsigned*>(static_cast<uintptr_t>(0)) = x;
    return x;
}

static bool Setup()
{
    if (g_page != nullptr) return true;
    void* p = VirtualAllocFromApp(nullptr, 4096, MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE);
    if (p == nullptr)
    {
        g_setup = L"VirtualAllocFromApp failed, error " + std::to_wstring(GetLastError());
        return false;
    }
    memcpy(p, kSum, sizeof(kSum));
    memcpy(static_cast<unsigned char*>(p) + kCallOffset, kCall, sizeof(kCall));
    ULONG old = 0;
    if (!VirtualProtectFromApp(p, 4096, PAGE_EXECUTE_READ, &old))
    {
        g_setup = L"VirtualProtectFromApp(PAGE_EXECUTE_READ) failed, error " + std::to_wstring(GetLastError());
        return false;
    }
    HMODULE ntdll = FindModule(L"ntdll.dll");
    HMODULE kernelbase = FindModule(L"kernelbase.dll");
    FlushFn flush = kernelbase ? reinterpret_cast<FlushFn>(GetProcAddress(kernelbase, "FlushInstructionCache")) : nullptr;
    if (flush == nullptr && ntdll) flush = reinterpret_cast<FlushFn>(GetProcAddress(ntdll, "NtFlushInstructionCache"));
    if (flush) flush(GetCurrentProcess(), p, 4096);
    if (ntdll)
    {
        g_addTable = reinterpret_cast<AddTableFn>(GetProcAddress(ntdll, "RtlAddFunctionTable"));
        g_deleteTable = reinterpret_cast<DeleteTableFn>(GetProcAddress(ntdll, "RtlDeleteFunctionTable"));
    }
    g_page = static_cast<unsigned char*>(p);
    wchar_t text[256];
    swprintf_s(text, L"Executable page at 0x%08IX\nntdll %s, kernelbase %s, cache flush %s, RtlAddFunctionTable %s",
        reinterpret_cast<uintptr_t>(g_page), ntdll ? L"found" : L"MISSING", kernelbase ? L"found" : L"MISSING",
        flush ? L"done" : L"MISSING", g_addTable && g_deleteTable ? L"found" : L"MISSING");
    g_setup = text;
    return true;
}

static SumFn JitSum() { return reinterpret_cast<SumFn>(g_page); }
static CallFn JitCall() { return reinterpret_cast<CallFn>(g_page + kCallOffset); }

static int Record(unsigned long code, unsigned long* out)
{
    *out = code;
    return EXCEPTION_EXECUTE_HANDLER;
}

// Each returns 1 on the expected result, 0 on a wrong result, -1 on a caught exception.
static int SumOnce(unsigned long* code, unsigned* got)
{
    __try { *got = JitSum()(10); }
    __except (Record(GetExceptionCode(), code)) { return -1; }
    return *got == 55 ? 1 : 0;
}

static int SumMany(unsigned long* code, unsigned* got)
{
    unsigned wrong = 0;
    __try
    {
        for (unsigned i = 0; i < 100000; i++)
        {
            unsigned x = 3 + (i & 7);
            if (JitSum()(x) != x * (x + 1) / 2) wrong++;
        }
    }
    __except (Record(GetExceptionCode(), code)) { return -1; }
    *got = wrong;
    return wrong == 0 ? 1 : 0;
}

static int CallTwice(unsigned long* code, unsigned* got)
{
    __try { *got = JitCall()(20, Twice); }
    __except (Record(GetExceptionCode(), code)) { return -1; }
    return *got == 41 ? 1 : 0;
}

// Here a caught exception is the hoped-for result: the unwinder got past the A32 frame.
static int CallFault(unsigned long* code, unsigned* got)
{
    __try { *got = JitCall()(7, Fault); }
    __except (Record(GetExceptionCode(), code)) { return -1; }
    return 0;
}

static std::wstring Hex(unsigned long v)
{
    wchar_t b[16];
    swprintf_s(b, L"0x%08lX", v);
    return b;
}

static std::wstring Unwind(bool table, bool thumbBit)
{
    if (table && (g_addTable == nullptr || g_deleteTable == nullptr)) return L"SKIPPED: RtlAddFunctionTable not found";
    if (table)
    {
        g_table[0].BeginAddress = kCallOffset | (thumbBit ? 1u : 0u);
        g_table[0].UnwindData = kCallUnwind;
        if (!g_addTable(g_table, 1, static_cast<DWORD>(reinterpret_cast<uintptr_t>(g_page))))
            return L"RtlAddFunctionTable returned FALSE";
    }
    unsigned long code = 0;
    unsigned got = 0;
    int r = CallFault(&code, &got);
    if (table) g_deleteTable(g_table);
    if (r == -1) return L"CAUGHT " + Hex(code) + L" past the A32 frame (PASS)";
    return L"returned " + std::to_wstring(got) + L" without the fault (unexpected)";
}

static std::wstring Plain(int (*fn)(unsigned long*, unsigned*), const wchar_t* expect)
{
    unsigned long code = 0;
    unsigned got = 0;
    int r = fn(&code, &got);
    if (r == 1) return L"PASS";
    if (r == -1) return L"EXCEPTION " + Hex(code) + L" (caught)";
    return L"WRONG: got " + std::to_wstring(got) + L", expected " + expect;
}

struct Step
{
    const wchar_t* name;
    int kind;
};

static const Step kSteps[] =
{
    { L"JIT A32 sum(10)", 0 },
    { L"JIT A32 sum, 100,000 calls", 1 },
    { L"JIT A32 -> Thumb -> A32 call(20)", 2 },
    { L"Unwind, function table, start bit 0 clear", 3 },
    { L"Unwind, function table, start bit 0 set", 4 },
    { L"Unwind, no function table (control)", 5 },
};
static const int kCount = sizeof(kSteps) / sizeof(kSteps[0]);

static std::wstring RunStep(int kind)
{
    switch (kind)
    {
    case 0: return Plain(SumOnce, L"55");
    case 1: return Plain(SumMany, L"0 wrong");
    case 2: return Plain(CallTwice, L"41");
    case 3: return Unwind(true, false);
    case 4: return Unwind(true, true);
    default: return Unwind(false, false);
    }
}

static std::wstring PathOf(const std::wstring& folder, const wchar_t* file) { return folder + L"\\" + file; }

static std::vector<std::wstring> ReadLines(const std::wstring& path)
{
    std::vector<std::wstring> lines;
    FILE* f = nullptr;
    if (_wfopen_s(&f, path.c_str(), L"r") != 0 || f == nullptr) return lines;
    wchar_t buf[512];
    while (fgetws(buf, 511, f))
    {
        std::wstring s(buf);
        while (!s.empty() && (s.back() == L'\n' || s.back() == L'\r')) s.pop_back();
        if (!s.empty()) lines.push_back(s);
    }
    fclose(f);
    return lines;
}

static void WriteText(const std::wstring& path, const std::wstring& text, bool append)
{
    FILE* f = nullptr;
    if (_wfopen_s(&f, path.c_str(), append ? L"a" : L"w") == 0 && f != nullptr)
    {
        fputws(text.c_str(), f);
        fclose(f);
    }
}

static bool Listed(const std::vector<std::wstring>& lines, const std::wstring& id, std::wstring* rest)
{
    for (const auto& l : lines)
    {
        if (l == id) { if (rest) *rest = L""; return true; }
        if (l.compare(0, id.size() + 1, id + L" ") == 0) { if (rest) *rest = l.substr(id.size() + 1); return true; }
    }
    return false;
}

static std::wstring Summary(const std::wstring& folder)
{
    std::vector<std::wstring> results = ReadLines(PathOf(folder, L"jit-results.txt"));
    std::vector<std::wstring> crashed = ReadLines(PathOf(folder, L"jit-crashed.txt"));
    std::wstring out = (g_setup.empty() ? std::wstring(L"Executable page not set up yet") : g_setup) + L"\n\n";
    int pending = 0;
    for (int i = 0; i < kCount; i++)
    {
        std::wstring id = std::to_wstring(i), line;
        if (Listed(crashed, id, nullptr)) line = L"CLOSED THE APP";
        else if (!Listed(results, id, &line)) { line = L"not run yet"; pending++; }
        out += id + L". " + kSteps[i].name + L": " + line + L"\n";
    }
    out += pending > 0 ? L"\nSteps not run yet: " + std::to_wstring(pending) + L". Tap Run JIT steps."
                       : L"\nAll JIT steps done.";
    return out;
}

std::wstring JitOnLaunch(const std::wstring& folder)
{
    std::vector<std::wstring> current = ReadLines(PathOf(folder, L"jit-current.txt"));
    if (!current.empty() && current[0] != L"done")
    {
        WriteText(PathOf(folder, L"jit-crashed.txt"), current[0] + L"\n", true);
        WriteText(PathOf(folder, L"jit-current.txt"), L"done", false);
    }
    return Summary(folder);
}

std::wstring JitRunRemaining(const std::wstring& folder)
{
    if (!Setup()) return Summary(folder);
    std::vector<std::wstring> results = ReadLines(PathOf(folder, L"jit-results.txt"));
    std::vector<std::wstring> crashed = ReadLines(PathOf(folder, L"jit-crashed.txt"));
    for (int i = 0; i < kCount; i++)
    {
        std::wstring id = std::to_wstring(i);
        if (Listed(crashed, id, nullptr) || Listed(results, id, nullptr)) continue;
        WriteText(PathOf(folder, L"jit-current.txt"), id, false);
        std::wstring text = RunStep(kSteps[i].kind);
        WriteText(PathOf(folder, L"jit-results.txt"), id + L" " + text + L"\n", true);
    }
    WriteText(PathOf(folder, L"jit-current.txt"), L"done", false);
    return Summary(folder);
}

void JitReset(const std::wstring& folder)
{
    _wremove(PathOf(folder, L"jit-results.txt").c_str());
    _wremove(PathOf(folder, L"jit-crashed.txt").c_str());
    _wremove(PathOf(folder, L"jit-current.txt").c_str());
}
