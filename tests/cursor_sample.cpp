// Exercise the plugin with deterministic Win32 input and no real mouse activity.
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <vise.hpp>
#include <cassert>
#include <string>
#include <cstdio>
namespace test {
HWND window=reinterpret_cast<HWND>(static_cast<uintptr_t>(1));
POINT cursor{1300,750};
bool down=false,owned=true;
HWND foreground(){return window;}
DWORD process(HWND,DWORD* pid){*pid=owned ? GetCurrentProcessId() : 0;return 1;}
BOOL icon(HWND){return FALSE;}
BOOL client(HWND,RECT* r){*r=RECT{0,0,1920,1080};return TRUE;}
BOOL pos(POINT* p){*p=cursor;return TRUE;}
BOOL convert(HWND,POINT* p){p->x-=100;p->y-=50;return TRUE;}
SHORT key(int vk){assert(vk==VK_LBUTTON);return down ? static_cast<SHORT>(-32768) : 0;}
std::string message;
vise_status_t VISE_CALL emit(void*,vise_str_view_t name,vise_str_view_t json,uint32_t flags) {
    assert(vise::view(name)=="rtz.pz.pointer" && flags==0);
    message=vise::view(json);return VISE_OK;
}
}
#define GetForegroundWindow test::foreground
#define GetWindowThreadProcessId test::process
#define IsIconic test::icon
#define GetClientRect test::client
#define GetCursorPos test::pos
#define ScreenToClient test::convert
#define GetAsyncKeyState test::key
#include "../source/rtz-pz-cursor.cpp"
int main() {
    vise_host_api_v1 host{};
    host.size=sizeof(host);host.abi_major=VISE_ABI_MAJOR;host.abi_minor=VISE_ABI_MINOR;
    host.emit_event=test::emit;
    capture(nullptr,{},vise::view("true"));
    tick(&host,.016);
    assert(test::message==R"({"x":1200,"y":700,"w":1920,"h":1080,"down":false})");
    test::down=true;test::cursor={150,500};tick(&host,.016);
    assert(test::message==R"({"x":50,"y":450,"w":1920,"h":1080,"down":true})");
    test::cursor={50,500};tick(&host,.016);
    assert(test::message=="false");
    test::cursor={160,500};test::owned=false;tick(&host,.016);
    assert(test::message=="false");
    puts("PASS: client coordinates, matching LMB snapshot, off-window and foreign process");
}
