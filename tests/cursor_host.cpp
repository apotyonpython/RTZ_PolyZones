// Run from the extracted package root. Compiles with the VISE 1.0.1 headers.
// Loads the actual plugin and provides a small in-process host, without the game.
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <vise.hpp>
#include <cassert>
#include <string>
#include <cstdio>
namespace {
vise_event_fn lease{};
vise_tick_fn tick{};
void* tick_user{};
std::string last;
bool menu{};
int sent{};
vise_status_t VISE_CALL subscribe(void*,vise_str_view_t name,vise_event_fn fn,void*,vise_handle_t* h) {
    assert(vise::view(name)=="rtz.pz.capture");
    lease=fn; *h={1,1};return VISE_OK;
}
vise_status_t VISE_CALL on_tick(void*,vise_tick_fn fn,void* user,vise_handle_t* h) {
    tick=fn;tick_user=user;*h={2,1};return VISE_OK;
}
vise_status_t VISE_CALL emit(void*,vise_str_view_t name,vise_str_view_t payload,uint32_t flags) {
    assert(vise::view(name)=="rtz.pz.pointer" && flags==0);
    ++sent; last=vise::view(payload); return VISE_OK;
}
vise_status_t VISE_CALL menu_open(void*,int32_t* out) {
    *out=menu; return VISE_OK;
}
void sample(){tick(tick_user,.016);}
void request(const char* s){ lease(nullptr,vise::view("rtz.pz.capture"),vise::view(s)); }
}
int main() {
    HMODULE lib=LoadLibraryW(L".\\plugins\\rtz-pz-cursor.asi");
    assert(lib);
    auto init=reinterpret_cast<vise_plugin_entry_fn>(GetProcAddress(lib,"vise_plugin_init"));
    assert(init);
    vise_host_api_v1 host{};
    host.size=sizeof(host);host.abi_major=VISE_ABI_MAJOR;host.abi_minor=VISE_ABI_MINOR;
    vise_plugin_info_v1 info{};
    assert(init(&host,&info)==VISE_ERR_NOT_SUPPORTED);
    host.subscribe_event=subscribe;host.register_tick=on_tick;host.emit_event=emit;host.is_menu_open=menu_open;
    assert(init(&host,&info)==VISE_OK && tick && lease);
    assert(vise::view(info.name)=="rtz-pz-cursor" && vise::view(info.version)=="0.1.1");
    sample();assert(!sent);
    request("true");menu=true;sample();assert(sent==1 && last=="false");
    menu=false;sample();assert(sent==2 && last=="false"); // no foreground game window
    request("false");sample();assert(sent==2);
    request("true");Sleep(500);sample();assert(sent==2);
    request("true");sample();assert(sent==3);
    request("null");sample();assert(sent==3);
    FreeLibrary(lib);
    puts("PASS: compiled cursor plugin, host registration, menu/focus, lease expiry and stop");
}
