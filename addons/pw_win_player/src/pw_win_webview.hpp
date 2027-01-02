#pragma once

#ifndef NOMINMAX
#define NOMINMAX
#endif
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif

#include <windows.h>
#include <objbase.h>
#include <shlobj.h>
#include <d3d11.h>
#include <d3d10.h>
#include <dxgi.h>
#include <dcomp.h>
#include <dwmapi.h>
#include <inspectable.h>
#include <roapi.h>
#include <winstring.h>
#include <EventToken.h>
#include <WebView2.h>

#ifndef WS_EX_NOREDIRECTIONBITMAP
#define WS_EX_NOREDIRECTIONBITMAP 0x00200000L
#endif

#include <algorithm>
#include <atomic>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <cwchar>
#include <deque>
#include <functional>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

namespace pw_webview {

// Self-contained Windows.Graphics.Capture (WGC) WinRT ABI declarations
// (avoids MinGW windows.foundation.h IReference<boolean>/IReference<BYTE> template clash).
struct WgcSizeInt32 {
    INT32 Width;
    INT32 Height;
};
struct WgcTimeSpan {
    INT64 Duration;
};
constexpr INT32 kPixelFormatB8G8R8A8UIntNormalized = 87;

static constexpr wchar_t kRuntimeClassGraphicsCaptureItem[] = L"Windows.Graphics.Capture.GraphicsCaptureItem";
static constexpr wchar_t kRuntimeClassDirect3D11CaptureFramePool[] = L"Windows.Graphics.Capture.Direct3D11CaptureFramePool";

static constexpr GUID kIID_IWgcClosable = {0x30D5A829, 0x7FA4, 0x4026, {0x83, 0xBB, 0xD7, 0x5B, 0xAE, 0x4E, 0xA9, 0x9E}};
struct IWgcClosable : public IInspectable {
    virtual HRESULT STDMETHODCALLTYPE Close() = 0;
};

static constexpr GUID kIID_IWgcDirect3DDevice = {0xA37624AB, 0x8D5F, 0x4650, {0x9D, 0x3E, 0x9E, 0xAE, 0x3D, 0x9B, 0xC6, 0x70}};
struct IWgcDirect3DDevice : public IInspectable {
    virtual HRESULT STDMETHODCALLTYPE Trim() = 0;
};

static constexpr GUID kIID_IWgcDirect3DSurface = {0x0BF4A146, 0x13C1, 0x4694, {0xBE, 0xE3, 0x7A, 0xBF, 0x15, 0xEA, 0xF5, 0x86}};
struct IWgcDirect3DSurface : public IInspectable {
    virtual HRESULT STDMETHODCALLTYPE get_Description(void *value) = 0;
};

static constexpr GUID kIID_IDirect3DDxgiInterfaceAccess = {0xA9B3D012, 0x3DF2, 0x4EE3, {0xB8, 0xD1, 0x86, 0x95, 0xF4, 0x57, 0xD3, 0xC1}};
struct IDirect3DDxgiInterfaceAccess : public IUnknown {
    virtual HRESULT STDMETHODCALLTYPE GetInterface(REFIID iid, void **p) = 0;
};

static constexpr GUID kIID_IWgcCaptureItemInterop = {0x3628E81B, 0x3CAC, 0x4C60, {0xB7, 0xF4, 0x23, 0xCE, 0x0E, 0x0C, 0x33, 0x56}};
struct IWgcCaptureItemInterop : public IUnknown {
    virtual HRESULT STDMETHODCALLTYPE CreateForWindow(HWND window, REFIID iid, void **result) = 0;
    virtual HRESULT STDMETHODCALLTYPE CreateForMonitor(HMONITOR monitor, REFIID iid, void **result) = 0;
};

static constexpr GUID kIID_IWgcCaptureItem = {0x79C3F95B, 0x31F7, 0x4EC2, {0xA4, 0x64, 0x63, 0x2E, 0xF5, 0xD3, 0x07, 0x60}};
struct IWgcCaptureItem : public IInspectable {
    virtual HRESULT STDMETHODCALLTYPE get_DisplayName(HSTRING *value) = 0;
    virtual HRESULT STDMETHODCALLTYPE get_Size(WgcSizeInt32 *value) = 0;
    virtual HRESULT STDMETHODCALLTYPE add_Closed(IUnknown *handler, EventRegistrationToken *token) = 0;
    virtual HRESULT STDMETHODCALLTYPE remove_Closed(EventRegistrationToken token) = 0;
};

static constexpr GUID kIID_IWgcCaptureFrame = {0xFA50C623, 0x38DA, 0x4B32, {0xAC, 0xF3, 0xFA, 0x97, 0x34, 0xAD, 0x80, 0x0E}};
struct IWgcCaptureFrame : public IInspectable {
    virtual HRESULT STDMETHODCALLTYPE get_Surface(IWgcDirect3DSurface **value) = 0;
    virtual HRESULT STDMETHODCALLTYPE get_SystemRelativeTime(WgcTimeSpan *value) = 0;
    virtual HRESULT STDMETHODCALLTYPE get_ContentSize(WgcSizeInt32 *value) = 0;
};

static constexpr GUID kIID_IWgcCaptureSession = {0x814E42A9, 0xF70F, 0x4AD7, {0x93, 0x9B, 0xFD, 0xDC, 0xC6, 0xEB, 0x88, 0x0D}};
struct IWgcCaptureSession : public IInspectable {
    virtual HRESULT STDMETHODCALLTYPE StartCapture() = 0;
};

static constexpr GUID kIID_IWgcCaptureSession2 = {0x2C39AE40, 0x7D2E, 0x5044, {0x80, 0x4E, 0x8B, 0x67, 0x99, 0xD4, 0xCF, 0x9E}};
struct IWgcCaptureSession2 : public IInspectable {
    virtual HRESULT STDMETHODCALLTYPE get_IsCursorCaptureEnabled(unsigned char *value) = 0;
    virtual HRESULT STDMETHODCALLTYPE put_IsCursorCaptureEnabled(unsigned char value) = 0;
};

static constexpr GUID kIID_IWgcCaptureSession3 = {0xF2CDD966, 0x22AE, 0x5EA1, {0x95, 0x96, 0x3A, 0x28, 0x93, 0x44, 0xC3, 0xBE}};
struct IWgcCaptureSession3 : public IInspectable {
    virtual HRESULT STDMETHODCALLTYPE get_IsBorderRequired(unsigned char *value) = 0;
    virtual HRESULT STDMETHODCALLTYPE put_IsBorderRequired(unsigned char value) = 0;
};

struct IWgcCaptureFramePool;

static constexpr GUID kIID_IWgcFrameArrivedHandler = {0x51A947F7, 0x79CF, 0x5A3E, {0xA3, 0xA5, 0x12, 0x89, 0xCF, 0xA6, 0xDF, 0xE8}};
struct IWgcFrameArrivedHandler : public IUnknown {
    virtual HRESULT STDMETHODCALLTYPE Invoke(IWgcCaptureFramePool *sender, IInspectable *args) = 0;
};

static constexpr GUID kIID_IWgcCaptureFramePool = {0x24EB6D22, 0x1975, 0x422E, {0x82, 0xE7, 0x78, 0x0D, 0xBD, 0x8D, 0xDF, 0x24}};
struct IWgcCaptureFramePool : public IInspectable {
    virtual HRESULT STDMETHODCALLTYPE Recreate(IWgcDirect3DDevice *device, INT32 pixel_format, INT32 number_of_buffers, WgcSizeInt32 size) = 0;
    virtual HRESULT STDMETHODCALLTYPE TryGetNextFrame(IWgcCaptureFrame **result) = 0;
    virtual HRESULT STDMETHODCALLTYPE add_FrameArrived(IWgcFrameArrivedHandler *handler, EventRegistrationToken *token) = 0;
    virtual HRESULT STDMETHODCALLTYPE remove_FrameArrived(EventRegistrationToken token) = 0;
    virtual HRESULT STDMETHODCALLTYPE CreateCaptureSession(IWgcCaptureItem *item, IWgcCaptureSession **result) = 0;
    virtual HRESULT STDMETHODCALLTYPE get_DispatcherQueue(IInspectable **value) = 0;
};

static constexpr GUID kIID_IWgcCaptureFramePoolStatics2 = {0x589B103F, 0x6BBC, 0x5DF5, {0xA9, 0x91, 0x02, 0xE2, 0x8B, 0x3B, 0x66, 0xD5}};
struct IWgcCaptureFramePoolStatics2 : public IInspectable {
    virtual HRESULT STDMETHODCALLTYPE CreateFreeThreaded(IWgcDirect3DDevice *device, INT32 pixel_format, INT32 number_of_buffers, WgcSizeInt32 size, IWgcCaptureFramePool **result) = 0;
};

using PFN_CreateDirect3D11DeviceFromDXGIDevice = HRESULT(WINAPI *)(IDXGIDevice *, IInspectable **);
using PFN_CreateCoreWebView2EnvironmentWithOptions = HRESULT(STDAPICALLTYPE *)(
    PCWSTR browserExecutableFolder,
    PCWSTR userDataFolder,
    ICoreWebView2EnvironmentOptions *environmentOptions,
    ICoreWebView2CreateCoreWebView2EnvironmentCompletedHandler *environmentCreatedHandler
);

static constexpr GUID kIID_IAgileObject = {0x94EA2B94, 0xE9CC, 0x49E0, {0xC0, 0xFF, 0xEE, 0x64, 0xCA, 0x8F, 0x5B, 0x90}};

template <typename Iface, typename A1, typename A2, typename Fn>
class Invoke2Handler final : public Iface {
    std::atomic<ULONG> ref_{1};
    GUID iid_;
    bool agile_;
    Fn fn_;
public:
    Invoke2Handler(const GUID &iid, Fn &&fn, bool agile = false) : iid_(iid), agile_(agile), fn_(std::move(fn)) {}
    HRESULT STDMETHODCALLTYPE QueryInterface(REFIID riid, void **ppv) override {
        if (!ppv) return E_POINTER;
        if (riid == IID_IUnknown || riid == iid_ || (agile_ && riid == kIID_IAgileObject)) {
            *ppv = static_cast<Iface *>(this);
            AddRef();
            return S_OK;
        }
        *ppv = nullptr;
        return E_NOINTERFACE;
    }
    ULONG STDMETHODCALLTYPE AddRef() override { return ++ref_; }
    ULONG STDMETHODCALLTYPE Release() override {
        ULONG r = --ref_;
        if (r == 0) delete this;
        return r;
    }
    HRESULT STDMETHODCALLTYPE Invoke(A1 a1, A2 a2) override { return fn_(a1, a2); }
};

inline std::wstring utf8_to_wide(const std::string &s) {
    if (s.empty()) return L"";
    int n = MultiByteToWideChar(CP_UTF8, 0, s.data(), static_cast<int>(s.size()), nullptr, 0);
    if (n <= 0) return L"";
    std::wstring out(static_cast<size_t>(n), L'\0');
    MultiByteToWideChar(CP_UTF8, 0, s.data(), static_cast<int>(s.size()), &out[0], n);
    return out;
}

inline std::string wide_to_utf8(const wchar_t *ws) {
    if (!ws || !*ws) return "";
    int n = WideCharToMultiByte(CP_UTF8, 0, ws, -1, nullptr, 0, nullptr, nullptr);
    if (n <= 1) return "";
    // Both calls include the terminating NUL when the input length is -1.
    std::string out(static_cast<size_t>(n), '\0');
    if (!WideCharToMultiByte(CP_UTF8, 0, ws, -1, out.data(), n, nullptr, nullptr)) return "";
    out.pop_back();
    return out;
}

inline std::string json_escape_str(const std::string &s) {
    std::string out;
    out.reserve(s.size() + 8);
    for (unsigned char c : s) {
        switch (c) {
            case '"': out += "\\\""; break;
            case '\\': out += "\\\\"; break;
            case '\b': out += "\\b"; break;
            case '\f': out += "\\f"; break;
            case '\n': out += "\\n"; break;
            case '\r': out += "\\r"; break;
            case '\t': out += "\\t"; break;
            default:
                if (c < 0x20) {
                    char buf[8];
                    std::snprintf(buf, sizeof(buf), "\\u%04x", c);
                    out += buf;
                } else {
                    out.push_back(static_cast<char>(c));
                }
        }
    }
    return out;
}

inline bool is_http_url(const std::string &u) {
    if (u.size() < 8) return false;
    auto starts_ci = [&](const char *pfx) {
        size_t n = std::strlen(pfx);
        if (u.size() < n) return false;
        for (size_t i = 0; i < n; ++i) {
            char a = u[i];
            if (a >= 'A' && a <= 'Z') a = static_cast<char>(a - 'A' + 'a');
            if (a != pfx[i]) return false;
        }
        return true;
    };
    return starts_ci("http://") || starts_ci("https://");
}

inline bool is_video_url(const std::string &url) {
    if (!is_http_url(url)) return false;
    std::string clean = url;
    size_t q = clean.find_first_of("?#");
    if (q != std::string::npos) clean.resize(q);
    while (!clean.empty() && clean.back() == '/') clean.pop_back();
    std::string lower = clean;
    for (char &c : lower) {
        if (c >= 'A' && c <= 'Z') c = static_cast<char>(c - 'A' + 'a');
    }
    if (lower.size() >= 7 && lower.compare(lower.size() - 7, 7, "/stream") == 0) {
        return true;
    }
    size_t dot = lower.rfind('.');
    size_t slash = lower.rfind('/');
    if (dot == std::string::npos || (slash != std::string::npos && dot < slash)) {
        return false;
    }
    std::string ext = lower.substr(dot + 1);
    static const char *kExts[] = {
        "mp4", "m4v", "mkv", "mov", "webm", "avi",
        "ts", "m2ts", "mts", "flv", "wmv", "3gp",
        "mpg", "mpeg", "ogv", "m3u8", "mpd"
    };
    for (const char *e : kExts) {
        if (ext == e) return true;
    }
    return false;
}

class WinWebView {
public:
    static constexpr UINT WM_RUN_TASKS = WM_APP + 42;
    static constexpr UINT WM_SHUTDOWN_HOST = WM_APP + 43;

