#pragma once

#include <string>

// A32 code copied into memory from VirtualAllocFromApp (needs the codeGeneration capability),
// then the unwind test again with and without a function table registered for that code.
// Same crash bookkeeping as A32Bisect, in separate files.

std::wstring JitOnLaunch(const std::wstring& folder);
std::wstring JitRunRemaining(const std::wstring& folder);
void JitReset(const std::wstring& folder);

// Base address of a loaded module found through the PEB loader list, or null.
void* A32FindModule(const wchar_t* name);
