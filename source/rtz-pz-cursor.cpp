// RTZ PolyZones 0.1.1 | VISE 1.0.1, Windows x64.
// Both callbacks run on VISE's script thread. No hooks or global input capture.
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <vise.hpp>
#include <cstdio>

namespace {
struct Sample {
    LONG x{}, y{}, w{}, h{};
    bool down{};
};

bool sample_window(HWND window, Sample& sample) noexcept
{
    DWORD pid{};
    if (!window || !GetWindowThreadProcessId(window, &pid) ||
        pid != GetCurrentProcessId() || IsIconic(window)) return false;
    RECT area{};
    POINT point{};
    if (!GetClientRect(window, &area) || !GetCursorPos(&point) ||
        !ScreenToClient(window, &point) || !PtInRect(&area, point) ||
        area.right < 400 || area.bottom < 300) return false;
    const bool down = (GetAsyncKeyState(VK_LBUTTON) & 0x8000) != 0;
    if (GetForegroundWindow() != window) return false;
    sample = {point.x, point.y, area.right, area.bottom, down};
    return true;
}

ULONGLONG expires{};
void VISE_CALL capture(void*, vise_str_view_t, vise_str_view_t json) noexcept
{
    expires = vise::view(json) == "true" ? GetTickCount64() + 450 : 0;
}

void VISE_CALL tick(void* user, double) noexcept
{
    if (!expires || GetTickCount64() >= expires) return;
    const vise::Host api(static_cast<const vise_host_api_v1*>(user));
    Sample s{};
    if (api.is_menu_open() || !sample_window(GetForegroundWindow(), s)) {
        api.emit_event("rtz.pz.pointer", "false");
        return;
    }
    // Send button state and location together, never mix frames or DPI spaces.
    char json[128]{};
    const int n = std::snprintf(json, sizeof(json),
        R"({"x":%ld,"y":%ld,"w":%ld,"h":%ld,"down":%s})",
        s.x, s.y, s.w, s.h, s.down ? "true" : "false");
    if (n > 0 && static_cast<size_t>(n) < sizeof(json))
        api.emit_event("rtz.pz.pointer", {json, static_cast<size_t>(n)});
}
} // namespace

VISE_PLUGIN_ENTRY(const vise_host_api_v1* host, vise_plugin_info_v1* info)
{
    const vise::Host api(host);
    if (auto status = api.check(); status != VISE_OK) return status;
    if (auto status = vise::fill_info(info, "rtz-pz-cursor", "0.1.1", "RTZ"); status != VISE_OK)
        return status;
    expires = 0;
    vise_handle_t sub{}, callback{};
    auto status = api.subscribe_event("rtz.pz.capture", capture, nullptr, &sub);
    if (status != VISE_OK) return status;
    status = api.register_tick(tick, const_cast<vise_host_api_v1*>(host), &callback);
    if (status != VISE_OK) api.unsubscribe_event(sub);
    else api.log(VISE_LOG_INFO, "RTZ PZ Cursor 0.1.1 loaded | waiting for editor");
    return status;
}