    WinWebView() = default;
    ~WinWebView() { shutdown(); }

    void set_visible(bool vis) {
        // Reject messages immediately, even before the STA processes the hide.
        {
            std::lock_guard<std::mutex> lk(event_mtx_);
            plex_visible_ = vis;
            if (!vis) pending_plex_requests_.clear();
        }
        ensure_started();
        post_task([this, vis]() { handle_set_visible(vis); });
    }

    void resize(int w, int h) {
        int cw = std::clamp(w, 256, 2048);
        int ch = std::clamp(h, 128, 1440);
        cw = (cw / 2) * 2;
        ch = (ch / 2) * 2;
        ensure_started();
        post_task([this, cw, ch]() { handle_resize(cw, ch); });
    }

    void load_url(const std::string &raw_url) {
        std::string u = raw_url;
        while (!u.empty() && (u.front() == ' ' || u.front() == '\t' || u.front() == '\r' || u.front() == '\n')) u.erase(u.begin());
        while (!u.empty() && (u.back() == ' ' || u.back() == '\t' || u.back() == '\r' || u.back() == '\n')) u.pop_back();
        if (u.empty()) return;
        if (u.find("://") == std::string::npos) {
            u = "https://" + u;
        }
        ensure_started();
        post_task([this, u]() { handle_load_url(u); });
    }

    void go_back() {
        if (!started_.load()) return;
        post_task([this]() {
            if (webview_) {
                BOOL can = FALSE;
                if (SUCCEEDED(webview_->get_CanGoBack(&can)) && can) {
                    webview_->GoBack();
                }
            }
        });
    }

    void go_forward() {
        if (!started_.load()) return;
        post_task([this]() {
            if (webview_) {
                BOOL can = FALSE;
                if (SUCCEEDED(webview_->get_CanGoForward(&can)) && can) {
                    webview_->GoForward();
                }
            }
        });
    }

    void reload() {
        if (!started_.load()) return;
        post_task([this]() {
            if (webview_) webview_->Reload();
        });
    }

