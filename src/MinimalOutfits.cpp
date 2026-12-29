// Native Tequila mod loader for Minimal Outfits.
// The mod logic lives in scripts\minimal_outfits.luau; this DLL hosts the
// bundled VISE Luau runtime (vise_core.dll) inside the Tequila process.
// Tequila loads this DLL from mods\MinimalOutfits.dll and the runtime files
// live next to it in mods\MinimalOutfits\.

#include <windows.h>
#include <stdio.h>

namespace {

using BootstrapFn = int(__cdecl*)(const wchar_t*);

void LogLine(const wchar_t* root, const wchar_t* text) {
    if (!root || !text) return;
    wchar_t path[MAX_PATH * 2];
    if (swprintf_s(path, L"%s\\loader.log", root) < 0) return;
    HANDLE h = CreateFileW(path, FILE_APPEND_DATA, FILE_SHARE_READ | FILE_SHARE_WRITE,
                           nullptr, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
    if (h == INVALID_HANDLE_VALUE) return;
    DWORD written = 0;
    int bytes = WideCharToMultiByte(CP_UTF8, 0, text, -1, nullptr, 0, nullptr, nullptr);
    if (bytes > 1) {
        char* buf = static_cast<char*>(HeapAlloc(GetProcessHeap(), 0, static_cast<SIZE_T>(bytes)));
        if (buf) {
            WideCharToMultiByte(CP_UTF8, 0, text, -1, buf, bytes, nullptr, nullptr);
            WriteFile(h, buf, static_cast<DWORD>(bytes - 1), &written, nullptr);
            WriteFile(h, "\r\n", 2, &written, nullptr);
            HeapFree(GetProcessHeap(), 0, buf);
        }
    }
    CloseHandle(h);
}

DWORD WINAPI BootstrapThread(LPVOID param) {
    wchar_t root[MAX_PATH * 2];
    if (!GetModuleFileNameW(static_cast<HMODULE>(param), root, MAX_PATH * 2)) {
        return 0;
    }
    wchar_t* slash = wcsrchr(root, L'\\');
    if (!slash) return 0;
    *slash = L'\0';
    wchar_t mod_root[MAX_PATH * 2];
    if (swprintf_s(mod_root, L"%s\\MinimalOutfits", root) < 0) return 0;

    LogLine(mod_root, L"loader: bootstrap thread started");

    // Tequila maps the game image before mods load. VISE core scans for the
    // matching 1.0.2.1 image itself, so no explicit image hint is required.
    Sleep(250);

    wchar_t core_path[MAX_PATH * 2];
    if (swprintf_s(core_path, L"%s\\vise_core.dll", mod_root) < 0) return 0;
    HMODULE core = LoadLibraryExW(core_path, nullptr, LOAD_WITH_ALTERED_SEARCH_PATH);
    if (!core) {
        wchar_t msg[256];
        swprintf_s(msg, L"loader: LoadLibraryExW(vise_core.dll) failed, GetLastError=%lu", GetLastError());
        LogLine(mod_root, msg);
        return 0;
    }
    LogLine(mod_root, L"loader: vise_core.dll loaded");

    auto bootstrap = reinterpret_cast<BootstrapFn>(GetProcAddress(core, "vise_core_bootstrap"));
    if (!bootstrap) {
        LogLine(mod_root, L"loader: vise_core_bootstrap export not found");
        return 0;
    }
    int rc = bootstrap(mod_root);
    wchar_t msg[128];
    swprintf_s(msg, L"loader: vise_core_bootstrap returned %d", rc);
    LogLine(mod_root, msg);
    return rc;
}

} // namespace

BOOL WINAPI DllMain(HINSTANCE instance, DWORD reason, LPVOID) {
    if (reason == DLL_PROCESS_ATTACH) {
        DisableThreadLibraryCalls(instance);
        HANDLE thread = CreateThread(nullptr, 0, BootstrapThread, instance, 0, nullptr);
        if (thread) CloseHandle(thread);
    }
    return TRUE;
}