    // kind: 0=left_down, 1=move, 2=left_up, 3=right_down, 4=right_up
    void mouse_event(int kind, float x, float y, int buttons) {
        if (!started_.load()) return;
        post_task([this, kind, x, y, buttons]() {
            if (!comp_ctrl_) return;
            POINT pt{
                std::clamp(static_cast<LONG>(x), 0L, static_cast<LONG>(width_ - 1)),
                std::clamp(static_cast<LONG>(y), 0L, static_cast<LONG>(height_ - 1))
            };
            COREWEBVIEW2_MOUSE_EVENT_VIRTUAL_KEYS vkeys = COREWEBVIEW2_MOUSE_EVENT_VIRTUAL_KEYS_NONE;
            if (buttons & 1) vkeys = static_cast<COREWEBVIEW2_MOUSE_EVENT_VIRTUAL_KEYS>(vkeys | COREWEBVIEW2_MOUSE_EVENT_VIRTUAL_KEYS_LEFT_BUTTON);
            if (buttons & 2) vkeys = static_cast<COREWEBVIEW2_MOUSE_EVENT_VIRTUAL_KEYS>(vkeys | COREWEBVIEW2_MOUSE_EVENT_VIRTUAL_KEYS_RIGHT_BUTTON);

            COREWEBVIEW2_MOUSE_EVENT_KIND ev_kind = COREWEBVIEW2_MOUSE_EVENT_KIND_MOVE;
            switch (kind) {
                case 0:
                    ev_kind = COREWEBVIEW2_MOUSE_EVENT_KIND_LEFT_BUTTON_DOWN;
                    vkeys = static_cast<COREWEBVIEW2_MOUSE_EVENT_VIRTUAL_KEYS>(vkeys | COREWEBVIEW2_MOUSE_EVENT_VIRTUAL_KEYS_LEFT_BUTTON);
                    break;
                case 1:
                    ev_kind = COREWEBVIEW2_MOUSE_EVENT_KIND_MOVE;
                    break;
                case 2:
                    ev_kind = COREWEBVIEW2_MOUSE_EVENT_KIND_LEFT_BUTTON_UP;
                    break;
                case 3:
                    ev_kind = COREWEBVIEW2_MOUSE_EVENT_KIND_RIGHT_BUTTON_DOWN;
                    vkeys = static_cast<COREWEBVIEW2_MOUSE_EVENT_VIRTUAL_KEYS>(vkeys | COREWEBVIEW2_MOUSE_EVENT_VIRTUAL_KEYS_RIGHT_BUTTON);
                    break;
                case 4:
                    ev_kind = COREWEBVIEW2_MOUSE_EVENT_KIND_RIGHT_BUTTON_UP;
                    break;
                default:
                    return;
            }
            comp_ctrl_->SendMouseInput(ev_kind, vkeys, 0, pt);
        });
    }

    void scroll(float delta_y, float x, float y) {
        if (!started_.load()) return;
        post_task([this, delta_y, x, y]() {
            if (!comp_ctrl_) return;
            POINT pt{
                std::clamp(static_cast<LONG>(x), 0L, static_cast<LONG>(width_ - 1)),
                std::clamp(static_cast<LONG>(y), 0L, static_cast<LONG>(height_ - 1))
            };
            // Positive delta_y in Godot means scroll down; Win32 WM_MOUSEWHEEL negative means scroll down.
            INT32 wheel = static_cast<INT32>(-delta_y);
            if (wheel == 0) wheel = (delta_y >= 0.0f) ? -120 : 120;
            comp_ctrl_->SendMouseInput(
                COREWEBVIEW2_MOUSE_EVENT_KIND_WHEEL,
                COREWEBVIEW2_MOUSE_EVENT_VIRTUAL_KEYS_NONE,
                static_cast<UINT32>(wheel),
                pt
            );
        });
    }

    void inject_text(const std::string &text) {
        if (!started_.load() || text.empty()) return;
        post_task([this, text]() {
            if (!webview_) return;
            std::string json = "{\"text\":\"" + json_escape_str(text) + "\"}";
            std::wstring wjson = utf8_to_wide(json);
            webview_->CallDevToolsProtocolMethod(L"Input.insertText", wjson.c_str(), nullptr);
        });
    }

    void send_key(int vk, const std::string &key_name, const std::string &code_name, int modifiers) {
        if (!started_.load()) return;
        post_task([this, vk, key_name, code_name, modifiers]() {
            if (!webview_) return;
            auto dispatch = [&](const char *type) {
                char buf[512];
                std::snprintf(
                    buf, sizeof(buf),
                    "{\"type\":\"%s\",\"windowsVirtualKeyCode\":%d,\"nativeVirtualKeyCode\":%d,\"key\":\"%s\",\"code\":\"%s\",\"modifiers\":%d}",
                    type, vk, vk,
                    json_escape_str(key_name).c_str(),
                    json_escape_str(code_name).c_str(),
                    modifiers
                );
                std::wstring wjson = utf8_to_wide(buf);
                webview_->CallDevToolsProtocolMethod(L"Input.dispatchKeyEvent", wjson.c_str(), nullptr);
            };
            dispatch("rawKeyDown");
            dispatch("keyUp");
        });
    }

    void clear_input() {
        if (!started_.load()) return;
        post_task([this]() {
            if (!webview_) return;
            // Select-all + Backspace via CDP Input.dispatchKeyEvent (modifiers=2 is Ctrl)
            webview_->CallDevToolsProtocolMethod(
                L"Input.dispatchKeyEvent",
                L"{\"type\":\"rawKeyDown\",\"windowsVirtualKeyCode\":65,\"key\":\"a\",\"code\":\"KeyA\",\"modifiers\":2}",
                nullptr
            );
            webview_->CallDevToolsProtocolMethod(
                L"Input.dispatchKeyEvent",
                L"{\"type\":\"keyUp\",\"windowsVirtualKeyCode\":65,\"key\":\"a\",\"code\":\"KeyA\",\"modifiers\":2}",
                nullptr
            );
            webview_->CallDevToolsProtocolMethod(
                L"Input.dispatchKeyEvent",
                L"{\"type\":\"rawKeyDown\",\"windowsVirtualKeyCode\":8,\"key\":\"Backspace\",\"code\":\"Backspace\",\"modifiers\":0}",
                nullptr
            );
            webview_->CallDevToolsProtocolMethod(
                L"Input.dispatchKeyEvent",
                L"{\"type\":\"keyUp\",\"windowsVirtualKeyCode\":8,\"key\":\"Backspace\",\"code\":\"Backspace\",\"modifiers\":0}",
                nullptr
            );
        });
    }

    int64_t get_frame_seq() const { return frame_seq_.load(std::memory_order_acquire); }
    int get_frame_width() const {
        std::lock_guard<std::mutex> lk(frame_mtx_);
        return front_w_;
    }
    int get_frame_height() const {
        std::lock_guard<std::mutex> lk(frame_mtx_);
        return front_h_;
    }

    bool copy_front_rgba(std::vector<uint8_t> &out, int &w, int &h) const {
        std::lock_guard<std::mutex> lk(frame_mtx_);
        if (front_rgba_.empty() || front_w_ <= 0 || front_h_ <= 0) {
            w = 0;
            h = 0;
            return false;
        }
        out = front_rgba_;
        w = front_w_;
        h = front_h_;
        return true;
    }

    std::string pop_url_changed() {
        std::lock_guard<std::mutex> lk(event_mtx_);
        if (pending_urls_.empty()) return "";
        std::string u = std::move(pending_urls_.front());
        pending_urls_.pop_front();
        return u;
    }

    std::string pop_video_link() {
        std::lock_guard<std::mutex> lk(event_mtx_);
        if (pending_video_links_.empty()) return "";
        std::string u = std::move(pending_video_links_.front());
        pending_video_links_.pop_front();
        return u;
    }

    void set_plex_hook(const std::string &script) {
        std::wstring hook = utf8_to_wide(script);
        {
            std::lock_guard<std::mutex> lk(event_mtx_);
            if (hook == plex_hook_) return;
            plex_hook_ = std::move(hook);
            ++plex_revision_;
            pending_plex_requests_.clear();
        }
        // Configuration alone must not launch a browser. The first completed
        // navigation will read the latest hook if WebView2 isn't ready yet.
        if (started_.load()) post_task([this]() { apply_plex_hook(); });
    }

    void plex_result(const std::string &id, bool success) {
        if (!started_.load() || id.empty() || id.size() > 128 ||
            id.find_first_not_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789") != std::string::npos) return;
        post_task([this, id, success]() {
            if (!webview_ || !active_plex_revision_) return;
            std::wstring js = L"window.__pwPlex && window.__pwPlex.finish(\"" + utf8_to_wide(id) +
                              (success ? L"\",true)" : L"\",false)");
            webview_->ExecuteScript(js.c_str(), nullptr);
        });
    }

    std::string pop_plex_request() {
        std::lock_guard<std::mutex> lk(event_mtx_);
        if (pending_plex_requests_.empty()) return "";
        std::string request = std::move(pending_plex_requests_.front());
        pending_plex_requests_.pop_front();
        return request;
    }

    std::string get_status() const {
        std::lock_guard<std::mutex> lk(status_mtx_);
        return status_str_;
    }

    void shutdown() {
        if (!started_.exchange(false)) return;
        closing_.store(true);
        HWND hw = hwnd_.load();
        if (hw) {
            PostMessageW(hw, WM_SHUTDOWN_HOST, 0, 0);
        }
        if (thread_.joinable()) {
            thread_.join();
        }
    }

private:
    void set_status(const std::string &s) {
        std::lock_guard<std::mutex> lk(status_mtx_);
        status_str_ = s;
    }

    void push_url_changed(const std::string &u) {
        std::lock_guard<std::mutex> lk(event_mtx_);
        if (pending_urls_.size() > 16) pending_urls_.pop_front();
        pending_urls_.push_back(u);
    }

    void push_video_link(const std::string &u) {
        ULONGLONG now = GetTickCount64();
        std::lock_guard<std::mutex> lk(event_mtx_);
        if (u == last_video_link_ && (now - last_video_link_ms_) < 1200) {
            return;
        }
        last_video_link_ = u;
        last_video_link_ms_ = now;
        if (pending_video_links_.size() > 8) pending_video_links_.pop_front();
        pending_video_links_.push_back(u);
    }

    // STA only. ExecuteScript targets the top-level document, unlike a permanent
    // AddScriptToExecuteOnDocumentCreated registration (which includes frames).
    void apply_plex_hook(bool navigation_completed = false) {
        if (!webview_) return;
        std::wstring hook;
        uint64_t revision;
        {
            std::lock_guard<std::mutex> lk(event_mtx_);
            // Reloading the same URL need not raise SourceChanged.
            if (navigation_completed) pending_plex_requests_.clear();
            else if (active_plex_revision_ == plex_revision_) return;
            hook = plex_hook_;
            revision = plex_revision_;
        }
        if (active_plex_revision_ && active_plex_revision_ != revision) {
            webview_->ExecuteScript(L"window.__pwPlex && window.__pwPlex.dispose()", nullptr);
        }
        active_plex_revision_ = 0;
        if (!hook.empty() && SUCCEEDED(webview_->ExecuteScript(hook.c_str(), nullptr))) {
            active_plex_revision_ = revision;
        }
    }

    void receive_plex_request(ICoreWebView2WebMessageReceivedEventArgs *args, const wchar_t *payload) {
        if (!visible_ || !active_plex_revision_ || !*payload || std::wcslen(payload) > 4096) return;
        // Only WebView2 identifies the sender. Never accept a source supplied by JS.
        LPWSTR uri = nullptr;
        if (FAILED(args->get_Source(&uri)) || !uri) return;
        std::string source = std::wcslen(uri) <= 8192 ? wide_to_utf8(uri) : "";
        CoTaskMemFree(uri);
        if (!is_http_url(source) || source.size() > 8192) return;
        std::string body = wide_to_utf8(payload);
        if (body.empty() || body.size() > 4096) return;
        auto has_token = [](std::string s) {
            for (char &c : s) if (c >= 'A' && c <= 'Z') c += 'a' - 'A';
            return s.find("x-plex-token") != std::string::npos;
        };
        if (has_token(source) || has_token(body)) return;
        std::lock_guard<std::mutex> lk(event_mtx_);
        if (!plex_visible_ || active_plex_revision_ != plex_revision_ || pending_plex_requests_.size() >= 8) return;
        pending_plex_requests_.push_back("{\"source\":\"" + json_escape_str(source) +
                                         "\",\"payload\":\"" + json_escape_str(body) + "\"}");
    }

    void ensure_started() {
        if (started_.exchange(true)) return;
        closing_.store(false);
        set_status("starting");
        thread_ = std::thread(&WinWebView::sta_thread_main, this);
    }

    void post_task(std::function<void()> fn) {
        {
            std::lock_guard<std::mutex> lk(task_mtx_);
            tasks_.push_back(std::move(fn));
        }
        HWND hw = hwnd_.load();
        if (hw) {
            PostMessageW(hw, WM_RUN_TASKS, 0, 0);
        }
    }

    void drain_tasks() {
        std::deque<std::function<void()>> local;
        {
            std::lock_guard<std::mutex> lk(task_mtx_);
            local.swap(tasks_);
        }
        while (!local.empty()) {
            auto fn = std::move(local.front());
            local.pop_front();
            if (fn) fn();
        }
    }

    static LRESULT CALLBACK host_wnd_proc(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp) {
        auto *self = reinterpret_cast<WinWebView *>(GetWindowLongPtrW(hwnd, GWLP_USERDATA));
        if (msg == WM_NCCREATE) {
            auto *cs = reinterpret_cast<CREATESTRUCTW *>(lp);
            SetWindowLongPtrW(hwnd, GWLP_USERDATA, reinterpret_cast<LONG_PTR>(cs->lpCreateParams));
            return DefWindowProcW(hwnd, msg, wp, lp);
        }
        if (self) {
            if (msg == WM_RUN_TASKS) {
                self->drain_tasks();
                return 0;
            }
            if (msg == WM_SHUTDOWN_HOST) {
                DestroyWindow(hwnd);
                return 0;
            }
            if (msg == WM_DESTROY) {
                PostQuitMessage(0);
                return 0;
            }
        }
        return DefWindowProcW(hwnd, msg, wp, lp);
    }

    static std::wstring get_dll_directory() {
        HMODULE hm = nullptr;
        if (!GetModuleHandleExW(
                GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
                reinterpret_cast<LPCWSTR>(&WinWebView::get_dll_directory),
                &hm)) {
            return L"";
        }
        wchar_t path[MAX_PATH] = {};
        DWORD len = GetModuleFileNameW(hm, path, MAX_PATH);
        if (len == 0 || len >= MAX_PATH) return L"";
        std::wstring ws(path, len);
        size_t pos = ws.find_last_of(L"\\/");
        return (pos != std::wstring::npos) ? ws.substr(0, pos) : L"";
    }

    static std::wstring get_user_data_folder() {
        wchar_t *local_app = nullptr;
        std::wstring base;
        if (SUCCEEDED(SHGetKnownFolderPath(FOLDERID_LocalAppData, 0, nullptr, &local_app)) && local_app) {
            base = local_app;
            CoTaskMemFree(local_app);
        } else {
            wchar_t tmp[MAX_PATH] = {};
            GetTempPathW(MAX_PATH, tmp);
            base = tmp;
        }
        return base + L"\\PW VR Player\\WebView2";
    }

    bool init_d3d_and_dcomp(HWND hwnd) {
        UINT flags = D3D11_CREATE_DEVICE_BGRA_SUPPORT;
        D3D_FEATURE_LEVEL fl = D3D_FEATURE_LEVEL_11_0;
        HRESULT hr = D3D11CreateDevice(
            nullptr,
            D3D_DRIVER_TYPE_HARDWARE,
            nullptr,
            flags,
            nullptr,
            0,
            D3D11_SDK_VERSION,
            &d3d_device_,
            &fl,
            &d3d_ctx_
        );
        if (FAILED(hr) || !d3d_device_ || !d3d_ctx_) {
            set_status("error: D3D11CreateDevice failed");
            return false;
        }

        // Enable multithread protection because WGC FrameArrived copies on a free-threaded worker
        // while DirectComposition shares the same D3D11 device on the STA thread.
        ID3D10Multithread *mt = nullptr;
        if (SUCCEEDED(d3d_device_->QueryInterface(__uuidof(ID3D10Multithread), reinterpret_cast<void **>(&mt))) && mt) {
            mt->SetMultithreadProtected(TRUE);
            mt->Release();
        }

        IDXGIDevice *dxgi_dev = nullptr;
        hr = d3d_device_->QueryInterface(__uuidof(IDXGIDevice), reinterpret_cast<void **>(&dxgi_dev));
        if (FAILED(hr) || !dxgi_dev) {
            set_status("error: QueryInterface IDXGIDevice failed");
            return false;
        }

        hr = DCompositionCreateDevice(dxgi_dev, __uuidof(IDCompositionDevice), reinterpret_cast<void **>(&dcomp_device_));
        if (FAILED(hr) || !dcomp_device_) {
            dxgi_dev->Release();
            set_status("error: DCompositionCreateDevice failed");
            return false;
        }

        hr = dcomp_device_->CreateTargetForHwnd(hwnd, TRUE, &dcomp_target_);
        if (FAILED(hr) || !dcomp_target_) {
            dxgi_dev->Release();
            set_status("error: CreateTargetForHwnd failed");
            return false;
        }

        hr = dcomp_device_->CreateVisual(&dcomp_visual_);
        if (FAILED(hr) || !dcomp_visual_) {
            dxgi_dev->Release();
            set_status("error: CreateVisual failed");
            return false;
        }

        dcomp_target_->SetRoot(dcomp_visual_);
        dcomp_device_->Commit();

        // Create WinRT IDirect3DDevice wrapper for WGC
        HMODULE d3d11_mod = GetModuleHandleW(L"d3d11.dll");
        auto create_winrt_dev = d3d11_mod
            ? reinterpret_cast<PFN_CreateDirect3D11DeviceFromDXGIDevice>(GetProcAddress(d3d11_mod, "CreateDirect3D11DeviceFromDXGIDevice"))
            : nullptr;
        if (create_winrt_dev) {
            IInspectable *insp = nullptr;
            if (SUCCEEDED(create_winrt_dev(dxgi_dev, &insp)) && insp) {
                insp->QueryInterface(
                    kIID_IWgcDirect3DDevice,
                    reinterpret_cast<void **>(&winrt_d3d_device_)
                );
                insp->Release();
            }
        }
        dxgi_dev->Release();
        return true;
    }

    void stop_wgc_capture() {
        std::lock_guard<std::mutex> lk(wgc_mtx_);
        wgc_active_.store(false);
        if (frame_pool_ && frame_arrived_token_.value != 0) {
            frame_pool_->remove_FrameArrived(frame_arrived_token_);
            frame_arrived_token_.value = 0;
        }
        if (capture_session_) {
            IWgcClosable *closable = nullptr;
            if (SUCCEEDED(capture_session_->QueryInterface(kIID_IWgcClosable, reinterpret_cast<void **>(&closable))) && closable) {
                closable->Close();
                closable->Release();
            }
            capture_session_->Release();
            capture_session_ = nullptr;
        }
        if (frame_pool_) {
            IWgcClosable *closable = nullptr;
            if (SUCCEEDED(frame_pool_->QueryInterface(kIID_IWgcClosable, reinterpret_cast<void **>(&closable))) && closable) {
                closable->Close();
                closable->Release();
            }
            frame_pool_->Release();
            frame_pool_ = nullptr;
        }
        if (capture_item_) {
            capture_item_->Release();
            capture_item_ = nullptr;
        }
        if (staging_tex_) {
            staging_tex_->Release();
            staging_tex_ = nullptr;
            staging_w_ = 0;
            staging_h_ = 0;
        }
    }

    bool start_wgc_capture() {
        stop_wgc_capture();
        HWND hw = hwnd_.load();
        if (!hw || !winrt_d3d_device_ || !d3d_device_ || !d3d_ctx_) {
            set_status("error: WGC prerequisites unavailable");
            return false;
        }

        HSTRING hs_item = nullptr;
        HRESULT hr = WindowsCreateString(
            kRuntimeClassGraphicsCaptureItem,
            static_cast<UINT32>(std::wcslen(kRuntimeClassGraphicsCaptureItem)),
            &hs_item
        );
        if (FAILED(hr)) return false;

        IWgcCaptureItemInterop *item_interop = nullptr;
        hr = RoGetActivationFactory(hs_item, kIID_IWgcCaptureItemInterop, reinterpret_cast<void **>(&item_interop));
        WindowsDeleteString(hs_item);
        if (FAILED(hr) || !item_interop) {
            set_status("error: RoGetActivationFactory GraphicsCaptureItem failed");
            return false;
        }

        IWgcCaptureItem *item = nullptr;
        hr = item_interop->CreateForWindow(
            hw,
            kIID_IWgcCaptureItem,
            reinterpret_cast<void **>(&item)
        );
        item_interop->Release();
        if (FAILED(hr) || !item) {
            char buf[96];
            std::snprintf(buf, sizeof(buf), "error: WGC CreateForWindow failed (0x%08lx)", static_cast<unsigned long>(hr));
            set_status(buf);
            return false;
        }

        WgcSizeInt32 item_sz{width_, height_};
        item->get_Size(&item_sz);
        if (item_sz.Width <= 0 || item_sz.Height <= 0) {
            item_sz = {width_, height_};
        }

        HSTRING hs_pool = nullptr;
        hr = WindowsCreateString(
            kRuntimeClassDirect3D11CaptureFramePool,
            static_cast<UINT32>(std::wcslen(kRuntimeClassDirect3D11CaptureFramePool)),
            &hs_pool
        );
        if (FAILED(hr)) {
            item->Release();
            return false;
        }

        IWgcCaptureFramePoolStatics2 *pool_statics2 = nullptr;
        hr = RoGetActivationFactory(
            hs_pool,
            kIID_IWgcCaptureFramePoolStatics2,
            reinterpret_cast<void **>(&pool_statics2)
        );
        WindowsDeleteString(hs_pool);
        if (FAILED(hr) || !pool_statics2) {
            item->Release();
            set_status("error: WGC CreateFreeThreaded unavailable");
            return false;
        }

        IWgcCaptureFramePool *pool = nullptr;
        hr = pool_statics2->CreateFreeThreaded(
            winrt_d3d_device_,
            kPixelFormatB8G8R8A8UIntNormalized,
            2,
            item_sz,
            &pool
        );
        pool_statics2->Release();
        if (FAILED(hr) || !pool) {
            item->Release();
            set_status("error: WGC CreateFreeThreaded failed");
            return false;
        }

        IWgcCaptureSession *session = nullptr;
        hr = pool->CreateCaptureSession(item, &session);
        if (FAILED(hr) || !session) {
            pool->Release();
            item->Release();
            set_status("error: WGC CreateCaptureSession failed");
            return false;
        }

        // Disable OS cursor & yellow capture border (Windows 10 2004+ / Windows 11)
        IWgcCaptureSession2 *sess2 = nullptr;
        if (SUCCEEDED(session->QueryInterface(kIID_IWgcCaptureSession2, reinterpret_cast<void **>(&sess2))) && sess2) {
            sess2->put_IsCursorCaptureEnabled(0);
            sess2->Release();
        }
        IWgcCaptureSession3 *sess3 = nullptr;
        if (SUCCEEDED(session->QueryInterface(kIID_IWgcCaptureSession3, reinterpret_cast<void **>(&sess3))) && sess3) {
            sess3->put_IsBorderRequired(0);
            sess3->Release();
        }

        auto *handler = new Invoke2Handler<
            IWgcFrameArrivedHandler,
            IWgcCaptureFramePool *,
            IInspectable *,
            std::function<HRESULT(IWgcCaptureFramePool *, IInspectable *)>
        >(kIID_IWgcFrameArrivedHandler, [this](IWgcCaptureFramePool *sender, IInspectable *) -> HRESULT {
            on_wgc_frame_arrived(sender);
            return S_OK;
        }, true);

        {
            std::lock_guard<std::mutex> lk(wgc_mtx_);
            capture_item_ = item;
            frame_pool_ = pool;
            capture_session_ = session;
            pool_w_ = item_sz.Width;
            pool_h_ = item_sz.Height;
            hr = frame_pool_->add_FrameArrived(handler, &frame_arrived_token_);
            handler->Release();
            if (FAILED(hr)) {
                char buf[96];
                std::snprintf(buf, sizeof(buf), "error: WGC add_FrameArrived failed (0x%08lx)", static_cast<unsigned long>(hr));
                set_status(buf);
                return false;
            }
            wgc_active_.store(true);
            hr = capture_session_->StartCapture();
            if (FAILED(hr)) {
                wgc_active_.store(false);
                set_status("error: WGC StartCapture failed");
                return false;
            }
        }
        set_status("wgc_d3d11");
        return true;
    }

    void on_wgc_frame_arrived(IWgcCaptureFramePool *sender) {
        if (!wgc_active_.load() || closing_.load() || !sender) return;
        std::lock_guard<std::mutex> lk(wgc_mtx_);
        if (!wgc_active_.load() || !frame_pool_ || !d3d_device_ || !d3d_ctx_) return;

        IWgcCaptureFrame *frame = nullptr;
        if (FAILED(sender->TryGetNextFrame(&frame)) || !frame) return;

        WgcSizeInt32 content_sz{0, 0};
        frame->get_ContentSize(&content_sz);

        IWgcDirect3DSurface *surf = nullptr;
        if (SUCCEEDED(frame->get_Surface(&surf)) && surf) {
            IDirect3DDxgiInterfaceAccess *access = nullptr;
            if (SUCCEEDED(surf->QueryInterface(kIID_IDirect3DDxgiInterfaceAccess, reinterpret_cast<void **>(&access))) && access) {
                ID3D11Texture2D *src_tex = nullptr;
                if (SUCCEEDED(access->GetInterface(__uuidof(ID3D11Texture2D), reinterpret_cast<void **>(&src_tex))) && src_tex) {
                    D3D11_TEXTURE2D_DESC desc = {};
                    src_tex->GetDesc(&desc);
                    int tex_w = static_cast<int>(desc.Width);
                    int tex_h = static_cast<int>(desc.Height);
                    int copy_w = (content_sz.Width > 0) ? std::min(content_sz.Width, tex_w) : tex_w;
                    int copy_h = (content_sz.Height > 0) ? std::min(content_sz.Height, tex_h) : tex_h;

                    if (copy_w > 0 && copy_h > 0) {
                        if (!staging_tex_ || staging_w_ != tex_w || staging_h_ != tex_h) {
                            if (staging_tex_) {
                                staging_tex_->Release();
                                staging_tex_ = nullptr;
                            }
                            D3D11_TEXTURE2D_DESC sdesc = desc;
                            sdesc.Usage = D3D11_USAGE_STAGING;
                            sdesc.BindFlags = 0;
                            sdesc.CPUAccessFlags = D3D11_CPU_ACCESS_READ;
                            sdesc.MiscFlags = 0;
                            if (SUCCEEDED(d3d_device_->CreateTexture2D(&sdesc, nullptr, &staging_tex_))) {
                                staging_w_ = tex_w;
                                staging_h_ = tex_h;
                            }
                        }

                        if (staging_tex_) {
                            d3d_ctx_->CopyResource(staging_tex_, src_tex);
                            D3D11_MAPPED_SUBRESOURCE mapped = {};
                            if (SUCCEEDED(d3d_ctx_->Map(staging_tex_, 0, D3D11_MAP_READ, 0, &mapped))) {
                                const size_t out_bytes = static_cast<size_t>(copy_w) * static_cast<size_t>(copy_h) * 4;
                                scratch_rgba_.resize(out_bytes);
                                const uint8_t *src_base = static_cast<const uint8_t *>(mapped.pData);
                                uint8_t *dst_base = scratch_rgba_.data();
                                for (int y = 0; y < copy_h; ++y) {
                                    const uint8_t *srow = src_base + static_cast<size_t>(y) * mapped.RowPitch;
                                    uint8_t *drow = dst_base + static_cast<size_t>(y) * static_cast<size_t>(copy_w) * 4;
                                    for (int x = 0; x < copy_w; ++x) {
                                        const size_t o = static_cast<size_t>(x) * 4;
                                        // BGRA -> RGBA (opaque alpha)
                                        drow[o + 0] = srow[o + 2];
                                        drow[o + 1] = srow[o + 1];
                                        drow[o + 2] = srow[o + 0];
                                        drow[o + 3] = 255;
                                    }
                                }
                                d3d_ctx_->Unmap(staging_tex_, 0);
                                {
                                    std::lock_guard<std::mutex> flk(frame_mtx_);
                                    front_rgba_.swap(scratch_rgba_);
                                    front_w_ = copy_w;
                                    front_h_ = copy_h;
                                }
                                frame_seq_.fetch_add(1, std::memory_order_release);
                            }
                        }
                    }
                    src_tex->Release();
                }
                access->Release();
            }
            surf->Release();
        }

        frame->Release();

        // If window resized, recreate frame pool to match new content size.
        if (content_sz.Width > 0 && content_sz.Height > 0 && (content_sz.Width != pool_w_ || content_sz.Height != pool_h_)) {
            pool_w_ = content_sz.Width;
            pool_h_ = content_sz.Height;
            frame_pool_->Recreate(
                winrt_d3d_device_,
                kPixelFormatB8G8R8A8UIntNormalized,
                2,
                content_sz
            );
        }
    }

    void init_webview2() {
        std::wstring dll_dir = get_dll_directory();
        std::wstring loader_path = dll_dir.empty() ? L"WebView2Loader.dll" : (dll_dir + L"\\WebView2Loader.dll");
        webview_loader_mod_ = LoadLibraryW(loader_path.c_str());
        if (!webview_loader_mod_) {
            webview_loader_mod_ = LoadLibraryW(L"WebView2Loader.dll");
        }
        if (!webview_loader_mod_) {
            set_status("error: WebView2Loader.dll not found");
            return;
        }

        auto create_env = reinterpret_cast<PFN_CreateCoreWebView2EnvironmentWithOptions>(
            GetProcAddress(webview_loader_mod_, "CreateCoreWebView2EnvironmentWithOptions")
        );
        if (!create_env) {
            set_status("error: CreateCoreWebView2EnvironmentWithOptions missing");
            return;
        }

        std::wstring udf = get_user_data_folder();
        auto *env_handler = new Invoke2Handler<
            ICoreWebView2CreateCoreWebView2EnvironmentCompletedHandler,
            HRESULT,
            ICoreWebView2Environment *,
            std::function<HRESULT(HRESULT, ICoreWebView2Environment *)>
        >(IID_ICoreWebView2CreateCoreWebView2EnvironmentCompletedHandler, [this](HRESULT res, ICoreWebView2Environment *env) -> HRESULT {
            if (FAILED(res) || !env || closing_.load()) {
                set_status("error: WebView2 Runtime not installed or init failed");
                return S_OK;
            }
            ICoreWebView2Environment3 *env3 = nullptr;
            if (FAILED(env->QueryInterface(IID_ICoreWebView2Environment3, reinterpret_cast<void **>(&env3))) || !env3) {
                set_status("error: ICoreWebView2Environment3 unavailable");
                return S_OK;
            }
            env_ = env;
            env_->AddRef();

            auto *ctrl_handler = new Invoke2Handler<
                ICoreWebView2CreateCoreWebView2CompositionControllerCompletedHandler,
                HRESULT,
                ICoreWebView2CompositionController *,
                std::function<HRESULT(HRESULT, ICoreWebView2CompositionController *)>
            >(IID_ICoreWebView2CreateCoreWebView2CompositionControllerCompletedHandler, [this](HRESULT cr, ICoreWebView2CompositionController *comp) -> HRESULT {
                if (FAILED(cr) || !comp || closing_.load()) {
                    set_status("error: CreateCoreWebView2CompositionController failed");
                    return S_OK;
                }
                on_webview2_ready(comp);
                return S_OK;
            });

            HRESULT hr2 = env3->CreateCoreWebView2CompositionController(hwnd_.load(), ctrl_handler);
            ctrl_handler->Release();
            env3->Release();
            if (FAILED(hr2)) {
                set_status("error: CreateCoreWebView2CompositionController call failed");
            }
            return S_OK;
        });

        HRESULT hr = create_env(nullptr, udf.c_str(), nullptr, env_handler);
        env_handler->Release();
        if (FAILED(hr)) {
            set_status("error: WebView2 environment creation failed");
        }
    }

    void on_webview2_ready(ICoreWebView2CompositionController *comp) {
        comp_ctrl_ = comp;
        comp_ctrl_->AddRef();
        comp_ctrl_->QueryInterface(IID_ICoreWebView2Controller, reinterpret_cast<void **>(&controller_));
        if (controller_) {
            ICoreWebView2Controller3 *ctrl3 = nullptr;
            if (SUCCEEDED(controller_->QueryInterface(IID_ICoreWebView2Controller3, reinterpret_cast<void **>(&ctrl3))) && ctrl3) {
                ctrl3->put_ShouldDetectMonitorScaleChanges(FALSE);
                ctrl3->put_RasterizationScale(1.0);
                ctrl3->put_BoundsMode(COREWEBVIEW2_BOUNDS_MODE_USE_RAW_PIXELS);
                ctrl3->Release();
            }
            controller_->get_CoreWebView2(&webview_);
            controller_->put_Bounds(RECT{0, 0, width_, height_});
            controller_->put_IsVisible(visible_ ? TRUE : FALSE);
        }
        if (dcomp_visual_) {
            comp_ctrl_->put_RootVisualTarget(dcomp_visual_);
        }
        if (dcomp_device_) {
            dcomp_device_->Commit();
        }

        if (webview_) {
            ICoreWebView2Settings *settings = nullptr;
            if (SUCCEEDED(webview_->get_Settings(&settings)) && settings) {
                settings->put_IsScriptEnabled(TRUE);
                settings->put_IsWebMessageEnabled(TRUE);
                settings->put_AreDefaultContextMenusEnabled(FALSE);
                settings->put_AreDevToolsEnabled(FALSE);
                settings->put_IsStatusBarEnabled(FALSE);
                settings->put_IsZoomControlEnabled(FALSE);
                settings->Release();
            }

            // Mute audio while hidden
            ICoreWebView2_8 *wv8 = nullptr;
            if (SUCCEEDED(webview_->QueryInterface(IID_ICoreWebView2_8, reinterpret_cast<void **>(&wv8))) && wv8) {
                wv8->put_IsMuted(visible_ ? FALSE : TRUE);
                wv8->Release();
            }

            // NavigationStarting: intercept direct video URLs
            auto *nav_handler = new Invoke2Handler<
                ICoreWebView2NavigationStartingEventHandler,
                ICoreWebView2 *,
                ICoreWebView2NavigationStartingEventArgs *,
                std::function<HRESULT(ICoreWebView2 *, ICoreWebView2NavigationStartingEventArgs *)>
            >(IID_ICoreWebView2NavigationStartingEventHandler, [this](ICoreWebView2 *, ICoreWebView2NavigationStartingEventArgs *args) -> HRESULT {
                if (!args) return S_OK;
                LPWSTR uri = nullptr;
                if (SUCCEEDED(args->get_Uri(&uri)) && uri) {
                    std::string u = wide_to_utf8(uri);
                    CoTaskMemFree(uri);
                    if (is_video_url(u)) {
                        args->put_Cancel(TRUE);
                        push_video_link(u);
                    }
                }
                return S_OK;
            });
            webview_->add_NavigationStarting(nav_handler, &nav_token_);
            nav_handler->Release();

            // WebView2's NavigationCompleted is for the top-level document only.
            auto *completed_handler = new Invoke2Handler<
                ICoreWebView2NavigationCompletedEventHandler,
                ICoreWebView2 *,
                ICoreWebView2NavigationCompletedEventArgs *,
                std::function<HRESULT(ICoreWebView2 *, ICoreWebView2NavigationCompletedEventArgs *)>
            >(IID_ICoreWebView2NavigationCompletedEventHandler, [this](ICoreWebView2 *, ICoreWebView2NavigationCompletedEventArgs *args) -> HRESULT {
                BOOL success = FALSE;
                if (args && SUCCEEDED(args->get_IsSuccess(&success)) && success) apply_plex_hook(true);
                return S_OK;
            });
            webview_->add_NavigationCompleted(completed_handler, &completed_token_);
            completed_handler->Release();

            // SourceChanged: keep Godot address bar synced
            auto *src_handler = new Invoke2Handler<
                ICoreWebView2SourceChangedEventHandler,
                ICoreWebView2 *,
                ICoreWebView2SourceChangedEventArgs *,
                std::function<HRESULT(ICoreWebView2 *, ICoreWebView2SourceChangedEventArgs *)>
            >(IID_ICoreWebView2SourceChangedEventHandler, [this](ICoreWebView2 *sender, ICoreWebView2SourceChangedEventArgs *args) -> HRESULT {
                if (!sender) return S_OK;
                BOOL new_document = FALSE;
                if (args && SUCCEEDED(args->get_IsNewDocument(&new_document)) && new_document) {
                    active_plex_revision_ = 0;
                    std::lock_guard<std::mutex> lk(event_mtx_);
                    pending_plex_requests_.clear();
                }
                LPWSTR uri = nullptr;
                if (SUCCEEDED(sender->get_Source(&uri)) && uri) {
                    std::string u = wide_to_utf8(uri);
                    CoTaskMemFree(uri);
                    if (!u.empty() && u != "about:blank") {
                        current_url_ = u;
                        push_url_changed(u);
                    }
                }
                return S_OK;
            });
            webview_->add_SourceChanged(src_handler, &src_token_);
            src_handler->Release();

            // NewWindowRequested: keep target=_blank links inside VR WebView (or launch video directly)
            auto *nw_handler = new Invoke2Handler<
                ICoreWebView2NewWindowRequestedEventHandler,
                ICoreWebView2 *,
                ICoreWebView2NewWindowRequestedEventArgs *,
                std::function<HRESULT(ICoreWebView2 *, ICoreWebView2NewWindowRequestedEventArgs *)>
            >(IID_ICoreWebView2NewWindowRequestedEventHandler, [this](ICoreWebView2 *sender, ICoreWebView2NewWindowRequestedEventArgs *args) -> HRESULT {
                if (!args) return S_OK;
                LPWSTR uri = nullptr;
                if (SUCCEEDED(args->get_Uri(&uri)) && uri) {
                    std::string u = wide_to_utf8(uri);
                    CoTaskMemFree(uri);
                    args->put_Handled(TRUE);
                    if (is_video_url(u)) {
                        push_video_link(u);
                    } else if (sender && is_http_url(u)) {
                        std::wstring wu = utf8_to_wide(u);
                        sender->Navigate(wu.c_str());
                    }
                }
                return S_OK;
            });
            webview_->add_NewWindowRequested(nw_handler, &nw_token_);
            nw_handler->Release();

            // WebMessageReceived: JS video link click interceptor (matches Android WebViewManager.kt)
            auto *msg_handler = new Invoke2Handler<
                ICoreWebView2WebMessageReceivedEventHandler,
                ICoreWebView2 *,
                ICoreWebView2WebMessageReceivedEventArgs *,
                std::function<HRESULT(ICoreWebView2 *, ICoreWebView2WebMessageReceivedEventArgs *)>
            >(IID_ICoreWebView2WebMessageReceivedEventHandler, [this](ICoreWebView2 *, ICoreWebView2WebMessageReceivedEventArgs *args) -> HRESULT {
                if (!args) return S_OK;
                LPWSTR msg = nullptr;
                if (SUCCEEDED(args->TryGetWebMessageAsString(&msg)) && msg) {
                    // CoreWebView2.WebMessageReceived (not Frame.WebMessageReceived)
                    // receives posts from the top-level document only.
                    if (std::wcsncmp(msg, L"PWPLEX:", 7) == 0) {
                        receive_plex_request(args, msg + 7);
                        CoTaskMemFree(msg);
                        return S_OK;
                    }
                    std::string s = wide_to_utf8(msg);
                    CoTaskMemFree(msg);
                    const std::string pfx = "PWVIDEO:";
                    if (s.compare(0, pfx.size(), pfx) == 0) {
                        std::string u = s.substr(pfx.size());
                        if (is_http_url(u)) {
                            push_video_link(u);
                        }
                    }
                }
                return S_OK;
            });
            webview_->add_WebMessageReceived(msg_handler, &msg_token_);
            msg_handler->Release();

            // Inject click interceptor on every page (detects direct video links & /stream links like Stash/Jellyfin)
            static const wchar_t *kVideoHookJs = LR"JS(
(function(){
  if (window.__pwVideoHookInstalled) return;
  window.__pwVideoHookInstalled = true;
  var reExt = /\.(mp4|m4v|mkv|mov|webm|avi|ts|m2ts|mts|flv|wmv|3gp|mpg|mpeg|ogv|m3u8|mpd)(\?|#|$)/i;
  function isVid(u){
    if (!u || typeof u !== 'string') return false;
    if (!/^https?:\/\//i.test(u)) return false;
    var clean = u.split('?')[0].split('#')[0].replace(/\/+$/,'');
    return reExt.test(u) || /\/stream$/i.test(clean);
  }
  document.addEventListener('click', function(ev){
    var el = ev.target;
    while (el && el !== document) {
      if (el.tagName === 'A' && el.href && isVid(el.href)) {
        ev.preventDefault();
        ev.stopPropagation();
        try { window.chrome.webview.postMessage('PWVIDEO:' + el.href); } catch(e){}
        return;
      }
      el = el.parentElement;
    }
  }, true);
})();
)JS";
            webview_->AddScriptToExecuteOnDocumentCreated(kVideoHookJs, nullptr);

            std::string initial = !pending_url_.empty() ? pending_url_ : "https://www.google.com";
            pending_url_.clear();
            std::wstring wu = utf8_to_wide(initial);
            webview_->Navigate(wu.c_str());
        }

        if (visible_) {
            start_wgc_capture();
        }
    }

    void handle_set_visible(bool vis) {
        visible_ = vis;
        if (controller_) {
            controller_->put_IsVisible(vis ? TRUE : FALSE);
        }
        if (webview_) {
            ICoreWebView2_8 *wv8 = nullptr;
            if (SUCCEEDED(webview_->QueryInterface(IID_ICoreWebView2_8, reinterpret_cast<void **>(&wv8))) && wv8) {
                wv8->put_IsMuted(vis ? FALSE : TRUE);
                wv8->Release();
            }
        }
        if (dcomp_device_) {
            dcomp_device_->Commit();
        }
        if (vis) {
            if (comp_ctrl_ && !wgc_active_.load()) {
                start_wgc_capture();
            }
        } else {
            stop_wgc_capture();
        }
    }

    void handle_resize(int w, int h) {
        if (w == width_ && h == height_) return;
        width_ = w;
        height_ = h;
        HWND hw = hwnd_.load();
        if (hw) {
            SetWindowPos(hw, nullptr, 0, 0, width_, height_, SWP_NOMOVE | SWP_NOZORDER | SWP_NOACTIVATE);
        }
        if (controller_) {
            controller_->put_Bounds(RECT{0, 0, width_, height_});
        }
        if (dcomp_device_) {
            dcomp_device_->Commit();
        }
    }

    void handle_load_url(const std::string &url) {
        if (is_video_url(url)) {
            push_video_link(url);
            return;
        }
        if (webview_) {
            std::wstring wu = utf8_to_wide(url);
            webview_->Navigate(wu.c_str());
        } else {
            pending_url_ = url;
        }
    }

    void sta_thread_main() {
        HRESULT ole_hr = OleInitialize(nullptr);
        HRESULT ro_hr = RoInitialize(RO_INIT_SINGLETHREADED);

        HINSTANCE hinst = GetModuleHandleW(nullptr);
        static const wchar_t *kClassName = L"PWWinWebViewHostClass";
        WNDCLASSEXW wc = {};
        wc.cbSize = sizeof(wc);
        wc.lpfnWndProc = &WinWebView::host_wnd_proc;
        wc.hInstance = hinst;
        wc.lpszClassName = kClassName;
        RegisterClassExW(&wc);

        HWND hw = CreateWindowExW(
            WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE | WS_EX_TRANSPARENT | WS_EX_NOREDIRECTIONBITMAP,
            kClassName,
            L"PWWebViewHost",
            WS_POPUP | WS_VISIBLE,
            -32000, -32000,
            width_, height_,
            nullptr,
            nullptr,
            hinst,
            this
        );
        if (!hw) {
            set_status("error: CreateWindowExW failed");
            if (SUCCEEDED(ro_hr)) RoUninitialize();
            if (SUCCEEDED(ole_hr)) OleUninitialize();
            return;
        }
        hwnd_.store(hw);
        ShowWindow(hw, SW_SHOWNOACTIVATE);

        // Drain any early tasks (initial visibility / URL / size) before creating WebView2
        drain_tasks();

        if (init_d3d_and_dcomp(hw)) {
            init_webview2();
        }

        MSG msg = {};
        while (GetMessageW(&msg, nullptr, 0, 0) > 0) {
            TranslateMessage(&msg);
            DispatchMessageW(&msg);
        }

        // Clean teardown in reverse dependency order
        {
            std::lock_guard<std::mutex> lk(event_mtx_);
            pending_plex_requests_.clear();
            plex_visible_ = false;
            active_plex_revision_ = 0;
        }
        stop_wgc_capture();
        if (webview_) {
            if (nav_token_.value) webview_->remove_NavigationStarting(nav_token_);
            if (completed_token_.value) webview_->remove_NavigationCompleted(completed_token_);
            if (src_token_.value) webview_->remove_SourceChanged(src_token_);
            if (nw_token_.value) webview_->remove_NewWindowRequested(nw_token_);
            if (msg_token_.value) webview_->remove_WebMessageReceived(msg_token_);
            webview_->Release();
            webview_ = nullptr;
        }
        if (controller_) {
            controller_->Close();
            controller_->Release();
            controller_ = nullptr;
        }
        if (comp_ctrl_) {
            comp_ctrl_->put_RootVisualTarget(nullptr);
            comp_ctrl_->Release();
            comp_ctrl_ = nullptr;
        }
        if (env_) {
            env_->Release();
            env_ = nullptr;
        }
        if (dcomp_visual_) {
            dcomp_visual_->Release();
            dcomp_visual_ = nullptr;
        }
        if (dcomp_target_) {
            dcomp_target_->Release();
            dcomp_target_ = nullptr;
        }
        if (dcomp_device_) {
            dcomp_device_->Release();
            dcomp_device_ = nullptr;
        }
        if (winrt_d3d_device_) {
            winrt_d3d_device_->Release();
            winrt_d3d_device_ = nullptr;
        }
        if (d3d_ctx_) {
            d3d_ctx_->Release();
            d3d_ctx_ = nullptr;
        }
        if (d3d_device_) {
            d3d_device_->Release();
            d3d_device_ = nullptr;
        }
        if (webview_loader_mod_) {
            FreeLibrary(webview_loader_mod_);
            webview_loader_mod_ = nullptr;
        }
        hwnd_.store(nullptr);

        if (SUCCEEDED(ro_hr)) RoUninitialize();
        if (SUCCEEDED(ole_hr)) OleUninitialize();
    }

    std::atomic<bool> started_{false};
    std::atomic<bool> closing_{false};
    std::atomic<HWND> hwnd_{nullptr};
    std::thread thread_;

    std::mutex task_mtx_;
    std::deque<std::function<void()>> tasks_;

    int width_ = 1280;
    int height_ = 684;
    bool visible_ = false;
    std::string pending_url_;
    std::string current_url_;

    HMODULE webview_loader_mod_ = nullptr;
    ID3D11Device *d3d_device_ = nullptr;
    ID3D11DeviceContext *d3d_ctx_ = nullptr;
    IDCompositionDevice *dcomp_device_ = nullptr;
    IDCompositionTarget *dcomp_target_ = nullptr;
    IDCompositionVisual *dcomp_visual_ = nullptr;
    IWgcDirect3DDevice *winrt_d3d_device_ = nullptr;

    ICoreWebView2Environment *env_ = nullptr;
    ICoreWebView2CompositionController *comp_ctrl_ = nullptr;
    ICoreWebView2Controller *controller_ = nullptr;
    ICoreWebView2 *webview_ = nullptr;
    EventRegistrationToken nav_token_{};
    EventRegistrationToken completed_token_{};
    uint64_t active_plex_revision_ = 0; // STA only, zero until installed for this document.
    EventRegistrationToken src_token_{};
    EventRegistrationToken nw_token_{};
    EventRegistrationToken msg_token_{};

    std::mutex wgc_mtx_;
    std::atomic<bool> wgc_active_{false};
    IWgcCaptureItem *capture_item_ = nullptr;
    IWgcCaptureFramePool *frame_pool_ = nullptr;
    IWgcCaptureSession *capture_session_ = nullptr;
    EventRegistrationToken frame_arrived_token_{};
    int pool_w_ = 0;
    int pool_h_ = 0;
    ID3D11Texture2D *staging_tex_ = nullptr;
    int staging_w_ = 0;
    int staging_h_ = 0;
    std::vector<uint8_t> scratch_rgba_;

    mutable std::mutex frame_mtx_;
    std::vector<uint8_t> front_rgba_;
    int front_w_ = 0;
    int front_h_ = 0;
    std::atomic<int64_t> frame_seq_{0};

    std::mutex event_mtx_;
    std::deque<std::string> pending_urls_;
    std::deque<std::string> pending_video_links_;
    std::deque<std::string> pending_plex_requests_;
    std::wstring plex_hook_;
    uint64_t plex_revision_ = 0;
    bool plex_visible_ = false;
    std::string last_video_link_;
    ULONGLONG last_video_link_ms_ = 0;

    mutable std::mutex status_mtx_;
    std::string status_str_ = "idle";
};

} // namespace pw_webview
