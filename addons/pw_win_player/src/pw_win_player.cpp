// PWWinPlayer - Native Windows Godot 4.7 GDExtension backed by libmpv (GPU HW decode + DTS/TrueHD + PGS/ASS/SRT)
// Compiled with MinGW64 g++ against Godot's pure C GDExtension ABI (gdextension_interface.h).

#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <windows.h>
#include <objbase.h>
#include <wincodec.h>
#include <GL/gl.h>

#include <atomic>
#include <algorithm>
#include <cctype>
#include <cmath>
#include <chrono>
#include <condition_variable>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <mutex>
#include <sstream>
#include <string>
#include <thread>
#include <vector>

#include "include/gdextension_interface.h"
#include "include/mpv/client.h"
#include "include/mpv/render.h"
#include "include/mpv/render_gl.h"
#include "pw_win_webview.hpp"

// OpenGL constants/types not in legacy Win32 GL/gl.h
#ifndef GL_FRAMEBUFFER
#define GL_FRAMEBUFFER 0x8D40
#define GL_COLOR_ATTACHMENT0 0x8CE0
#define GL_FRAMEBUFFER_COMPLETE 0x8CD5
#define GL_CLAMP_TO_EDGE 0x812F
#endif
#ifndef GL_BGRA
#define GL_BGRA 0x80E1
#endif
#ifndef GL_PIXEL_PACK_BUFFER
#define GL_PIXEL_PACK_BUFFER 0x88EB
#define GL_STREAM_READ 0x88E1
#define GL_MAP_READ_BIT 0x0001
#endif
#ifndef GL_TEXTURE_TILING_EXT
#define GL_TEXTURE_TILING_EXT 0x9580
#define GL_DEDICATED_MEMORY_OBJECT_EXT 0x9581
#define GL_OPTIMAL_TILING_EXT 0x9584
#define GL_HANDLE_TYPE_OPAQUE_WIN32_EXT 0x9587
#endif

typedef ptrdiff_t GLintptr_t;
typedef ptrdiff_t GLsizeiptr_t;
typedef uint64_t GLuint64_t;
typedef void (APIENTRY *PFN_glGenFramebuffers)(GLsizei n, GLuint *framebuffers);
typedef void (APIENTRY *PFN_glBindFramebuffer)(GLenum target, GLuint framebuffer);
typedef void (APIENTRY *PFN_glFramebufferTexture2D)(GLenum target, GLenum attachment, GLenum textarget, GLuint texture, GLint level);
typedef void (APIENTRY *PFN_glDeleteFramebuffers)(GLsizei n, const GLuint *framebuffers);
typedef GLenum (APIENTRY *PFN_glCheckFramebufferStatus)(GLenum target);
typedef void (APIENTRY *PFN_glGenBuffers)(GLsizei n, GLuint *buffers);
typedef void (APIENTRY *PFN_glBindBuffer)(GLenum target, GLuint buffer);
typedef void (APIENTRY *PFN_glBufferData)(GLenum target, GLsizeiptr_t size, const void *data, GLenum usage);
typedef void *(APIENTRY *PFN_glMapBufferRange)(GLenum target, GLintptr_t offset, GLsizeiptr_t length, GLbitfield access);
typedef GLboolean (APIENTRY *PFN_glUnmapBuffer)(GLenum target);
typedef void (APIENTRY *PFN_glDeleteBuffers)(GLsizei n, const GLuint *buffers);
typedef void (APIENTRY *PFN_glCreateMemoryObjectsEXT)(GLsizei n, GLuint *memoryObjects);
typedef void (APIENTRY *PFN_glDeleteMemoryObjectsEXT)(GLsizei n, const GLuint *memoryObjects);
typedef void (APIENTRY *PFN_glMemoryObjectParameterivEXT)(GLuint memoryObject, GLenum pname, const GLint *params);
typedef void (APIENTRY *PFN_glImportMemoryWin32HandleEXT)(GLuint memory, GLuint64_t size, GLenum handleType, void *handle);
typedef void (APIENTRY *PFN_glTexStorageMem2DEXT)(GLenum target, GLsizei levels, GLenum internalFormat, GLsizei width, GLsizei height, GLuint memory, GLuint64_t offset);

// Minimal Vulkan 1.1 + VK_KHR_external_memory_win32 C ABI definitions (zero external SDK dependency)
namespace vkmin {
    using VkPhysicalDevice = void *;
    using VkDevice = void *;
    using VkImage = uint64_t;
    using VkDeviceMemory = uint64_t;
    using VkResult = int32_t;
    using PFN_vkVoidFunction = void (APIENTRY *)();

    static constexpr VkResult VK_SUCCESS = 0;
    static constexpr uint32_t VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO = 5;
    static constexpr uint32_t VK_STRUCTURE_TYPE_IMAGE_CREATE_INFO = 14;
    static constexpr uint32_t VK_STRUCTURE_TYPE_EXTERNAL_MEMORY_IMAGE_CREATE_INFO = 1000072001;
    static constexpr uint32_t VK_STRUCTURE_TYPE_EXPORT_MEMORY_ALLOCATE_INFO = 1000072002;
    static constexpr uint32_t VK_STRUCTURE_TYPE_MEMORY_GET_WIN32_HANDLE_INFO_KHR = 1000073003;
    static constexpr uint32_t VK_STRUCTURE_TYPE_MEMORY_DEDICATED_ALLOCATE_INFO = 1000127001;

    static constexpr uint32_t VK_IMAGE_CREATE_MUTABLE_FORMAT_BIT = 0x00000008;
    static constexpr uint32_t VK_IMAGE_TYPE_2D = 1;
    static constexpr uint32_t VK_FORMAT_R8G8B8A8_SRGB = 43;
    static constexpr uint32_t VK_SAMPLE_COUNT_1_BIT = 1;
    static constexpr uint32_t VK_IMAGE_TILING_OPTIMAL = 0;
    static constexpr uint32_t VK_IMAGE_USAGE_TRANSFER_SRC_BIT = 0x00000001;
    static constexpr uint32_t VK_IMAGE_USAGE_TRANSFER_DST_BIT = 0x00000002;
    static constexpr uint32_t VK_IMAGE_USAGE_SAMPLED_BIT = 0x00000004;
    static constexpr uint32_t VK_IMAGE_USAGE_COLOR_ATTACHMENT_BIT = 0x00000010;
    static constexpr uint32_t VK_SHARING_MODE_EXCLUSIVE = 0;
    static constexpr uint32_t VK_IMAGE_LAYOUT_UNDEFINED = 0;
    static constexpr uint32_t VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT = 0x00000001;
    static constexpr uint32_t VK_EXTERNAL_MEMORY_HANDLE_TYPE_OPAQUE_WIN32_BIT = 0x00000002;

    struct VkExtent3D { uint32_t width, height, depth; };
    struct VkExternalMemoryImageCreateInfo {
        uint32_t sType;
        const void *pNext;
        uint32_t handleTypes;
    };
    struct VkImageCreateInfo {
        uint32_t sType;
        const void *pNext;
        uint32_t flags;
        uint32_t imageType;
        uint32_t format;
        VkExtent3D extent;
        uint32_t mipLevels;
        uint32_t arrayLayers;
        uint32_t samples;
        uint32_t tiling;
        uint32_t usage;
        uint32_t sharingMode;
        uint32_t queueFamilyIndexCount;
        const uint32_t *pQueueFamilyIndices;
        uint32_t initialLayout;
    };
    struct VkMemoryRequirements {
        uint64_t size;
        uint64_t alignment;
        uint32_t memoryTypeBits;
    };
    struct VkMemoryDedicatedAllocateInfo {
        uint32_t sType;
        const void *pNext;
        VkImage image;
        uint64_t buffer;
    };
    struct VkExportMemoryAllocateInfo {
        uint32_t sType;
        const void *pNext;
        uint32_t handleTypes;
    };
    struct VkMemoryAllocateInfo {
        uint32_t sType;
        const void *pNext;
        uint64_t allocationSize;
        uint32_t memoryTypeIndex;
    };
    struct VkMemoryGetWin32HandleInfoKHR {
        uint32_t sType;
        const void *pNext;
        VkDeviceMemory memory;
        uint32_t handleType;
    };
    struct VkMemoryType { uint32_t propertyFlags; uint32_t heapIndex; };
    struct VkMemoryHeap { uint64_t size; uint32_t flags; };
    struct VkPhysicalDeviceMemoryProperties {
        uint32_t memoryTypeCount;
        VkMemoryType memoryTypes[32];
        uint32_t memoryHeapCount;
        VkMemoryHeap memoryHeaps[16];
    };

    using PFN_vkGetDeviceProcAddr = PFN_vkVoidFunction (APIENTRY *)(VkDevice, const char *);
    using PFN_vkGetPhysicalDeviceMemoryProperties = void (APIENTRY *)(VkPhysicalDevice, VkPhysicalDeviceMemoryProperties *);
    using PFN_vkCreateImage = VkResult (APIENTRY *)(VkDevice, const VkImageCreateInfo *, const void *, VkImage *);
    using PFN_vkDestroyImage = void (APIENTRY *)(VkDevice, VkImage, const void *);
    using PFN_vkGetImageMemoryRequirements = void (APIENTRY *)(VkDevice, VkImage, VkMemoryRequirements *);
    using PFN_vkAllocateMemory = VkResult (APIENTRY *)(VkDevice, const VkMemoryAllocateInfo *, const void *, VkDeviceMemory *);
    using PFN_vkFreeMemory = void (APIENTRY *)(VkDevice, VkDeviceMemory, const void *);
    using PFN_vkBindImageMemory = VkResult (APIENTRY *)(VkDevice, VkImage, VkDeviceMemory, uint64_t);
    using PFN_vkGetMemoryWin32HandleKHR = VkResult (APIENTRY *)(VkDevice, const VkMemoryGetWin32HandleInfoKHR *, HANDLE *);
    using PFN_vkDeviceWaitIdle = VkResult (APIENTRY *)(VkDevice);
}

struct VkSharedApi {
    HMODULE dll = nullptr;
    vkmin::VkPhysicalDevice phys = nullptr;
    vkmin::VkDevice dev = nullptr;
    vkmin::VkPhysicalDeviceMemoryProperties mem_props = {};
    vkmin::PFN_vkCreateImage create_image = nullptr;
    vkmin::PFN_vkDestroyImage destroy_image = nullptr;
    vkmin::PFN_vkGetImageMemoryRequirements get_img_mem_req = nullptr;
    vkmin::PFN_vkAllocateMemory alloc_mem = nullptr;
    vkmin::PFN_vkFreeMemory free_mem = nullptr;
    vkmin::PFN_vkBindImageMemory bind_img_mem = nullptr;
    vkmin::PFN_vkGetMemoryWin32HandleKHR get_win32_handle = nullptr;
    vkmin::PFN_vkDeviceWaitIdle device_wait_idle = nullptr;
    bool ok = false;

    bool init(uint64_t phys_ptr, uint64_t dev_ptr) {
        ok = false;
        if (!phys_ptr || !dev_ptr) return false;
        if (!dll) dll = LoadLibraryA("vulkan-1.dll");
        if (!dll) return false;
        auto get_dev_proc = reinterpret_cast<vkmin::PFN_vkGetDeviceProcAddr>(GetProcAddress(dll, "vkGetDeviceProcAddr"));
        auto get_mem_props = reinterpret_cast<vkmin::PFN_vkGetPhysicalDeviceMemoryProperties>(GetProcAddress(dll, "vkGetPhysicalDeviceMemoryProperties"));
        if (!get_dev_proc || !get_mem_props) return false;

        phys = reinterpret_cast<vkmin::VkPhysicalDevice>(static_cast<uintptr_t>(phys_ptr));
        dev = reinterpret_cast<vkmin::VkDevice>(static_cast<uintptr_t>(dev_ptr));
        get_mem_props(phys, &mem_props);

        auto dsym = [&](const char *n) { return get_dev_proc(dev, n); };
        create_image = reinterpret_cast<vkmin::PFN_vkCreateImage>(dsym("vkCreateImage"));
        destroy_image = reinterpret_cast<vkmin::PFN_vkDestroyImage>(dsym("vkDestroyImage"));
        get_img_mem_req = reinterpret_cast<vkmin::PFN_vkGetImageMemoryRequirements>(dsym("vkGetImageMemoryRequirements"));
        alloc_mem = reinterpret_cast<vkmin::PFN_vkAllocateMemory>(dsym("vkAllocateMemory"));
        free_mem = reinterpret_cast<vkmin::PFN_vkFreeMemory>(dsym("vkFreeMemory"));
        bind_img_mem = reinterpret_cast<vkmin::PFN_vkBindImageMemory>(dsym("vkBindImageMemory"));
        get_win32_handle = reinterpret_cast<vkmin::PFN_vkGetMemoryWin32HandleKHR>(dsym("vkGetMemoryWin32HandleKHR"));
        device_wait_idle = reinterpret_cast<vkmin::PFN_vkDeviceWaitIdle>(dsym("vkDeviceWaitIdle"));

        ok = (create_image && destroy_image && get_img_mem_req && alloc_mem && free_mem && bind_img_mem && get_win32_handle);
        return ok;
    }

    uint32_t find_device_local_type(uint32_t type_bits) const {
        for (uint32_t i = 0; i < mem_props.memoryTypeCount && i < 32; ++i) {
            if ((type_bits & (1u << i)) && (mem_props.memoryTypes[i].propertyFlags & vkmin::VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT)) {
                return i;
            }
        }
        return UINT32_MAX;
    }

    ~VkSharedApi() {
        if (dll) { FreeLibrary(dll); dll = nullptr; }
    }
};

// Dynamic libmpv function table
struct MpvApi {
    HMODULE dll = nullptr;
    mpv_handle *(*create)() = nullptr;
    int (*initialize)(mpv_handle *) = nullptr;
    void (*terminate_destroy)(mpv_handle *) = nullptr;
    int (*set_option_string)(mpv_handle *, const char *, const char *) = nullptr;
    int (*set_property_string)(mpv_handle *, const char *, const char *) = nullptr;
    int (*set_property)(mpv_handle *, const char *, mpv_format, void *) = nullptr;
    int (*get_property)(mpv_handle *, const char *, mpv_format, void *) = nullptr;
    char *(*get_property_string)(mpv_handle *, const char *) = nullptr;
    void (*free_mem)(void *) = nullptr;
    int (*command)(mpv_handle *, const char **) = nullptr;
    int (*observe_property)(mpv_handle *, uint64_t, const char *, mpv_format) = nullptr;
    mpv_event *(*wait_event)(mpv_handle *, double) = nullptr;
    void (*wakeup)(mpv_handle *) = nullptr;
    void (*free_node_contents)(mpv_node *) = nullptr;
    const char *(*error_string)(int) = nullptr;
    int (*render_context_create)(mpv_render_context **, mpv_handle *, mpv_render_param *) = nullptr;
    void (*render_context_free)(mpv_render_context *) = nullptr;
    void (*render_context_set_update_callback)(mpv_render_context *, mpv_render_update_fn, void *) = nullptr;
    uint64_t (*render_context_update)(mpv_render_context *) = nullptr;
    int (*render_context_render)(mpv_render_context *, mpv_render_param *) = nullptr;
    void (*render_context_report_swap)(mpv_render_context *) = nullptr;

    bool load(std::string &err_out) {
        if (dll) return true;
        // Locate libmpv-2.dll beside this extension DLL first
        HMODULE self_mod = nullptr;
        char mod_path[MAX_PATH] = {0};
        if (GetModuleHandleExA(
                GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
                reinterpret_cast<LPCSTR>(&MpvApi::dummy_anchor), &self_mod) &&
            GetModuleFileNameA(self_mod, mod_path, MAX_PATH) > 0) {
            std::string dir(mod_path);
            size_t slash = dir.find_last_of("\\/");
            if (slash != std::string::npos) {
                std::string candidate = dir.substr(0, slash + 1) + "libmpv-2.dll";
                dll = LoadLibraryA(candidate.c_str());
            }
        }
        if (!dll) dll = LoadLibraryA("libmpv-2.dll");
        if (!dll) {
            err_out = "Failed to load libmpv-2.dll (place it in addons/pw_win_player/bin/)";
            return false;
        }
        auto sym = [&](const char *name) -> FARPROC { return GetProcAddress(dll, name); };
        create = reinterpret_cast<decltype(create)>(sym("mpv_create"));
        initialize = reinterpret_cast<decltype(initialize)>(sym("mpv_initialize"));
        terminate_destroy = reinterpret_cast<decltype(terminate_destroy)>(sym("mpv_terminate_destroy"));
        set_option_string = reinterpret_cast<decltype(set_option_string)>(sym("mpv_set_option_string"));
        set_property_string = reinterpret_cast<decltype(set_property_string)>(sym("mpv_set_property_string"));
        set_property = reinterpret_cast<decltype(set_property)>(sym("mpv_set_property"));
        get_property = reinterpret_cast<decltype(get_property)>(sym("mpv_get_property"));
        get_property_string = reinterpret_cast<decltype(get_property_string)>(sym("mpv_get_property_string"));
        free_mem = reinterpret_cast<decltype(free_mem)>(sym("mpv_free"));
        command = reinterpret_cast<decltype(command)>(sym("mpv_command"));
        observe_property = reinterpret_cast<decltype(observe_property)>(sym("mpv_observe_property"));
        wait_event = reinterpret_cast<decltype(wait_event)>(sym("mpv_wait_event"));
        wakeup = reinterpret_cast<decltype(wakeup)>(sym("mpv_wakeup"));
        free_node_contents = reinterpret_cast<decltype(free_node_contents)>(sym("mpv_free_node_contents"));
        error_string = reinterpret_cast<decltype(error_string)>(sym("mpv_error_string"));
        render_context_create = reinterpret_cast<decltype(render_context_create)>(sym("mpv_render_context_create"));
        render_context_free = reinterpret_cast<decltype(render_context_free)>(sym("mpv_render_context_free"));
        render_context_set_update_callback = reinterpret_cast<decltype(render_context_set_update_callback)>(sym("mpv_render_context_set_update_callback"));
        render_context_update = reinterpret_cast<decltype(render_context_update)>(sym("mpv_render_context_update"));
        render_context_render = reinterpret_cast<decltype(render_context_render)>(sym("mpv_render_context_render"));
        render_context_report_swap = reinterpret_cast<decltype(render_context_report_swap)>(sym("mpv_render_context_report_swap"));

        if (!create || !initialize || !terminate_destroy || !command || !render_context_create || !render_context_render) {
            err_out = "libmpv-2.dll is missing required entry points";
            FreeLibrary(dll);
            dll = nullptr;
            return false;
        }
        return true;
    }

    static void dummy_anchor() {}
};

static MpvApi g_mpv;

// JSON helpers
static std::string json_escape(const std::string &s) {
    std::string out;
    out.reserve(s.size() + 8);
    for (unsigned char c : s) {
        switch (c) {
            case '"': out += "\\\""; break;
            case '\\': out += "\\\\"; break;
            case '\n': out += "\\n"; break;
            case '\r': out += "\\r"; break;
            case '\t': out += "\\t"; break;
            default:
                if (c < 0x20) {
                    char buf[8];
                    std::snprintf(buf, sizeof(buf), "\\u%04x", c);
                    out += buf;
                } else {
                    out += static_cast<char>(c);
                }
        }
    }
    return out;
}

static std::string to_upper_ascii(std::string s) {
    for (char &c : s) c = static_cast<char>(std::toupper(static_cast<unsigned char>(c)));
    return s;
}

static std::string format_codec_label(const std::string &raw) {
    std::string l = raw;
    for (char &c : l) c = static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
    if (l.empty()) return "";
    if (l == "hevc" || l == "h265") return "HEVC";
    if (l == "h264" || l == "avc") return "H.264";
    if (l == "av1") return "AV1";
    if (l == "vp9") return "VP9";
    if (l == "vp8") return "VP8";
    if (l == "aac") return "AAC";
    if (l == "ac3") return "AC-3";
    if (l == "eac3") return "E-AC-3";
    if (l == "dts") return "DTS";
    if (l == "truehd") return "TrueHD";
    if (l == "opus") return "Opus";
    if (l == "flac") return "FLAC";
    if (l == "mp3") return "MP3";
    if (l == "alac") return "ALAC";
    if (l == "hdmv_pgs_subtitle" || l == "pgssub") return "PGS";
    if (l == "dvd_subtitle" || l == "vobsub") return "VobSub";
    if (l == "subrip" || l == "srt") return "SRT";
    if (l == "ass" || l == "ssa") return "ASS";
    if (l == "webvtt" || l == "vtt") return "VTT";
    return to_upper_ascii(raw);
}

static std::string format_lang_label(const std::string &lang) {
    std::string l = lang;
    for (char &c : l) c = static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
    if (l.empty() || l == "und") return "";
    if (l == "en" || l == "eng") return "English";
    if (l == "zh" || l == "zho" || l == "chi" || l == "cmn" || l == "chs" || l == "cht") return "Chinese";
    if (l == "es" || l == "spa") return "Spanish";
    if (l == "ja" || l == "jpn") return "Japanese";
    if (l == "ko" || l == "kor") return "Korean";
    if (l == "fr" || l == "fre" || l == "fra") return "French";
    if (l == "de" || l == "ger" || l == "deu") return "German";
    if (l == "it" || l == "ita") return "Italian";
    if (l == "pt" || l == "por") return "Portuguese";
    if (l == "ru" || l == "rus") return "Russian";
    return to_upper_ascii(lang);
}

static std::string format_channel_label(int64_t ch) {
    switch (ch) {
        case 1: return "1.0";
        case 2: return "2.0";
        case 6: return "5.1";
        case 8: return "7.1";
        default: return ch > 0 ? (std::to_string(ch) + "ch") : "";
    }
}

static void *wgl_get_proc(void *ctx, const char *name) {
    HMODULE ogl = static_cast<HMODULE>(ctx);
    void *p = reinterpret_cast<void *>(wglGetProcAddress(name));
    if (!p || p == reinterpret_cast<void *>(0x1) || p == reinterpret_cast<void *>(0x2) ||
        p == reinterpret_cast<void *>(0x3) || p == reinterpret_cast<void *>(-1)) {
        if (ogl) p = reinterpret_cast<void *>(GetProcAddress(ogl, name));
    }
    return p;
}

class WinMpvPlayer {
public:
    static constexpr int MAX_PBO_DIM = 4096;
    static constexpr int MAX_ZEROCOPY_DIM = 8192; // Full 8K (4096x4096 / 3840x3840 per eye in VR180 SBS!)

    WinMpvPlayer() = default;
    ~WinMpvPlayer() { shutdown(); }

    bool configure_vulkan(uint64_t phys_ptr, uint64_t dev_ptr) {
        std::lock_guard<std::mutex> lk(vk_mtx_);
        return vk_.init(phys_ptr, dev_ptr);
    }

    bool is_zero_copy_active() {
        std::lock_guard<std::mutex> lk(frame_mtx_);
        return zc_mode_active_ && zc_gen_ > 0;
    }

    int64_t get_zc_generation() {
        std::lock_guard<std::mutex> lk(frame_mtx_);
        return zc_gen_;
    }

    uint64_t get_zc_vk_image(int64_t slot) {
        std::lock_guard<std::mutex> lk(frame_mtx_);
        if (slot < 0 || slot > 1) return 0;
        return zc_vk_imgs_[slot];
    }

    int64_t get_zc_active_slot() {
        std::lock_guard<std::mutex> lk(frame_mtx_);
        return zc_active_slot_;
    }

    void ack_zc_generation(int64_t gen) {
        std::lock_guard<std::mutex> lk(frame_mtx_);
        if (gen > zc_acked_gen_) zc_acked_gen_ = gen;
    }

    bool ensure_initialized() {
        std::lock_guard<std::mutex> lk(init_mtx_);
        if (initialized_) return true;
        std::string err;
        if (!g_mpv.load(err)) {
            set_error(err);
            return false;
        }
        mpv_ = g_mpv.create();
        if (!mpv_) {
            set_error("mpv_create() failed");
            return false;
        }
        g_mpv.set_option_string(mpv_, "vo", "libmpv");
        g_mpv.set_option_string(mpv_, "hwdec", "nvdec,d3d11va,dxva2,auto-safe,auto-copy");
        g_mpv.set_option_string(mpv_, "hwdec-codecs", "all");
        g_mpv.set_option_string(mpv_, "gpu-hwdec-interop", "auto");
        g_mpv.set_option_string(mpv_, "scale", "bilinear");
        g_mpv.set_option_string(mpv_, "dscale", "bilinear");
        g_mpv.set_option_string(mpv_, "cscale", "bilinear");
        g_mpv.set_option_string(mpv_, "dither", "no");
        g_mpv.set_option_string(mpv_, "correct-downscaling", "no");
        g_mpv.set_option_string(mpv_, "sigmoid-upscaling", "no");
        g_mpv.set_option_string(mpv_, "deband", "no");
        g_mpv.set_option_string(mpv_, "framedrop", "vo");
        g_mpv.set_option_string(mpv_, "vd-lavc-fast", "yes");
        g_mpv.set_option_string(mpv_, "vd-lavc-threads", "0");
        g_mpv.set_option_string(mpv_, "video-timing-offset", "0");
        g_mpv.set_option_string(mpv_, "keep-open", "yes");
        g_mpv.set_option_string(mpv_, "osd-level", "0");
        g_mpv.set_option_string(mpv_, "sub-auto", "no");
        g_mpv.set_option_string(mpv_, "volume", "100");
        g_mpv.set_option_string(mpv_, "cache", "yes");
        g_mpv.set_option_string(mpv_, "demuxer-max-bytes", "200MiB");
        g_mpv.set_option_string(mpv_, "demuxer-readahead-secs", "20");

        if (g_mpv.initialize(mpv_) < 0) {
            set_error("mpv_initialize() failed");
            g_mpv.terminate_destroy(mpv_);
            mpv_ = nullptr;
            return false;
        }

        // Observe key playback & track properties
        g_mpv.observe_property(mpv_, 1, "time-pos", MPV_FORMAT_DOUBLE);
        g_mpv.observe_property(mpv_, 2, "duration", MPV_FORMAT_DOUBLE);
        g_mpv.observe_property(mpv_, 3, "pause", MPV_FORMAT_FLAG);
        g_mpv.observe_property(mpv_, 4, "paused-for-cache", MPV_FORMAT_FLAG);
        g_mpv.observe_property(mpv_, 5, "eof-reached", MPV_FORMAT_FLAG);
        g_mpv.observe_property(mpv_, 6, "core-idle", MPV_FORMAT_FLAG);
        g_mpv.observe_property(mpv_, 7, "video-params/w", MPV_FORMAT_INT64);
        g_mpv.observe_property(mpv_, 8, "video-params/h", MPV_FORMAT_INT64);
        g_mpv.observe_property(mpv_, 9, "video-codec", MPV_FORMAT_STRING);
        g_mpv.observe_property(mpv_, 10, "audio-codec-name", MPV_FORMAT_STRING);
        g_mpv.observe_property(mpv_, 11, "track-list", MPV_FORMAT_NODE);
        g_mpv.observe_property(mpv_, 12, "sub-text", MPV_FORMAT_STRING);
        g_mpv.observe_property(mpv_, 13, "hwdec-current", MPV_FORMAT_STRING);

        shutting_down_ = false;
        render_ready_ = false;
        render_init_ok_ = false;

        render_thread_ = std::thread(&WinMpvPlayer::render_thread_main, this);
        {
            std::unique_lock<std::mutex> rlk(render_mtx_);
            render_cv_.wait(rlk, [&]() { return render_ready_.load(); });
        }
        if (!render_init_ok_) {
            shutting_down_ = true;
            render_cv_.notify_all();
            if (render_thread_.joinable()) render_thread_.join();
            g_mpv.terminate_destroy(mpv_);
            mpv_ = nullptr;
            return false;
        }

        event_thread_ = std::thread(&WinMpvPlayer::event_thread_main, this);
        initialized_ = true;
        return true;
    }

    void shutdown() {
        webview_.shutdown();
        std::lock_guard<std::mutex> lk(init_mtx_);
        if (!initialized_ && !mpv_) return;
        shutting_down_ = true;
        if (mpv_) g_mpv.wakeup(mpv_);
        render_cv_.notify_all();
        if (event_thread_.joinable()) event_thread_.join();
        if (render_thread_.joinable()) render_thread_.join();
        if (mpv_) {
            g_mpv.terminate_destroy(mpv_);
            mpv_ = nullptr;
        }
        initialized_ = false;
    }

    bool open_uri(const std::string &uri) {
        if (!ensure_initialized()) return false;
        if (uri.empty()) {
            set_error("Empty video path or URL");
            return false;
        }
        {
            std::lock_guard<std::mutex> lk(state_mtx_);
            playback_state_ = "buffering";
            pos_ms_ = 0;
            dur_ms_ = 0;
            video_w_ = 0;
            video_h_ = 0;
            video_codec_.clear();
            audio_codec_.clear();
            audio_tracks_json_ = "[]";
            sub_tracks_json_ = "[]";
            sub_text_.clear();
            active_sub_is_bitmap_ = false;
            has_loaded_ = true;
            waiting_for_file_ = true;
            is_playing_ = false;
        }
        int flag = 0;
        g_mpv.set_property(mpv_, "pause", MPV_FORMAT_FLAG, &flag);
        g_mpv.set_property_string(mpv_, "sub-visibility", "no");
        // URLs may contain credentials. Pass the full URI only to mpv; report errors by code.
        const char *cmd[] = {"loadfile", uri.c_str(), "replace", nullptr};
        int rc = g_mpv.command(mpv_, cmd);
        if (rc < 0) {
            set_error(std::string("mpv loadfile failed: ") + (g_mpv.error_string ? g_mpv.error_string(rc) : std::to_string(rc)));
            return false;
        }
        return true;
    }

    void close_video() {
        if (!mpv_) return;
        const char *cmd[] = {"stop", nullptr};
        g_mpv.command(mpv_, cmd);
        {
            std::lock_guard<std::mutex> lk(state_mtx_);
            has_loaded_ = false;
            waiting_for_file_ = false;
            is_playing_ = false;
            playback_state_ = "idle";
            pos_ms_ = 0;
            dur_ms_ = 0;
            video_w_ = 0;
            video_h_ = 0;
            video_codec_.clear();
            audio_codec_.clear();
            audio_tracks_json_ = "[]";
            sub_tracks_json_ = "[]";
            sub_text_.clear();
        }
        {
            std::lock_guard<std::mutex> flk(frame_mtx_);
            front_w_ = 0;
            front_h_ = 0;
            front_rgba_.clear();
            frame_seq_++;
        }
    }

    void play() {
        if (!mpv_) return;
        int flag = 0;
        g_mpv.set_property(mpv_, "pause", MPV_FORMAT_FLAG, &flag);
    }

    void pause() {
        if (!mpv_) return;
        int flag = 1;
        g_mpv.set_property(mpv_, "pause", MPV_FORMAT_FLAG, &flag);
    }

    void toggle_play_pause() {
        if (!mpv_) return;
        std::string st;
        bool playing = false;
        {
            std::lock_guard<std::mutex> lk(state_mtx_);
            st = playback_state_;
            playing = is_playing_;
        }
        if (st == "ended") {
            seek_to(0);
            play();
        } else if (playing) {
            pause();
        } else {
            play();
        }
    }

    void seek_to(int64_t pos_ms) {
        if (!mpv_) return;
        double sec = std::max<int64_t>(0, pos_ms) / 1000.0;
        char buf[64];
        std::snprintf(buf, sizeof(buf), "%.3f", sec);
        const char *cmd[] = {"seek", buf, "absolute", nullptr};
        g_mpv.command(mpv_, cmd);
        std::lock_guard<std::mutex> lk(state_mtx_);
        pos_ms_ = std::max<int64_t>(0, pos_ms);
    }

    void set_speed(double spd) {
        if (!mpv_) return;
        double s = std::clamp(spd, 0.25, 4.0);
        g_mpv.set_property(mpv_, "speed", MPV_FORMAT_DOUBLE, &s);
    }

    void set_looping(bool loop) {
        if (!mpv_) return;
        g_mpv.set_property_string(mpv_, "loop-file", loop ? "inf" : "no");
    }

    void set_volume(double vol) {
        if (!mpv_) return;
        double pct = std::clamp(vol, 0.0, 1.0) * 100.0;
        g_mpv.set_property(mpv_, "volume", MPV_FORMAT_DOUBLE, &pct);
    }

    void set_audio_delay_ms(int64_t delay_ms) {
        if (!mpv_) return;
        double sec = std::clamp<int64_t>(delay_ms, -1000, 1000) / 1000.0;
        g_mpv.set_property(mpv_, "audio-delay", MPV_FORMAT_DOUBLE, &sec);
    }

    void select_audio_track(int64_t track_id) {
        if (!mpv_ || track_id <= 0) return;
        g_mpv.set_property(mpv_, "aid", MPV_FORMAT_INT64, &track_id);
    }

    void select_sub_track(int64_t track_id) {
        if (!mpv_) return;
        if (track_id <= 0) {
            g_mpv.set_property_string(mpv_, "sid", "no");
            g_mpv.set_property_string(mpv_, "sub-visibility", "no");
            std::lock_guard<std::mutex> lk(state_mtx_);
            sub_text_.clear();
            active_sub_is_bitmap_ = false;
            return;
        }
        g_mpv.set_property(mpv_, "sid", MPV_FORMAT_INT64, &track_id);
        bool is_bmp = false;
        {
            std::lock_guard<std::mutex> lk(state_mtx_);
            for (const auto &st : sub_tracks_) {
                if (st.id == track_id) {
                    is_bmp = st.is_bitmap;
                    break;
                }
            }
            active_sub_is_bitmap_ = is_bmp;
        }
        // Bitmap subs (PGS/VobSub) render directly via libmpv onto the video frame;
        // text subs stay hidden in mpv and display cleanly on Godot's 3D SubtitleLabel3D.
        g_mpv.set_property_string(mpv_, "sub-visibility", is_bmp ? "yes" : "no");
    }

    void set_bitmap_sub_visible(bool visible) {
        if (!mpv_) return;
        bool show = false;
        {
            std::lock_guard<std::mutex> lk(state_mtx_);
            show = visible && active_sub_is_bitmap_;
        }
        g_mpv.set_property_string(mpv_, "sub-visibility", show ? "yes" : "no");
    }

    // Accessors
    int64_t get_position_ms() { std::lock_guard<std::mutex> lk(state_mtx_); return pos_ms_; }
    int64_t get_duration_ms() { std::lock_guard<std::mutex> lk(state_mtx_); return dur_ms_; }
    bool is_playing() { std::lock_guard<std::mutex> lk(state_mtx_); return is_playing_; }
    std::string get_playback_state() { std::lock_guard<std::mutex> lk(state_mtx_); return playback_state_; }
    int64_t get_video_width() { std::lock_guard<std::mutex> lk(state_mtx_); return video_w_; }
    int64_t get_video_height() { std::lock_guard<std::mutex> lk(state_mtx_); return video_h_; }
    std::string get_video_codec() { std::lock_guard<std::mutex> lk(state_mtx_); return video_codec_; }
    std::string get_audio_codec() { std::lock_guard<std::mutex> lk(state_mtx_); return audio_codec_; }
    std::string get_audio_tracks_json() { std::lock_guard<std::mutex> lk(state_mtx_); return audio_tracks_json_; }
    std::string get_sub_tracks_json() { std::lock_guard<std::mutex> lk(state_mtx_); return sub_tracks_json_; }
    std::string get_sub_text() { std::lock_guard<std::mutex> lk(state_mtx_); return active_sub_is_bitmap_ ? std::string() : sub_text_; }
    std::string get_hwdec_current() { std::lock_guard<std::mutex> lk(state_mtx_); return hwdec_current_; }
    std::string get_perf_stats() {
        std::lock_guard<std::mutex> lk(frame_mtx_);
        char buf[192];
        std::snprintf(buf, sizeof(buf), "hwdec=%s zc=%d pbo=%d res=%lldx%lld render_ms=%.2f map_ms=%.2f",
                      hwdec_current_.c_str(), zc_mode_active_ ? 1 : 0, using_pbo_ ? 1 : 0,
                      static_cast<long long>(front_w_), static_cast<long long>(front_h_),
                      last_render_ms_, last_map_ms_);
        return std::string(buf);
    }

    std::string pop_error() {
        std::lock_guard<std::mutex> lk(state_mtx_);
        std::string e = last_error_;
        last_error_.clear();
        return e;
    }

    int64_t get_frame_seq() {
        std::lock_guard<std::mutex> lk(frame_mtx_);
        return frame_seq_;
    }

    int64_t get_frame_width() {
        std::lock_guard<std::mutex> lk(frame_mtx_);
        return front_w_;
    }

    int64_t get_frame_height() {
        std::lock_guard<std::mutex> lk(frame_mtx_);
        return front_h_;
    }

    // Locks front_rgba_ and copies directly into caller-provided buffer (no temporary vector allocation)
    template <typename Fn>
    bool with_front_frame(Fn &&fn) {
        std::lock_guard<std::mutex> lk(frame_mtx_);
        if (front_rgba_.empty() || front_w_ <= 0 || front_h_ <= 0) return false;
        fn(front_rgba_.data(), front_rgba_.size(), front_w_, front_h_);
        return true;
    }

    bool copy_frame_rgba(std::vector<uint8_t> &out) {
        std::lock_guard<std::mutex> lk(frame_mtx_);
        if (front_rgba_.empty() || front_w_ <= 0 || front_h_ <= 0) return false;
        out = front_rgba_;
        return true;
    }

private:
    struct SubTrackMeta {
        int64_t id = 0;
        bool is_bitmap = false;
    };

    void set_error(const std::string &e) {
        std::lock_guard<std::mutex> lk(state_mtx_);
        last_error_ = e;
    }

    static void on_mpv_render_update(void *ctx) {
        auto *self = static_cast<WinMpvPlayer *>(ctx);
        self->need_render_ = true;
        self->render_cv_.notify_one();
    }

    void render_thread_main() {
        HMODULE ogl = LoadLibraryA("opengl32.dll");
        HWND hwnd = CreateWindowExA(0, "STATIC", "PWWinMpvGL", WS_POPUP, 0, 0, 16, 16, nullptr, nullptr, GetModuleHandleA(nullptr), nullptr);
        HDC hdc = hwnd ? GetDC(hwnd) : nullptr;
        HGLRC hglrc = nullptr;

        auto cleanup_gl = [&]() {
            if (render_ctx_) {
                g_mpv.render_context_set_update_callback(render_ctx_, nullptr, nullptr);
                g_mpv.render_context_free(render_ctx_);
                render_ctx_ = nullptr;
            }
            if (hglrc) {
                wglMakeCurrent(nullptr, nullptr);
                wglDeleteContext(hglrc);
            }
            if (hdc && hwnd) ReleaseDC(hwnd, hdc);
            if (hwnd) DestroyWindow(hwnd);
            if (ogl) FreeLibrary(ogl);
        };

        if (!hdc) {
            set_error("Failed to create offscreen Win32 DC for libmpv");
            render_init_ok_ = false;
            render_ready_ = true;
            render_cv_.notify_all();
            cleanup_gl();
            return;
        }

        PIXELFORMATDESCRIPTOR pfd = {};
        pfd.nSize = sizeof(pfd);
        pfd.nVersion = 1;
        pfd.dwFlags = PFD_DRAW_TO_WINDOW | PFD_SUPPORT_OPENGL | PFD_DOUBLEBUFFER;
        pfd.iPixelType = PFD_TYPE_RGBA;
        pfd.cColorBits = 32;
        int pf = ChoosePixelFormat(hdc, &pfd);
        if (pf == 0 || !SetPixelFormat(hdc, pf, &pfd)) {
            set_error("SetPixelFormat failed for libmpv WGL context");
            render_init_ok_ = false;
            render_ready_ = true;
            render_cv_.notify_all();
            cleanup_gl();
            return;
        }

        hglrc = wglCreateContext(hdc);
        if (!hglrc || !wglMakeCurrent(hdc, hglrc)) {
            set_error("wglCreateContext/MakeCurrent failed");
            render_init_ok_ = false;
            render_ready_ = true;
            render_cv_.notify_all();
            cleanup_gl();
            return;
        }

        auto glGenFramebuffers_fn = reinterpret_cast<PFN_glGenFramebuffers>(wgl_get_proc(ogl, "glGenFramebuffers"));
        auto glBindFramebuffer_fn = reinterpret_cast<PFN_glBindFramebuffer>(wgl_get_proc(ogl, "glBindFramebuffer"));
        auto glFramebufferTexture2D_fn = reinterpret_cast<PFN_glFramebufferTexture2D>(wgl_get_proc(ogl, "glFramebufferTexture2D"));
        auto glDeleteFramebuffers_fn = reinterpret_cast<PFN_glDeleteFramebuffers>(wgl_get_proc(ogl, "glDeleteFramebuffers"));
        auto glCheckFramebufferStatus_fn = reinterpret_cast<PFN_glCheckFramebufferStatus>(wgl_get_proc(ogl, "glCheckFramebufferStatus"));
        auto glGenBuffers_fn = reinterpret_cast<PFN_glGenBuffers>(wgl_get_proc(ogl, "glGenBuffers"));
        auto glBindBuffer_fn = reinterpret_cast<PFN_glBindBuffer>(wgl_get_proc(ogl, "glBindBuffer"));
        auto glBufferData_fn = reinterpret_cast<PFN_glBufferData>(wgl_get_proc(ogl, "glBufferData"));
        auto glMapBufferRange_fn = reinterpret_cast<PFN_glMapBufferRange>(wgl_get_proc(ogl, "glMapBufferRange"));
        auto glUnmapBuffer_fn = reinterpret_cast<PFN_glUnmapBuffer>(wgl_get_proc(ogl, "glUnmapBuffer"));
        auto glDeleteBuffers_fn = reinterpret_cast<PFN_glDeleteBuffers>(wgl_get_proc(ogl, "glDeleteBuffers"));
        auto glCreateMemoryObjectsEXT_fn = reinterpret_cast<PFN_glCreateMemoryObjectsEXT>(wgl_get_proc(ogl, "glCreateMemoryObjectsEXT"));
        auto glDeleteMemoryObjectsEXT_fn = reinterpret_cast<PFN_glDeleteMemoryObjectsEXT>(wgl_get_proc(ogl, "glDeleteMemoryObjectsEXT"));
        auto glMemoryObjectParameterivEXT_fn = reinterpret_cast<PFN_glMemoryObjectParameterivEXT>(wgl_get_proc(ogl, "glMemoryObjectParameterivEXT"));
        auto glImportMemoryWin32HandleEXT_fn = reinterpret_cast<PFN_glImportMemoryWin32HandleEXT>(wgl_get_proc(ogl, "glImportMemoryWin32HandleEXT"));
        auto glTexStorageMem2DEXT_fn = reinterpret_cast<PFN_glTexStorageMem2DEXT>(wgl_get_proc(ogl, "glTexStorageMem2DEXT"));
        bool has_pbo = (glGenBuffers_fn && glBindBuffer_fn && glBufferData_fn && glMapBufferRange_fn && glUnmapBuffer_fn && glDeleteBuffers_fn);
        bool has_gl_ext_mem = (glCreateMemoryObjectsEXT_fn && glDeleteMemoryObjectsEXT_fn && glMemoryObjectParameterivEXT_fn && glImportMemoryWin32HandleEXT_fn && glTexStorageMem2DEXT_fn);
        using_pbo_ = has_pbo;

        if (!glGenFramebuffers_fn || !glBindFramebuffer_fn || !glFramebufferTexture2D_fn || !glDeleteFramebuffers_fn) {
            set_error("OpenGL FBO extensions unavailable");
            render_init_ok_ = false;
            render_ready_ = true;
            render_cv_.notify_all();
            cleanup_gl();
            return;
        }

        mpv_opengl_init_params gl_init = {};
        gl_init.get_proc_address = wgl_get_proc;
        gl_init.get_proc_address_ctx = ogl;

        mpv_render_param params[] = {
            {MPV_RENDER_PARAM_API_TYPE, const_cast<char *>(MPV_RENDER_API_TYPE_OPENGL)},
            {MPV_RENDER_PARAM_OPENGL_INIT_PARAMS, &gl_init},
            {MPV_RENDER_PARAM_INVALID, nullptr}
        };

        int rc = g_mpv.render_context_create(&render_ctx_, mpv_, params);
        if (rc < 0 || !render_ctx_) {
            set_error(std::string("mpv_render_context_create failed: ") + (g_mpv.error_string ? g_mpv.error_string(rc) : std::to_string(rc)));
            render_init_ok_ = false;
            render_ready_ = true;
            render_cv_.notify_all();
            cleanup_gl();
            return;
        }

        g_mpv.render_context_set_update_callback(render_ctx_, &WinMpvPlayer::on_mpv_render_update, this);

        render_init_ok_ = true;
        render_ready_ = true;
        render_cv_.notify_all();

        struct ZcSet {
            int64_t gen = 0;
            int w = 0;
            int h = 0;
            uint64_t vk_img[2] = {0, 0};
            uint64_t vk_mem[2] = {0, 0};
            GLuint gl_mem[2] = {0, 0};
            GLuint gl_tex[2] = {0, 0};
            GLuint gl_fbo[2] = {0, 0};
            std::chrono::steady_clock::time_point retired_at;
        };

        auto destroy_zc_set = [&](ZcSet &s) {
            for (int i = 0; i < 2; ++i) {
                if (s.gl_fbo[i]) { glDeleteFramebuffers_fn(1, &s.gl_fbo[i]); s.gl_fbo[i] = 0; }
                if (s.gl_tex[i]) { glDeleteTextures(1, &s.gl_tex[i]); s.gl_tex[i] = 0; }
                if (s.gl_mem[i] && glDeleteMemoryObjectsEXT_fn) { glDeleteMemoryObjectsEXT_fn(1, &s.gl_mem[i]); s.gl_mem[i] = 0; }
            }
            std::lock_guard<std::mutex> vlk(vk_mtx_);
            if (vk_.ok) {
                for (int i = 0; i < 2; ++i) {
                    if (s.vk_img[i]) { vk_.destroy_image(vk_.dev, s.vk_img[i], nullptr); s.vk_img[i] = 0; }
                    if (s.vk_mem[i]) { vk_.free_mem(vk_.dev, s.vk_mem[i], nullptr); s.vk_mem[i] = 0; }
                }
            }
            s.w = s.h = 0;
            s.gen = 0;
        };

        auto create_zc_set = [&](int w, int h, int64_t new_gen, ZcSet &out) -> bool {
            out = ZcSet{};
            out.gen = new_gen;
            out.w = w;
            out.h = h;
            for (int i = 0; i < 2; ++i) {
                HANDLE h_mem = nullptr;
                uint64_t alloc_size = 0;
                {
                    std::lock_guard<std::mutex> vlk(vk_mtx_);
                    if (!vk_.ok) { destroy_zc_set(out); return false; }
                    vkmin::VkExternalMemoryImageCreateInfo ext_ci = {};
                    ext_ci.sType = vkmin::VK_STRUCTURE_TYPE_EXTERNAL_MEMORY_IMAGE_CREATE_INFO;
                    ext_ci.handleTypes = vkmin::VK_EXTERNAL_MEMORY_HANDLE_TYPE_OPAQUE_WIN32_BIT;

                    vkmin::VkImageCreateInfo ici = {};
                    ici.sType = vkmin::VK_STRUCTURE_TYPE_IMAGE_CREATE_INFO;
                    ici.pNext = &ext_ci;
                    ici.flags = vkmin::VK_IMAGE_CREATE_MUTABLE_FORMAT_BIT;
                    ici.imageType = vkmin::VK_IMAGE_TYPE_2D;
                    ici.format = vkmin::VK_FORMAT_R8G8B8A8_SRGB;
                    ici.extent = { static_cast<uint32_t>(w), static_cast<uint32_t>(h), 1u };
                    ici.mipLevels = 1;
                    ici.arrayLayers = 1;
                    ici.samples = vkmin::VK_SAMPLE_COUNT_1_BIT;
                    ici.tiling = vkmin::VK_IMAGE_TILING_OPTIMAL;
                    ici.usage = vkmin::VK_IMAGE_USAGE_SAMPLED_BIT | vkmin::VK_IMAGE_USAGE_COLOR_ATTACHMENT_BIT |
                                vkmin::VK_IMAGE_USAGE_TRANSFER_DST_BIT | vkmin::VK_IMAGE_USAGE_TRANSFER_SRC_BIT;
                    ici.sharingMode = vkmin::VK_SHARING_MODE_EXCLUSIVE;
                    ici.initialLayout = vkmin::VK_IMAGE_LAYOUT_UNDEFINED;

                    if (vk_.create_image(vk_.dev, &ici, nullptr, &out.vk_img[i]) != vkmin::VK_SUCCESS) {
                        destroy_zc_set(out);
                        return false;
                    }
                    vkmin::VkMemoryRequirements req = {};
                    vk_.get_img_mem_req(vk_.dev, out.vk_img[i], &req);
                    uint32_t mtype = vk_.find_device_local_type(req.memoryTypeBits);
                    if (mtype == UINT32_MAX) {
                        destroy_zc_set(out);
                        return false;
                    }
                    vkmin::VkMemoryDedicatedAllocateInfo ded_ai = {};
                    ded_ai.sType = vkmin::VK_STRUCTURE_TYPE_MEMORY_DEDICATED_ALLOCATE_INFO;
                    ded_ai.image = out.vk_img[i];

                    vkmin::VkExportMemoryAllocateInfo exp_ai = {};
                    exp_ai.sType = vkmin::VK_STRUCTURE_TYPE_EXPORT_MEMORY_ALLOCATE_INFO;
                    exp_ai.pNext = &ded_ai;
                    exp_ai.handleTypes = vkmin::VK_EXTERNAL_MEMORY_HANDLE_TYPE_OPAQUE_WIN32_BIT;

                    vkmin::VkMemoryAllocateInfo mai = {};
                    mai.sType = vkmin::VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO;
                    mai.pNext = &exp_ai;
                    mai.allocationSize = req.size;
                    mai.memoryTypeIndex = mtype;
                    if (vk_.alloc_mem(vk_.dev, &mai, nullptr, &out.vk_mem[i]) != vkmin::VK_SUCCESS) {
                        destroy_zc_set(out);
                        return false;
                    }
                    if (vk_.bind_img_mem(vk_.dev, out.vk_img[i], out.vk_mem[i], 0) != vkmin::VK_SUCCESS) {
                        destroy_zc_set(out);
                        return false;
                    }
                    vkmin::VkMemoryGetWin32HandleInfoKHR ghi = {};
                    ghi.sType = vkmin::VK_STRUCTURE_TYPE_MEMORY_GET_WIN32_HANDLE_INFO_KHR;
                    ghi.memory = out.vk_mem[i];
                    ghi.handleType = vkmin::VK_EXTERNAL_MEMORY_HANDLE_TYPE_OPAQUE_WIN32_BIT;
                    if (vk_.get_win32_handle(vk_.dev, &ghi, &h_mem) != vkmin::VK_SUCCESS || !h_mem) {
                        destroy_zc_set(out);
                        return false;
                    }
                    alloc_size = req.size;
                }

                // Clear prior GL errors, then import shared VRAM handle into OpenGL
                while (glGetError() != GL_NO_ERROR) {}
                glCreateMemoryObjectsEXT_fn(1, &out.gl_mem[i]);
                GLint dedicated = GL_TRUE;
                glMemoryObjectParameterivEXT_fn(out.gl_mem[i], GL_DEDICATED_MEMORY_OBJECT_EXT, &dedicated);
                glImportMemoryWin32HandleEXT_fn(out.gl_mem[i], alloc_size, GL_HANDLE_TYPE_OPAQUE_WIN32_EXT, h_mem);
                if (glGetError() != GL_NO_ERROR) {
                    CloseHandle(h_mem);
                    destroy_zc_set(out);
                    return false;
                }

                glGenTextures(1, &out.gl_tex[i]);
                glBindTexture(GL_TEXTURE_2D, out.gl_tex[i]);
                glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_TILING_EXT, GL_OPTIMAL_TILING_EXT);
                glTexStorageMem2DEXT_fn(GL_TEXTURE_2D, 1, GL_RGBA8, w, h, out.gl_mem[i], 0);
                glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
                glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
                glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
                glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
                glBindTexture(GL_TEXTURE_2D, 0);
                GLenum tex_err = glGetError();
                // Wait for NVIDIA's threaded GL driver to finish importing before closing the NT handle.
                glFinish();
                CloseHandle(h_mem);
                h_mem = nullptr;
                if (tex_err != GL_NO_ERROR) {
                    destroy_zc_set(out);
                    return false;
                }

                glGenFramebuffers_fn(1, &out.gl_fbo[i]);
                glBindFramebuffer_fn(GL_FRAMEBUFFER, out.gl_fbo[i]);
                glFramebufferTexture2D_fn(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, out.gl_tex[i], 0);
                bool fbo_ok = !glCheckFramebufferStatus_fn || (glCheckFramebufferStatus_fn(GL_FRAMEBUFFER) == GL_FRAMEBUFFER_COMPLETE);
                glBindFramebuffer_fn(GL_FRAMEBUFFER, 0);
                if (!fbo_ok) {
                    destroy_zc_set(out);
                    return false;
                }
            }
            return true;
        };

        ZcSet cur_zc;
        std::vector<ZcSet> retired_zc;
        int zc_write = 0;
        int64_t next_zc_gen = 1;
        bool zc_failed = false;

        auto prune_retired_zc = [&]() {
            int64_t acked = 0;
            {
                std::lock_guard<std::mutex> flk(frame_mtx_);
                acked = zc_acked_gen_;
            }
            auto now = std::chrono::steady_clock::now();
            for (size_t i = retired_zc.size(); i > 0; --i) {
                auto &s = retired_zc[i - 1];
                auto age_ms = std::chrono::duration_cast<std::chrono::milliseconds>(now - s.retired_at).count();
                if (acked > s.gen && age_ms >= 400) {
                    destroy_zc_set(s);
                    retired_zc.erase(retired_zc.begin() + static_cast<ptrdiff_t>(i - 1));
                }
            }
        };

        GLuint fbo = 0;
        GLuint tex = 0;
        GLuint pbos[2] = {0, 0};
        int pbo_write = 0;
        int pbo_pending_idx = 0;
        bool pbo_has_pending = false;
        int fbo_w = 0;
        int fbo_h = 0;
        std::vector<uint8_t> back_rgba;

        auto ensure_fbo = [&](int w, int h) -> bool {
            if (w <= 0 || h <= 0) return false;
            if (w == fbo_w && h == fbo_h && fbo != 0 && tex != 0) return true;
            if (tex) { glDeleteTextures(1, &tex); tex = 0; }
            if (fbo) { glDeleteFramebuffers_fn(1, &fbo); fbo = 0; }
            if (has_pbo && (pbos[0] || pbos[1])) {
                glDeleteBuffers_fn(2, pbos);
                pbos[0] = pbos[1] = 0;
            }
            pbo_has_pending = false;
            pbo_write = 0;

            glGenTextures(1, &tex);
            glBindTexture(GL_TEXTURE_2D, tex);
            glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
            glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
            glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
            glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
            glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, w, h, 0, GL_BGRA, GL_UNSIGNED_BYTE, nullptr);
            glBindTexture(GL_TEXTURE_2D, 0);

            glGenFramebuffers_fn(1, &fbo);
            glBindFramebuffer_fn(GL_FRAMEBUFFER, fbo);
            glFramebufferTexture2D_fn(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, tex, 0);
            bool ok = !glCheckFramebufferStatus_fn || (glCheckFramebufferStatus_fn(GL_FRAMEBUFFER) == GL_FRAMEBUFFER_COMPLETE);
            glBindFramebuffer_fn(GL_FRAMEBUFFER, 0);
            if (!ok) return false;

            size_t byte_size = static_cast<size_t>(w) * static_cast<size_t>(h) * 4;
            if (has_pbo) {
                glGenBuffers_fn(2, pbos);
                for (int i = 0; i < 2; ++i) {
                    glBindBuffer_fn(GL_PIXEL_PACK_BUFFER, pbos[i]);
                    glBufferData_fn(GL_PIXEL_PACK_BUFFER, static_cast<GLsizeiptr_t>(byte_size), nullptr, GL_STREAM_READ);
                }
                glBindBuffer_fn(GL_PIXEL_PACK_BUFFER, 0);
            }
            fbo_w = w;
            fbo_h = h;
            back_rgba.resize(byte_size);
            return true;
        };

        auto publish_pbo = [&](int idx) {
            if (!has_pbo || pbos[idx] == 0 || fbo_w <= 0 || fbo_h <= 0) return;
            size_t byte_size = static_cast<size_t>(fbo_w) * static_cast<size_t>(fbo_h) * 4;
            auto tm0 = std::chrono::steady_clock::now();
            glBindBuffer_fn(GL_PIXEL_PACK_BUFFER, pbos[idx]);
            void *ptr = glMapBufferRange_fn(GL_PIXEL_PACK_BUFFER, 0, static_cast<GLsizeiptr_t>(byte_size), GL_MAP_READ_BIT);
            if (ptr) {
                if (back_rgba.size() != byte_size) back_rgba.resize(byte_size);
                std::memcpy(back_rgba.data(), ptr, byte_size);
                glUnmapBuffer_fn(GL_PIXEL_PACK_BUFFER);
                glBindBuffer_fn(GL_PIXEL_PACK_BUFFER, 0);
                auto tm1 = std::chrono::steady_clock::now();
                double map_ms = std::chrono::duration<double, std::milli>(tm1 - tm0).count();

                std::lock_guard<std::mutex> flk(frame_mtx_);
                front_w_ = fbo_w;
                front_h_ = fbo_h;
                front_rgba_.swap(back_rgba);
                if (back_rgba.size() != byte_size) back_rgba.resize(byte_size);
                zc_mode_active_ = false;
                last_map_ms_ = map_ms;
                frame_seq_++;
            } else {
                glBindBuffer_fn(GL_PIXEL_PACK_BUFFER, 0);
            }
        };

        while (!shutting_down_) {
            prune_retired_zc();
            bool woke_by_timeout = false;
            {
                std::unique_lock<std::mutex> rlk(render_mtx_);
                if (pbo_has_pending) {
                    bool signaled = render_cv_.wait_for(rlk, std::chrono::milliseconds(25), [&]() {
                        return shutting_down_.load() || need_render_.load();
                    });
                    if (shutting_down_) break;
                    if (!signaled) {
                        woke_by_timeout = true;
                    } else {
                        need_render_ = false;
                    }
                } else {
                    render_cv_.wait(rlk, [&]() { return shutting_down_.load() || need_render_.load(); });
                    if (shutting_down_) break;
                    need_render_ = false;
                }
            }
            if (woke_by_timeout) {
                if (pbo_has_pending) {
                    publish_pbo(pbo_pending_idx);
                    pbo_has_pending = false;
                }
                continue;
            }

            uint64_t flags = g_mpv.render_context_update(render_ctx_);
            if (!(flags & MPV_RENDER_UPDATE_FRAME)) continue;

            int vw = 0, vh = 0;
            {
                std::lock_guard<std::mutex> lk(state_mtx_);
                vw = static_cast<int>(video_w_);
                vh = static_cast<int>(video_h_);
            }
            if (vw <= 0 || vh <= 0) {
                int64_t tw = 0, th = 0;
                if (g_mpv.get_property(mpv_, "video-params/w", MPV_FORMAT_INT64, &tw) >= 0) vw = static_cast<int>(tw);
                if (g_mpv.get_property(mpv_, "video-params/h", MPV_FORMAT_INT64, &th) >= 0) vh = static_cast<int>(th);
            }
            if (vw <= 0 || vh <= 0) continue;

            bool vk_ready = false;
            {
                std::lock_guard<std::mutex> vlk(vk_mtx_);
                vk_ready = vk_.ok;
            }
            bool want_zc = has_gl_ext_mem && vk_ready && !zc_failed;

            int cap_dim = want_zc ? MAX_ZEROCOPY_DIM : MAX_PBO_DIM;
            int tw = vw;
            int th = vh;
            int max_side = std::max(tw, th);
            if (max_side > cap_dim) {
                double sc = static_cast<double>(cap_dim) / static_cast<double>(max_side);
                tw = std::max(2, (static_cast<int>(std::round(tw * sc)) / 2) * 2);
                th = std::max(2, (static_cast<int>(std::round(th * sc)) / 2) * 2);
            }

            if (want_zc) {
                if (cur_zc.w != tw || cur_zc.h != th || cur_zc.gl_fbo[0] == 0) {
                    ZcSet next_set;
                    if (create_zc_set(tw, th, next_zc_gen, next_set)) {
                        next_zc_gen++;
                        if (cur_zc.gen > 0) {
                            cur_zc.retired_at = std::chrono::steady_clock::now();
                            retired_zc.push_back(cur_zc);
                        }
                        cur_zc = next_set;
                        zc_write = 0;
                        pbo_has_pending = false;
                    } else {
                        zc_failed = true;
                        want_zc = false;
                    }
                }
            }

            if (want_zc) {
                mpv_opengl_fbo mpv_fbo = {};
                mpv_fbo.fbo = static_cast<int>(cur_zc.gl_fbo[zc_write]);
                mpv_fbo.w = tw;
                mpv_fbo.h = th;
                mpv_fbo.internal_format = GL_RGBA8;
                // flip_y = 0 puts top of video at GL row 0 = VRAM offset 0 = Vulkan v=0 (top of image).
                int flip_y = 0;
                mpv_render_param rparams[] = {
                    {MPV_RENDER_PARAM_OPENGL_FBO, &mpv_fbo},
                    {MPV_RENDER_PARAM_FLIP_Y, &flip_y},
                    {MPV_RENDER_PARAM_INVALID, nullptr}
                };
                auto tr0 = std::chrono::steady_clock::now();
                if (g_mpv.render_context_render(render_ctx_, rparams) >= 0) {
                    glFinish(); // Ensure GL writes flush to shared VRAM before Vulkan samples this slot
                    auto tr1 = std::chrono::steady_clock::now();
                    double rend_ms = std::chrono::duration<double, std::milli>(tr1 - tr0).count();
                    if (g_mpv.render_context_report_swap) g_mpv.render_context_report_swap(render_ctx_);

                    {
                        std::lock_guard<std::mutex> flk(frame_mtx_);
                        front_w_ = tw;
                        front_h_ = th;
                        zc_gen_ = cur_zc.gen;
                        zc_vk_imgs_[0] = cur_zc.vk_img[0];
                        zc_vk_imgs_[1] = cur_zc.vk_img[1];
                        zc_active_slot_ = zc_write;
                        zc_mode_active_ = true;
                        last_render_ms_ = rend_ms;
                        last_map_ms_ = 0.0;
                        frame_seq_++;
                    }
                    zc_write = 1 - zc_write;
                }
                continue;
            }

            // Fallback PBO path (e.g. non-XR desktop preview without VK_KHR_external_memory_win32)
            tw = vw;
            th = vh;
            max_side = std::max(tw, th);
            if (max_side > MAX_PBO_DIM) {
                double sc = static_cast<double>(MAX_PBO_DIM) / static_cast<double>(max_side);
                tw = std::max(2, (static_cast<int>(std::round(tw * sc)) / 2) * 2);
                th = std::max(2, (static_cast<int>(std::round(th * sc)) / 2) * 2);
            }
            if (!ensure_fbo(tw, th)) continue;

            mpv_opengl_fbo mpv_fbo = {};
            mpv_fbo.fbo = static_cast<int>(fbo);
            mpv_fbo.w = tw;
            mpv_fbo.h = th;
            mpv_fbo.internal_format = GL_RGBA8;
            int flip_y = 0;
            mpv_render_param rparams[] = {
                {MPV_RENDER_PARAM_OPENGL_FBO, &mpv_fbo},
                {MPV_RENDER_PARAM_FLIP_Y, &flip_y},
                {MPV_RENDER_PARAM_INVALID, nullptr}
            };
            auto tr0 = std::chrono::steady_clock::now();
            if (g_mpv.render_context_render(render_ctx_, rparams) >= 0) {
                auto tr1 = std::chrono::steady_clock::now();
                double rend_ms = std::chrono::duration<double, std::milli>(tr1 - tr0).count();
                {
                    std::lock_guard<std::mutex> flk(frame_mtx_);
                    last_render_ms_ = rend_ms;
                }
                if (has_pbo) {
                    glBindFramebuffer_fn(GL_FRAMEBUFFER, fbo);
                    glPixelStorei(GL_PACK_ALIGNMENT, 1);
                    glBindBuffer_fn(GL_PIXEL_PACK_BUFFER, pbos[pbo_write]);
                    glReadPixels(0, 0, tw, th, GL_BGRA, GL_UNSIGNED_BYTE, nullptr);
                    glBindBuffer_fn(GL_PIXEL_PACK_BUFFER, 0);
                    glBindFramebuffer_fn(GL_FRAMEBUFFER, 0);
                    if (g_mpv.render_context_report_swap) g_mpv.render_context_report_swap(render_ctx_);

                    if (pbo_has_pending) {
                        publish_pbo(pbo_pending_idx);
                    }
                    pbo_pending_idx = pbo_write;
                    pbo_has_pending = true;
                    pbo_write = 1 - pbo_write;
                } else {
                    glBindFramebuffer_fn(GL_FRAMEBUFFER, fbo);
                    glPixelStorei(GL_PACK_ALIGNMENT, 1);
                    glReadPixels(0, 0, tw, th, GL_BGRA, GL_UNSIGNED_BYTE, back_rgba.data());
                    glBindFramebuffer_fn(GL_FRAMEBUFFER, 0);
                    if (g_mpv.render_context_report_swap) g_mpv.render_context_report_swap(render_ctx_);

                    std::lock_guard<std::mutex> flk(frame_mtx_);
                    front_w_ = tw;
                    front_h_ = th;
                    front_rgba_.swap(back_rgba);
                    if (back_rgba.size() != static_cast<size_t>(tw) * static_cast<size_t>(th) * 4) {
                        back_rgba.resize(static_cast<size_t>(tw) * static_cast<size_t>(th) * 4);
                    }
                    zc_mode_active_ = false;
                    frame_seq_++;
                }
            }
        }

        if (cur_zc.gen > 0 || !retired_zc.empty()) {
            std::lock_guard<std::mutex> vlk(vk_mtx_);
            if (vk_.ok && vk_.device_wait_idle) vk_.device_wait_idle(vk_.dev);
        }
        if (cur_zc.gen > 0) destroy_zc_set(cur_zc);
        for (auto &s : retired_zc) destroy_zc_set(s);
        retired_zc.clear();
        if (has_pbo && (pbos[0] || pbos[1])) glDeleteBuffers_fn(2, pbos);
        if (tex) glDeleteTextures(1, &tex);
        if (fbo) glDeleteFramebuffers_fn(1, &fbo);
        cleanup_gl();
    }

    void update_playback_state_locked() {
        if (!has_loaded_) {
            playback_state_ = "idle";
            is_playing_ = false;
        } else if (waiting_for_file_) {
            // Pause/cache notifications can arrive before loadfile succeeds.
            // Don't commit a pending WebView handoff or seek until FILE_LOADED.
            playback_state_ = "buffering";
            is_playing_ = false;
        } else if (eof_reached_) {
            playback_state_ = "ended";
            is_playing_ = false;
        } else if (buffering_) {
            playback_state_ = "buffering";
            is_playing_ = false;
        } else {
            playback_state_ = "ready";
            is_playing_ = !paused_ && !core_idle_;
        }
    }

    void parse_track_list(const mpv_node *node) {
        if (!node || node->format != MPV_FORMAT_NODE_ARRAY || !node->u.list) return;
        std::ostringstream aud_js;
        std::ostringstream sub_js;
        aud_js << "[";
        sub_js << "[";
        int aud_count = 0;
        int sub_count = 0;
        std::vector<SubTrackMeta> sub_metas;
        bool active_is_bmp = false;
        bool has_selected_sub = false;

        for (int i = 0; i < node->u.list->num; ++i) {
            const mpv_node &item = node->u.list->values[i];
            if (item.format != MPV_FORMAT_NODE_MAP || !item.u.list) continue;
            std::string type, lang, title, codec;
            int64_t id = 0, ch = 0;
            bool selected = false;

            for (int j = 0; j < item.u.list->num; ++j) {
                const char *k = item.u.list->keys[j];
                const mpv_node &v = item.u.list->values[j];
                if (!k) continue;
                if (std::strcmp(k, "type") == 0 && v.format == MPV_FORMAT_STRING && v.u.string) type = v.u.string;
                else if (std::strcmp(k, "lang") == 0 && v.format == MPV_FORMAT_STRING && v.u.string) lang = v.u.string;
                else if (std::strcmp(k, "title") == 0 && v.format == MPV_FORMAT_STRING && v.u.string) title = v.u.string;
                else if (std::strcmp(k, "codec") == 0 && v.format == MPV_FORMAT_STRING && v.u.string) codec = v.u.string;
                else if (std::strcmp(k, "id") == 0 && v.format == MPV_FORMAT_INT64) id = v.u.int64;
                else if (std::strcmp(k, "demux-channel-count") == 0 && v.format == MPV_FORMAT_INT64) ch = v.u.int64;
                else if (std::strcmp(k, "selected") == 0 && v.format == MPV_FORMAT_FLAG) selected = (v.u.flag != 0);
            }

            if (type == "audio") {
                if (aud_count > 0) aud_js << ",";
                std::string lang_disp = format_lang_label(lang);
                std::string codec_disp = format_codec_label(codec);
                std::string ch_disp = format_channel_label(ch);
                std::string lbl = !lang_disp.empty() ? lang_disp : ("Track " + std::to_string(aud_count + 1));
                if (!codec_disp.empty()) lbl += " \xE2\x80\xA2 " + codec_disp;
                if (!ch_disp.empty()) lbl += " \xE2\x80\xA2 " + ch_disp;
                aud_js << "{\"group_idx\":0,\"track_idx\":" << id
                       << ",\"label\":\"" << json_escape(lbl) << "\""
                       << ",\"language\":\"" << json_escape(lang) << "\""
                       << ",\"selected\":" << (selected ? "true" : "false") << "}";
                aud_count++;
            } else if (type == "sub") {
                if (sub_count > 0) sub_js << ",";
                std::string codec_disp = format_codec_label(codec);
                bool is_bmp = (codec_disp == "PGS" || codec_disp == "VobSub" ||
                               codec.find("pgs") != std::string::npos || codec.find("dvd_sub") != std::string::npos);
                sub_metas.push_back({id, is_bmp});
                if (selected) {
                    has_selected_sub = true;
                    active_is_bmp = is_bmp;
                }
                std::string lang_disp = format_lang_label(lang);
                std::string lbl = !title.empty() ? title : (!lang_disp.empty() ? lang_disp : ("Track " + std::to_string(sub_count + 1)));
                if (!lang_disp.empty() && !title.empty() && title.find(lang_disp) == std::string::npos) {
                    lbl = lang_disp + " - " + title;
                }
                if (!codec_disp.empty()) lbl += " [" + codec_disp + "]";
                sub_js << "{\"group_idx\":0,\"track_idx\":" << id
                       << ",\"label\":\"" << json_escape(lbl) << "\""
                       << ",\"language\":\"" << json_escape(lang) << "\""
                       << ",\"selected\":" << (selected ? "true" : "false") << "}";
                sub_count++;
            }
        }
        aud_js << "]";
        sub_js << "]";

        {
            std::lock_guard<std::mutex> lk(state_mtx_);
            audio_tracks_json_ = aud_js.str();
            sub_tracks_json_ = sub_js.str();
            sub_tracks_ = std::move(sub_metas);
            active_sub_is_bitmap_ = has_selected_sub && active_is_bmp;
        }
        g_mpv.set_property_string(mpv_, "sub-visibility", (has_selected_sub && active_is_bmp) ? "yes" : "no");
    }

    void event_thread_main() {
        while (!shutting_down_) {
            mpv_event *ev = g_mpv.wait_event(mpv_, 0.25);
            if (!ev || ev->event_id == MPV_EVENT_NONE) continue;
            if (ev->event_id == MPV_EVENT_SHUTDOWN) break;

            if (ev->event_id == MPV_EVENT_FILE_LOADED) {
                std::lock_guard<std::mutex> lk(state_mtx_);
                waiting_for_file_ = false;
                eof_reached_ = false;
                buffering_ = false;
                update_playback_state_locked();
            } else if (ev->event_id == MPV_EVENT_END_FILE) {
                auto *ef = static_cast<mpv_event_end_file *>(ev->data);
                if (ef && ef->reason == MPV_END_FILE_REASON_ERROR) {
                    set_error(std::string("Playback error: ") + (g_mpv.error_string ? g_mpv.error_string(ef->error) : std::to_string(ef->error)));
                }
            } else if (ev->event_id == MPV_EVENT_PROPERTY_CHANGE) {
                auto *prop = static_cast<mpv_event_property *>(ev->data);
                if (!prop) continue;
                switch (ev->reply_userdata) {
                    case 1: // time-pos
                        if (prop->format == MPV_FORMAT_DOUBLE && prop->data) {
                            std::lock_guard<std::mutex> lk(state_mtx_);
                            pos_ms_ = static_cast<int64_t>(std::max(0.0, *static_cast<double *>(prop->data)) * 1000.0);
                        }
                        break;
                    case 2: // duration
                        if (prop->format == MPV_FORMAT_DOUBLE && prop->data) {
                            std::lock_guard<std::mutex> lk(state_mtx_);
                            dur_ms_ = static_cast<int64_t>(std::max(0.0, *static_cast<double *>(prop->data)) * 1000.0);
                        }
                        break;
                    case 3: // pause
                        if (prop->format == MPV_FORMAT_FLAG && prop->data) {
                            std::lock_guard<std::mutex> lk(state_mtx_);
                            paused_ = (*static_cast<int *>(prop->data) != 0);
                            update_playback_state_locked();
                        }
                        break;
                    case 4: // paused-for-cache
                        if (prop->format == MPV_FORMAT_FLAG && prop->data) {
                            std::lock_guard<std::mutex> lk(state_mtx_);
                            buffering_ = (*static_cast<int *>(prop->data) != 0);
                            update_playback_state_locked();
                        }
                        break;
                    case 5: // eof-reached
                        if (prop->format == MPV_FORMAT_FLAG && prop->data) {
                            std::lock_guard<std::mutex> lk(state_mtx_);
                            eof_reached_ = (*static_cast<int *>(prop->data) != 0);
                            update_playback_state_locked();
                        }
                        break;
                    case 6: // core-idle
                        if (prop->format == MPV_FORMAT_FLAG && prop->data) {
                            std::lock_guard<std::mutex> lk(state_mtx_);
                            core_idle_ = (*static_cast<int *>(prop->data) != 0);
                            update_playback_state_locked();
                        }
                        break;
                    case 7: // video-params/w
                        if (prop->format == MPV_FORMAT_INT64 && prop->data) {
                            std::lock_guard<std::mutex> lk(state_mtx_);
                            video_w_ = *static_cast<int64_t *>(prop->data);
                        }
                        break;
                    case 8: // video-params/h
                        if (prop->format == MPV_FORMAT_INT64 && prop->data) {
                            std::lock_guard<std::mutex> lk(state_mtx_);
                            video_h_ = *static_cast<int64_t *>(prop->data);
                        }
                        break;
                    case 9: // video-codec
                        if (prop->format == MPV_FORMAT_STRING && prop->data) {
                            const char *s = *static_cast<char **>(prop->data);
                            std::string raw = s ? s : "";
                            // mpv video-codec often starts with codec name like "hevc (High Efficiency Video Coding)"
                            size_t sp = raw.find(' ');
                            if (sp != std::string::npos) raw = raw.substr(0, sp);
                            std::lock_guard<std::mutex> lk(state_mtx_);
                            video_codec_ = format_codec_label(raw);
                        }
                        break;
                    case 10: // audio-codec-name
                        if (prop->format == MPV_FORMAT_STRING && prop->data) {
                            const char *s = *static_cast<char **>(prop->data);
                            std::lock_guard<std::mutex> lk(state_mtx_);
                            audio_codec_ = format_codec_label(s ? s : "");
                        }
                        break;
                    case 11: // track-list
                        if (prop->format == MPV_FORMAT_NODE && prop->data) {
                            parse_track_list(static_cast<mpv_node *>(prop->data));
                        }
                        break;
                    case 12: // sub-text
                        if (prop->format == MPV_FORMAT_STRING && prop->data) {
                            const char *s = *static_cast<char **>(prop->data);
                            std::lock_guard<std::mutex> lk(state_mtx_);
                            sub_text_ = s ? s : "";
                        } else if (prop->format == MPV_FORMAT_NONE) {
                            std::lock_guard<std::mutex> lk(state_mtx_);
                            sub_text_.clear();
                        }
                        break;
                    case 13: // hwdec-current
                        if (prop->format == MPV_FORMAT_STRING && prop->data) {
                            const char *s = *static_cast<char **>(prop->data);
                            std::lock_guard<std::mutex> lk(state_mtx_);
                            hwdec_current_ = s ? s : "none";
                        } else if (prop->format == MPV_FORMAT_NONE) {
                            std::lock_guard<std::mutex> lk(state_mtx_);
                            hwdec_current_ = "none";
                        }
                        break;
                }
            }
        }
    }

    std::mutex init_mtx_;
    bool initialized_ = false;
    mpv_handle *mpv_ = nullptr;
    mpv_render_context *render_ctx_ = nullptr;

    std::atomic<bool> shutting_down_{false};
    std::atomic<bool> need_render_{false};
    std::atomic<bool> render_ready_{false};
    std::atomic<bool> render_init_ok_{false};
    std::mutex render_mtx_;
    std::condition_variable render_cv_;
    std::thread render_thread_;
    std::thread event_thread_;

    std::mutex state_mtx_;
    bool has_loaded_ = false;
    bool waiting_for_file_ = false;
    bool paused_ = false;
    bool buffering_ = false;
    bool eof_reached_ = false;
    bool core_idle_ = true;
    bool is_playing_ = false;
    std::string playback_state_ = "idle";
    int64_t pos_ms_ = 0;
    int64_t dur_ms_ = 0;
    int64_t video_w_ = 0;
    int64_t video_h_ = 0;
    std::string video_codec_;
    std::string audio_codec_;
    std::string audio_tracks_json_ = "[]";
    std::string sub_tracks_json_ = "[]";
    std::vector<SubTrackMeta> sub_tracks_;
    bool active_sub_is_bitmap_ = false;
    std::string sub_text_;
    std::string hwdec_current_ = "none";
    std::string last_error_;

    std::mutex vk_mtx_;
    VkSharedApi vk_;

    std::mutex frame_mtx_;
    int64_t frame_seq_ = 0;
    int64_t front_w_ = 0;
    int64_t front_h_ = 0;
    std::vector<uint8_t> front_rgba_;
    bool using_pbo_ = false;
    bool zc_mode_active_ = false;
    int64_t zc_gen_ = 0;
    int64_t zc_acked_gen_ = 0;
    uint64_t zc_vk_imgs_[2] = {0, 0};
    int64_t zc_active_slot_ = 0;
    double last_render_ms_ = 0.0;
    double last_map_ms_ = 0.0;

public:
    // Persistent pre-allocated Godot PackedByteArray owned by this instance (zero per-frame VirtualAlloc!)
    alignas(16) uint8_t cached_pba_[64] = {0};
    size_t cached_pba_size_ = 0;
    bool cached_pba_init_ = false;

    pw_webview::WinWebView webview_;
    alignas(16) uint8_t wv_cached_pba_[64] = {0};
    size_t wv_cached_pba_size_ = 0;
    bool wv_cached_pba_init_ = false;
    std::vector<uint8_t> wv_tmp_rgba_;
};

// --- Godot 4.7 C GDExtension Glue ---

struct GdApi {
    GDExtensionClassLibraryPtr library = nullptr;
    GDExtensionInterfaceClassdbRegisterExtensionClass4 register_class4 = nullptr;
    GDExtensionInterfaceClassdbRegisterExtensionClassMethod register_method = nullptr;
    GDExtensionInterfaceClassdbConstructObject2 construct_object2 = nullptr;
    GDExtensionInterfaceObjectSetInstance object_set_instance = nullptr;
    GDExtensionInterfaceStringNameNewWithLatin1Chars sn_new = nullptr;
    GDExtensionInterfaceStringNewWithUtf8CharsAndLen str_new_utf8 = nullptr;
    GDExtensionInterfaceStringToUtf8Chars str_to_utf8 = nullptr;
    GDExtensionInterfaceGetVariantFromTypeConstructor from_type = nullptr;
    GDExtensionInterfaceGetVariantToTypeConstructor to_type = nullptr;
    GDExtensionInterfaceVariantGetPtrConstructor get_ptr_ctor = nullptr;
    GDExtensionInterfaceVariantGetPtrDestructor get_ptr_dtor = nullptr;
    GDExtensionInterfaceVariantDestroy variant_destroy = nullptr;
    GDExtensionInterfaceVariantCall variant_call = nullptr;
    GDExtensionInterfacePackedByteArrayOperatorIndex pba_index = nullptr;

    GDExtensionVariantFromTypeConstructorFunc v_from_bool = nullptr;
    GDExtensionVariantFromTypeConstructorFunc v_from_int = nullptr;
    GDExtensionVariantFromTypeConstructorFunc v_from_float = nullptr;
    GDExtensionVariantFromTypeConstructorFunc v_from_string = nullptr;
    GDExtensionVariantFromTypeConstructorFunc v_from_pba = nullptr;

    GDExtensionTypeFromVariantConstructorFunc v_to_bool = nullptr;
    GDExtensionTypeFromVariantConstructorFunc v_to_int = nullptr;
    GDExtensionTypeFromVariantConstructorFunc v_to_float = nullptr;
    GDExtensionTypeFromVariantConstructorFunc v_to_string = nullptr;
    GDExtensionTypeFromVariantConstructorFunc v_to_pba = nullptr;

    GDExtensionPtrConstructor pba_ctor = nullptr;
    GDExtensionPtrDestructor str_dtor = nullptr;
    GDExtensionPtrDestructor sn_dtor = nullptr;
    GDExtensionPtrDestructor pba_dtor = nullptr;
};

static GdApi g_gd;

struct OpaqueBox {
    alignas(16) uint8_t data[64] = {0};
};

static void make_sn(OpaqueBox &sn, const char *txt) {
    g_gd.sn_new(sn.data, txt, 0);
}

static void free_sn(OpaqueBox &sn) {
    if (g_gd.sn_dtor) g_gd.sn_dtor(sn.data);
}

static std::string gd_var_to_string(GDExtensionConstVariantPtr v) {
    OpaqueBox s;
    g_gd.v_to_string(s.data, const_cast<GDExtensionVariantPtr>(v));
    GDExtensionInt len = g_gd.str_to_utf8(s.data, nullptr, 0);
    std::string out;
    if (len > 0) {
        out.resize(static_cast<size_t>(len));
        g_gd.str_to_utf8(s.data, out.data(), len);
    }
    if (g_gd.str_dtor) g_gd.str_dtor(s.data);
    return out;
}

static int64_t gd_var_to_int(GDExtensionConstVariantPtr v) {
    int64_t val = 0;
    g_gd.v_to_int(&val, const_cast<GDExtensionVariantPtr>(v));
    return val;
}

static double gd_var_to_float(GDExtensionConstVariantPtr v) {
    double val = 0.0;
    g_gd.v_to_float(&val, const_cast<GDExtensionVariantPtr>(v));
    return val;
}

static bool gd_var_to_bool(GDExtensionConstVariantPtr v) {
    GDExtensionBool val = 0;
    g_gd.v_to_bool(&val, const_cast<GDExtensionVariantPtr>(v));
    return val != 0;
}

static void gd_ret_bool(GDExtensionVariantPtr r, bool v) {
    GDExtensionBool b = v ? 1 : 0;
    g_gd.v_from_bool(r, &b);
}

static void gd_ret_int(GDExtensionVariantPtr r, int64_t v) {
    g_gd.v_from_int(r, &v);
}

static void gd_ret_string(GDExtensionVariantPtr r, const std::string &s) {
    OpaqueBox gs;
    g_gd.str_new_utf8(gs.data, s.c_str(), static_cast<GDExtensionInt>(s.size()));
    g_gd.v_from_string(r, gs.data);
    if (g_gd.str_dtor) g_gd.str_dtor(gs.data);
}

static bool fill_cached_pba(WinMpvPlayer *self) {
    bool ok = false;
    self->with_front_frame([&](const uint8_t *src, size_t sz, int64_t, int64_t) {
        if (!self->cached_pba_init_) {
            g_gd.pba_ctor(self->cached_pba_, nullptr);
            self->cached_pba_init_ = true;
            self->cached_pba_size_ = 0;
        }
        if (self->cached_pba_size_ != sz) {
            OpaqueBox var_pba;
            g_gd.v_from_pba(var_pba.data, self->cached_pba_);
            if (g_gd.pba_dtor) g_gd.pba_dtor(self->cached_pba_);

            OpaqueBox var_len;
            int64_t len64 = static_cast<int64_t>(sz);
            g_gd.v_from_int(var_len.data, &len64);

            OpaqueBox sn_resize;
            make_sn(sn_resize, "resize");
            OpaqueBox var_ret;
            GDExtensionConstVariantPtr args[1] = {var_len.data};
            GDExtensionCallError cerr = {};
            g_gd.variant_call(var_pba.data, sn_resize.data, args, 1, var_ret.data, &cerr);
            g_gd.variant_destroy(var_ret.data);
            g_gd.variant_destroy(var_len.data);
            free_sn(sn_resize);

            std::memset(self->cached_pba_, 0, sizeof(self->cached_pba_));
            g_gd.v_to_pba(self->cached_pba_, var_pba.data);
            g_gd.variant_destroy(var_pba.data);
            self->cached_pba_size_ = sz;
        }
        uint8_t *dst = g_gd.pba_index(self->cached_pba_, 0);
        if (dst) {
            std::memcpy(dst, src, sz);
            ok = true;
        }
    });
    return ok;
}

static bool upload_cached_pba_to_rd(WinMpvPlayer *self, GDExtensionConstVariantPtr rd_var, GDExtensionConstVariantPtr rid_var) {
    if (!fill_cached_pba(self)) return false;
    OpaqueBox var_layer;
    int64_t layer0 = 0;
    g_gd.v_from_int(var_layer.data, &layer0);

    OpaqueBox var_pba;
    g_gd.v_from_pba(var_pba.data, self->cached_pba_);

    OpaqueBox sn_update;
    make_sn(sn_update, "texture_update");
    OpaqueBox var_ret;
    GDExtensionConstVariantPtr args[3] = {rid_var, var_layer.data, var_pba.data};
    GDExtensionCallError cerr = {};
    g_gd.variant_call(const_cast<GDExtensionVariantPtr>(rd_var), sn_update.data, args, 3, var_ret.data, &cerr);
    int64_t err_code = (cerr.error == GDEXTENSION_CALL_OK) ? gd_var_to_int(var_ret.data) : -1;
    g_gd.variant_destroy(var_ret.data);
    g_gd.variant_destroy(var_pba.data);
    g_gd.variant_destroy(var_layer.data);
    free_sn(sn_update);
    return (cerr.error == GDEXTENSION_CALL_OK && err_code == 0);
}

static std::mutex g_wic_err_mtx;
static std::string g_wic_last_err;

static void set_wic_last_err(const std::string &msg) {
    std::lock_guard<std::mutex> lk(g_wic_err_mtx);
    g_wic_last_err = msg;
}

static std::string get_wic_last_err() {
    std::lock_guard<std::mutex> lk(g_wic_err_mtx);
    return g_wic_last_err;
}

static void gd_ret_pba_from_vec(GDExtensionVariantPtr r, const uint8_t *data, size_t sz) {
    OpaqueBox pba;
    g_gd.pba_ctor(pba.data, nullptr);
    if (data && sz > 0) {
        OpaqueBox var_pba;
        g_gd.v_from_pba(var_pba.data, pba.data);
        if (g_gd.pba_dtor) g_gd.pba_dtor(pba.data);

        OpaqueBox var_len;
        int64_t len64 = static_cast<int64_t>(sz);
        g_gd.v_from_int(var_len.data, &len64);

        OpaqueBox sn_resize;
        make_sn(sn_resize, "resize");
        OpaqueBox var_ret;
        GDExtensionConstVariantPtr args[1] = {var_len.data};
        GDExtensionCallError cerr = {};
        g_gd.variant_call(var_pba.data, sn_resize.data, args, 1, var_ret.data, &cerr);
        g_gd.variant_destroy(var_ret.data);
        g_gd.variant_destroy(var_len.data);
        free_sn(sn_resize);

        std::memset(pba.data, 0, sizeof(pba.data));
        g_gd.v_to_pba(pba.data, var_pba.data);
        g_gd.variant_destroy(var_pba.data);

        uint8_t *dst = g_gd.pba_index(pba.data, 0);
        if (dst) {
            std::memcpy(dst, data, sz);
        }
    }
    g_gd.v_from_pba(r, pba.data);
    if (g_gd.pba_dtor) g_gd.pba_dtor(pba.data);
}

static void gd_decode_wic_image(GDExtensionVariantPtr r, GDExtensionConstVariantPtr bytes_var, int64_t max_dim) {
    set_wic_last_err("");
    // Query input PackedByteArray size
    OpaqueBox sn_size, var_sz;
    make_sn(sn_size, "size");
    GDExtensionCallError cerr = {};
    g_gd.variant_call(const_cast<GDExtensionVariantPtr>(bytes_var), sn_size.data, nullptr, 0, var_sz.data, &cerr);
    int64_t in_sz = (cerr.error == GDEXTENSION_CALL_OK) ? gd_var_to_int(var_sz.data) : 0;
    g_gd.variant_destroy(var_sz.data);
    free_sn(sn_size);
    if (in_sz <= 0) {
        set_wic_last_err("Empty image buffer");
        gd_ret_pba_from_vec(r, nullptr, 0);
        return;
    }

    OpaqueBox in_pba;
    std::memset(in_pba.data, 0, sizeof(in_pba.data));
    g_gd.v_to_pba(in_pba.data, const_cast<GDExtensionVariantPtr>(bytes_var));
    uint8_t *in_ptr = g_gd.pba_index(in_pba.data, 0);
    if (!in_ptr) {
        if (g_gd.pba_dtor) g_gd.pba_dtor(in_pba.data);
        set_wic_last_err("Failed to read input bytes");
        gd_ret_pba_from_vec(r, nullptr, 0);
        return;
    }

    HGLOBAL hmem = GlobalAlloc(GMEM_MOVEABLE, static_cast<SIZE_T>(in_sz));
    if (!hmem) {
        if (g_gd.pba_dtor) g_gd.pba_dtor(in_pba.data);
        set_wic_last_err("Out of memory allocating WIC stream");
        gd_ret_pba_from_vec(r, nullptr, 0);
        return;
    }
    void *locked = GlobalLock(hmem);
    if (locked) {
        std::memcpy(locked, in_ptr, static_cast<size_t>(in_sz));
        GlobalUnlock(hmem);
    }
    if (g_gd.pba_dtor) g_gd.pba_dtor(in_pba.data);

    HRESULT co_hr = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
    bool need_uninit = (co_hr == S_OK || co_hr == S_FALSE);

    IStream *stream = nullptr;
    IWICImagingFactory *factory = nullptr;
    IWICBitmapDecoder *decoder = nullptr;
    IWICBitmapFrameDecode *frame = nullptr;
    IWICBitmapScaler *scaler = nullptr;
    IWICFormatConverter *converter = nullptr;
    std::vector<uint8_t> out_buf;

    HRESULT hr = CreateStreamOnHGlobal(hmem, TRUE, &stream);
    if (FAILED(hr)) {
        GlobalFree(hmem);
        set_wic_last_err("Failed to create WIC memory stream");
    } else {
        hr = CoCreateInstance(CLSID_WICImagingFactory, nullptr, CLSCTX_INPROC_SERVER, IID_IWICImagingFactory, reinterpret_cast<void **>(&factory));
        if (SUCCEEDED(hr) && factory) {
            hr = factory->CreateDecoderFromStream(stream, nullptr, WICDecodeMetadataCacheOnDemand, &decoder);
            if (FAILED(hr)) {
                if (hr == static_cast<HRESULT>(0x88982F50)) {
                    set_wic_last_err("HEIC codec not found on Windows. Install 'HEIF Image Extensions' from Microsoft Store.");
                } else {
                    char msg[128];
                    std::snprintf(msg, sizeof(msg), "WIC cannot decode image (hr=0x%08lX)", static_cast<unsigned long>(hr));
                    set_wic_last_err(msg);
                }
            }
        } else {
            set_wic_last_err("Failed to initialize Windows Imaging Component (WIC)");
        }
    }

    if (SUCCEEDED(hr) && decoder) {
        hr = decoder->GetFrame(0, &frame);
        if (FAILED(hr)) set_wic_last_err("WIC GetFrame(0) failed");
    }

    UINT w = 0, h = 0;
    if (SUCCEEDED(hr) && frame) {
        hr = frame->GetSize(&w, &h);
        if (FAILED(hr) || w == 0 || h == 0) {
            hr = E_FAIL;
            set_wic_last_err("Invalid decoded image dimensions");
        }
    }

    IWICBitmapSource *src = frame;
    UINT tw = w, th = h;
    if (SUCCEEDED(hr) && max_dim > 0 && static_cast<int64_t>(std::max(w, h)) > max_dim) {
        double sc = static_cast<double>(max_dim) / static_cast<double>(std::max(w, h));
        tw = std::max<UINT>(2, static_cast<UINT>(std::llround(w * sc)));
        th = std::max<UINT>(2, static_cast<UINT>(std::llround(h * sc)));
        hr = factory->CreateBitmapScaler(&scaler);
        if (SUCCEEDED(hr) && scaler) {
            hr = scaler->Initialize(frame, tw, th, WICBitmapInterpolationModeFant);
            if (SUCCEEDED(hr)) {
                src = scaler;
            }
        }
    }

    if (SUCCEEDED(hr) && src) {
        hr = factory->CreateFormatConverter(&converter);
        if (SUCCEEDED(hr) && converter) {
            hr = converter->Initialize(src, GUID_WICPixelFormat32bppRGBA, WICBitmapDitherTypeNone, nullptr, 0.0, WICBitmapPaletteTypeCustom);
        }
        if (FAILED(hr)) set_wic_last_err("WIC RGBA format conversion failed");
    }

    if (SUCCEEDED(hr) && converter) {
        size_t stride = static_cast<size_t>(tw) * 4;
        size_t pix_bytes = stride * static_cast<size_t>(th);
        out_buf.resize(8 + pix_bytes);
        uint32_t w32 = static_cast<uint32_t>(tw);
        uint32_t h32 = static_cast<uint32_t>(th);
        std::memcpy(out_buf.data(), &w32, 4);
        std::memcpy(out_buf.data() + 4, &h32, 4);
        hr = converter->CopyPixels(nullptr, static_cast<UINT>(stride), static_cast<UINT>(pix_bytes), out_buf.data() + 8);
        if (FAILED(hr)) {
            out_buf.clear();
            set_wic_last_err("WIC CopyPixels failed");
        }
    }

    if (converter) converter->Release();
    if (scaler) scaler->Release();
    if (frame) frame->Release();
    if (decoder) decoder->Release();
    if (factory) factory->Release();
    if (stream) stream->Release();
    if (need_uninit) CoUninitialize();

    gd_ret_pba_from_vec(r, out_buf.empty() ? nullptr : out_buf.data(), out_buf.size());
}

static void gd_ret_front_pba(GDExtensionVariantPtr r, WinMpvPlayer *self) {
    if (fill_cached_pba(self)) {
        g_gd.v_from_pba(r, self->cached_pba_);
        return;
    }
    OpaqueBox empty_pba;
    g_gd.pba_ctor(empty_pba.data, nullptr);
    g_gd.v_from_pba(r, empty_pba.data);
    if (g_gd.pba_dtor) g_gd.pba_dtor(empty_pba.data);
}

// Instance lifecycle
static GDExtensionObjectPtr pw_create_instance(void * /*userdata*/, GDExtensionBool /*notify*/) {
    OpaqueBox parent_sn, class_sn;
    make_sn(parent_sn, "RefCounted");
    make_sn(class_sn, "PWWinPlayer");
    GDExtensionObjectPtr obj = g_gd.construct_object2(parent_sn.data);
    auto *inst = new WinMpvPlayer();
    g_gd.object_set_instance(obj, class_sn.data, inst);
    free_sn(parent_sn);
    free_sn(class_sn);
    return obj;
}

static void pw_free_instance(void * /*userdata*/, GDExtensionClassInstancePtr p_inst) {
    auto *inst = static_cast<WinMpvPlayer *>(p_inst);
    if (inst) {
        if (inst->cached_pba_init_ && g_gd.pba_dtor) {
            g_gd.pba_dtor(inst->cached_pba_);
            inst->cached_pba_init_ = false;
        }
        if (inst->wv_cached_pba_init_ && g_gd.pba_dtor) {
            g_gd.pba_dtor(inst->wv_cached_pba_);
            inst->wv_cached_pba_init_ = false;
        }
        delete inst;
    }
}

static void gd_ret_webview_pba(GDExtensionVariantPtr r, WinMpvPlayer *self) {
    int w = 0, h = 0;
    if (!self->webview_.copy_front_rgba(self->wv_tmp_rgba_, w, h) || self->wv_tmp_rgba_.empty()) {
        OpaqueBox empty_pba;
        g_gd.pba_ctor(empty_pba.data, nullptr);
        g_gd.v_from_pba(r, empty_pba.data);
        if (g_gd.pba_dtor) g_gd.pba_dtor(empty_pba.data);
        return;
    }
    const size_t sz = self->wv_tmp_rgba_.size();
    if (!self->wv_cached_pba_init_) {
        g_gd.pba_ctor(self->wv_cached_pba_, nullptr);
        self->wv_cached_pba_init_ = true;
        self->wv_cached_pba_size_ = 0;
    }
    if (self->wv_cached_pba_size_ != sz) {
        OpaqueBox var_pba;
        g_gd.v_from_pba(var_pba.data, self->wv_cached_pba_);
        if (g_gd.pba_dtor) g_gd.pba_dtor(self->wv_cached_pba_);

        OpaqueBox var_len;
        int64_t len64 = static_cast<int64_t>(sz);
        g_gd.v_from_int(var_len.data, &len64);

        OpaqueBox sn_resize;
        make_sn(sn_resize, "resize");
        OpaqueBox var_ret;
        GDExtensionConstVariantPtr args[1] = {var_len.data};
        GDExtensionCallError cerr = {};
        g_gd.variant_call(var_pba.data, sn_resize.data, args, 1, var_ret.data, &cerr);
        g_gd.variant_destroy(var_ret.data);
        g_gd.variant_destroy(var_len.data);
        free_sn(sn_resize);

        std::memset(self->wv_cached_pba_, 0, sizeof(self->wv_cached_pba_));
        g_gd.v_to_pba(self->wv_cached_pba_, var_pba.data);
        g_gd.variant_destroy(var_pba.data);
        self->wv_cached_pba_size_ = sz;
    }
    uint8_t *dst = g_gd.pba_index(self->wv_cached_pba_, 0);
    if (dst) {
        std::memcpy(dst, self->wv_tmp_rgba_.data(), sz);
    }
    g_gd.v_from_pba(r, self->wv_cached_pba_);
}

// Method dispatch IDs
enum MethodId : intptr_t {
    M_OPEN_URI = 1,
    M_CLOSE_VIDEO,
    M_PLAY,
    M_PAUSE,
    M_TOGGLE_PLAY_PAUSE,
    M_SEEK_TO,
    M_SET_SPEED,
    M_SET_LOOPING,
    M_SET_VOLUME,
    M_SET_AUDIO_DELAY_MS,
    M_SELECT_AUDIO_TRACK,
    M_SELECT_SUB_TRACK,
    M_SET_BITMAP_SUB_VISIBLE,
    M_GET_POSITION_MS,
    M_GET_DURATION_MS,
    M_IS_PLAYING,
    M_GET_PLAYBACK_STATE,
    M_GET_VIDEO_WIDTH,
    M_GET_VIDEO_HEIGHT,
    M_GET_VIDEO_CODEC,
    M_GET_AUDIO_CODEC,
    M_GET_AUDIO_TRACKS_JSON,
    M_GET_SUB_TRACKS_JSON,
    M_GET_SUB_TEXT,
    M_GET_HWDEC_CURRENT,
    M_GET_PERF_STATS,
    M_POP_ERROR,
    M_GET_FRAME_SEQ,
    M_GET_FRAME_WIDTH,
    M_GET_FRAME_HEIGHT,
    M_GET_FRAME_RGBA,
    M_UPLOAD_FRAME_TO_RD,
    M_CONFIGURE_VULKAN,
    M_IS_ZERO_COPY_ACTIVE,
    M_GET_ZC_GENERATION,
    M_GET_ZC_VK_IMAGE,
    M_GET_ZC_ACTIVE_SLOT,
    M_ACK_ZC_GENERATION,
    M_DECODE_WIC_IMAGE,
    M_GET_WIC_LAST_ERROR,
    M_WV_SET_VISIBLE,
    M_WV_RESIZE,
    M_WV_LOAD_URL,
    M_WV_GO_BACK,
    M_WV_GO_FORWARD,
    M_WV_RELOAD,
    M_WV_MOUSE_EVENT,
    M_WV_SCROLL,
    M_WV_INJECT_TEXT,
    M_WV_SEND_KEY,
    M_WV_CLEAR_INPUT,
    M_WV_GET_FRAME_SEQ,
    M_WV_GET_FRAME_WIDTH,
    M_WV_GET_FRAME_HEIGHT,
    M_WV_GET_FRAME_RGBA,
    M_WV_POP_URL_CHANGED,
    M_WV_POP_VIDEO_LINK,
    M_WV_SET_PLEX_HOOK,
    M_WV_PLEX_RESULT,
    M_WV_POP_PLEX_REQUEST,
    M_WV_GET_STATUS,
    M_SHUTDOWN,
};

static void pw_method_call(
    void *method_userdata,
    GDExtensionClassInstancePtr p_instance,
    const GDExtensionConstVariantPtr *p_args,
    GDExtensionInt p_arg_count,
    GDExtensionVariantPtr r_return,
    GDExtensionCallError *r_error
) {
    if (r_error) r_error->error = GDEXTENSION_CALL_OK;
    auto *self = static_cast<WinMpvPlayer *>(p_instance);
    if (!self) return;
    intptr_t id = reinterpret_cast<intptr_t>(method_userdata);
    switch (id) {
        case M_OPEN_URI:
            gd_ret_bool(r_return, p_arg_count >= 1 ? self->open_uri(gd_var_to_string(p_args[0])) : false);
            break;
        case M_CLOSE_VIDEO: self->close_video(); break;
        case M_PLAY: self->play(); break;
        case M_PAUSE: self->pause(); break;
        case M_TOGGLE_PLAY_PAUSE: self->toggle_play_pause(); break;
        case M_SEEK_TO:
            if (p_arg_count >= 1) self->seek_to(gd_var_to_int(p_args[0]));
            break;
        case M_SET_SPEED:
            if (p_arg_count >= 1) self->set_speed(gd_var_to_float(p_args[0]));
            break;
        case M_SET_LOOPING:
            if (p_arg_count >= 1) self->set_looping(gd_var_to_bool(p_args[0]));
            break;
        case M_SET_VOLUME:
            if (p_arg_count >= 1) self->set_volume(gd_var_to_float(p_args[0]));
            break;
        case M_SET_AUDIO_DELAY_MS:
            if (p_arg_count >= 1) self->set_audio_delay_ms(gd_var_to_int(p_args[0]));
            break;
        case M_SELECT_AUDIO_TRACK:
            if (p_arg_count >= 1) self->select_audio_track(gd_var_to_int(p_args[0]));
            break;
        case M_SELECT_SUB_TRACK:
            if (p_arg_count >= 1) self->select_sub_track(gd_var_to_int(p_args[0]));
            break;
        case M_SET_BITMAP_SUB_VISIBLE:
            if (p_arg_count >= 1) self->set_bitmap_sub_visible(gd_var_to_bool(p_args[0]));
            break;
        case M_GET_POSITION_MS: gd_ret_int(r_return, self->get_position_ms()); break;
        case M_GET_DURATION_MS: gd_ret_int(r_return, self->get_duration_ms()); break;
        case M_IS_PLAYING: gd_ret_bool(r_return, self->is_playing()); break;
        case M_GET_PLAYBACK_STATE: gd_ret_string(r_return, self->get_playback_state()); break;
        case M_GET_VIDEO_WIDTH: gd_ret_int(r_return, self->get_video_width()); break;
        case M_GET_VIDEO_HEIGHT: gd_ret_int(r_return, self->get_video_height()); break;
        case M_GET_VIDEO_CODEC: gd_ret_string(r_return, self->get_video_codec()); break;
        case M_GET_AUDIO_CODEC: gd_ret_string(r_return, self->get_audio_codec()); break;
        case M_GET_AUDIO_TRACKS_JSON: gd_ret_string(r_return, self->get_audio_tracks_json()); break;
        case M_GET_SUB_TRACKS_JSON: gd_ret_string(r_return, self->get_sub_tracks_json()); break;
        case M_GET_SUB_TEXT: gd_ret_string(r_return, self->get_sub_text()); break;
        case M_GET_HWDEC_CURRENT: gd_ret_string(r_return, self->get_hwdec_current()); break;
        case M_GET_PERF_STATS: gd_ret_string(r_return, self->get_perf_stats()); break;
        case M_POP_ERROR: gd_ret_string(r_return, self->pop_error()); break;
        case M_GET_FRAME_SEQ: gd_ret_int(r_return, self->get_frame_seq()); break;
        case M_GET_FRAME_WIDTH: gd_ret_int(r_return, self->get_frame_width()); break;
        case M_GET_FRAME_HEIGHT: gd_ret_int(r_return, self->get_frame_height()); break;
        case M_GET_FRAME_RGBA:
            gd_ret_front_pba(r_return, self);
            break;
        case M_UPLOAD_FRAME_TO_RD:
            gd_ret_bool(r_return, p_arg_count >= 2 ? upload_cached_pba_to_rd(self, p_args[0], p_args[1]) : false);
            break;
        case M_CONFIGURE_VULKAN:
            gd_ret_bool(r_return, p_arg_count >= 2 ? self->configure_vulkan(
                static_cast<uint64_t>(gd_var_to_int(p_args[0])),
                static_cast<uint64_t>(gd_var_to_int(p_args[1]))) : false);
            break;
        case M_IS_ZERO_COPY_ACTIVE:
            gd_ret_bool(r_return, self->is_zero_copy_active());
            break;
        case M_GET_ZC_GENERATION:
            gd_ret_int(r_return, self->get_zc_generation());
            break;
        case M_GET_ZC_VK_IMAGE:
            gd_ret_int(r_return, p_arg_count >= 1 ? static_cast<int64_t>(self->get_zc_vk_image(gd_var_to_int(p_args[0]))) : 0);
            break;
        case M_GET_ZC_ACTIVE_SLOT:
            gd_ret_int(r_return, self->get_zc_active_slot());
            break;
        case M_ACK_ZC_GENERATION:
            if (p_arg_count >= 1) self->ack_zc_generation(gd_var_to_int(p_args[0]));
            break;
        case M_DECODE_WIC_IMAGE:
            if (p_arg_count >= 1) {
                int64_t md = (p_arg_count >= 2) ? gd_var_to_int(p_args[1]) : 4096;
                gd_decode_wic_image(r_return, p_args[0], md);
            } else {
                gd_ret_pba_from_vec(r_return, nullptr, 0);
            }
            break;
        case M_GET_WIC_LAST_ERROR:
            gd_ret_string(r_return, get_wic_last_err());
            break;
        case M_WV_SET_VISIBLE:
            if (p_arg_count >= 1) self->webview_.set_visible(gd_var_to_bool(p_args[0]));
            break;
        case M_WV_RESIZE:
            if (p_arg_count >= 2) self->webview_.resize(static_cast<int>(gd_var_to_int(p_args[0])), static_cast<int>(gd_var_to_int(p_args[1])));
            break;
        case M_WV_LOAD_URL:
            if (p_arg_count >= 1) self->webview_.load_url(gd_var_to_string(p_args[0]));
            break;
        case M_WV_GO_BACK: self->webview_.go_back(); break;
        case M_WV_GO_FORWARD: self->webview_.go_forward(); break;
        case M_WV_RELOAD: self->webview_.reload(); break;
        case M_WV_MOUSE_EVENT:
            if (p_arg_count >= 4) {
                self->webview_.mouse_event(
                    static_cast<int>(gd_var_to_int(p_args[0])),
                    static_cast<float>(gd_var_to_float(p_args[1])),
                    static_cast<float>(gd_var_to_float(p_args[2])),
                    static_cast<int>(gd_var_to_int(p_args[3]))
                );
            }
            break;
        case M_WV_SCROLL:
            if (p_arg_count >= 3) {
                self->webview_.scroll(
                    static_cast<float>(gd_var_to_float(p_args[0])),
                    static_cast<float>(gd_var_to_float(p_args[1])),
                    static_cast<float>(gd_var_to_float(p_args[2]))
                );
            }
            break;
        case M_WV_INJECT_TEXT:
            if (p_arg_count >= 1) self->webview_.inject_text(gd_var_to_string(p_args[0]));
            break;
        case M_WV_SEND_KEY:
            if (p_arg_count >= 4) {
                self->webview_.send_key(
                    static_cast<int>(gd_var_to_int(p_args[0])),
                    gd_var_to_string(p_args[1]),
                    gd_var_to_string(p_args[2]),
                    static_cast<int>(gd_var_to_int(p_args[3]))
                );
            }
            break;
        case M_WV_CLEAR_INPUT: self->webview_.clear_input(); break;
        case M_WV_GET_FRAME_SEQ: gd_ret_int(r_return, self->webview_.get_frame_seq()); break;
        case M_WV_GET_FRAME_WIDTH: gd_ret_int(r_return, self->webview_.get_frame_width()); break;
        case M_WV_GET_FRAME_HEIGHT: gd_ret_int(r_return, self->webview_.get_frame_height()); break;
        case M_WV_GET_FRAME_RGBA: gd_ret_webview_pba(r_return, self); break;
        case M_WV_POP_URL_CHANGED: gd_ret_string(r_return, self->webview_.pop_url_changed()); break;
        case M_WV_POP_VIDEO_LINK: gd_ret_string(r_return, self->webview_.pop_video_link()); break;
        case M_WV_SET_PLEX_HOOK:
            if (p_arg_count >= 1) self->webview_.set_plex_hook(gd_var_to_string(p_args[0]));
            break;
        case M_WV_PLEX_RESULT:
            if (p_arg_count >= 2) self->webview_.plex_result(gd_var_to_string(p_args[0]), gd_var_to_bool(p_args[1]));
            break;
        case M_WV_POP_PLEX_REQUEST: gd_ret_string(r_return, self->webview_.pop_plex_request()); break;
        case M_WV_GET_STATUS: gd_ret_string(r_return, self->webview_.get_status()); break;
        case M_SHUTDOWN: self->shutdown(); break;
    }
}

static void bind_method(
    const OpaqueBox &class_sn,
    const char *name,
    MethodId id,
    GDExtensionVariantType ret_type,
    const std::vector<std::pair<const char *, GDExtensionVariantType>> &args = {}
) {
    OpaqueBox m_sn, empty_sn, empty_str;
    make_sn(m_sn, name);
    make_sn(empty_sn, "");
    g_gd.str_new_utf8(empty_str.data, "", 0);

    GDExtensionPropertyInfo ret_info = {};
    ret_info.type = ret_type;
    ret_info.name = empty_sn.data;
    ret_info.class_name = empty_sn.data;
    ret_info.hint = 0;
    ret_info.hint_string = empty_str.data;
    ret_info.usage = 6; // PROPERTY_USAGE_DEFAULT

    std::vector<OpaqueBox> arg_sns(args.size());
    std::vector<GDExtensionPropertyInfo> arg_infos(args.size());
    std::vector<GDExtensionClassMethodArgumentMetadata> arg_metas(args.size(), GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE);
    for (size_t i = 0; i < args.size(); ++i) {
        make_sn(arg_sns[i], args[i].first);
        arg_infos[i].type = args[i].second;
        arg_infos[i].name = arg_sns[i].data;
        arg_infos[i].class_name = empty_sn.data;
        arg_infos[i].hint = 0;
        arg_infos[i].hint_string = empty_str.data;
        arg_infos[i].usage = 6;
    }

    GDExtensionClassMethodInfo mi = {};
    mi.name = m_sn.data;
    mi.method_userdata = reinterpret_cast<void *>(id);
    mi.call_func = pw_method_call;
    mi.ptrcall_func = nullptr;
    mi.method_flags = GDEXTENSION_METHOD_FLAGS_DEFAULT;
    mi.has_return_value = (ret_type != GDEXTENSION_VARIANT_TYPE_NIL) ? 1 : 0;
    mi.return_value_info = mi.has_return_value ? &ret_info : nullptr;
    mi.return_value_metadata = GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE;
    mi.argument_count = static_cast<uint32_t>(args.size());
    mi.arguments_info = args.empty() ? nullptr : arg_infos.data();
    mi.arguments_metadata = args.empty() ? nullptr : arg_metas.data();

    g_gd.register_method(g_gd.library, class_sn.data, &mi);

    for (auto &asn : arg_sns) free_sn(asn);
    if (g_gd.str_dtor) g_gd.str_dtor(empty_str.data);
    free_sn(empty_sn);
    free_sn(m_sn);
}

static void pw_initialize_level(void * /*userdata*/, GDExtensionInitializationLevel p_level) {
    if (p_level != GDEXTENSION_INITIALIZATION_SCENE) return;

    OpaqueBox class_sn, parent_sn;
    make_sn(class_sn, "PWWinPlayer");
    make_sn(parent_sn, "RefCounted");

    GDExtensionClassCreationInfo4 ci = {};
    ci.is_virtual = 0;
    ci.is_abstract = 0;
    ci.is_exposed = 1;
    ci.is_runtime = 0;
    ci.create_instance_func = pw_create_instance;
    ci.free_instance_func = pw_free_instance;
    g_gd.register_class4(g_gd.library, class_sn.data, parent_sn.data, &ci);

    bind_method(class_sn, "open_uri", M_OPEN_URI, GDEXTENSION_VARIANT_TYPE_BOOL, {{"uri", GDEXTENSION_VARIANT_TYPE_STRING}});
    bind_method(class_sn, "close_video", M_CLOSE_VIDEO, GDEXTENSION_VARIANT_TYPE_NIL);
    bind_method(class_sn, "play", M_PLAY, GDEXTENSION_VARIANT_TYPE_NIL);
    bind_method(class_sn, "pause", M_PAUSE, GDEXTENSION_VARIANT_TYPE_NIL);
    bind_method(class_sn, "toggle_play_pause", M_TOGGLE_PLAY_PAUSE, GDEXTENSION_VARIANT_TYPE_NIL);
    bind_method(class_sn, "seek_to", M_SEEK_TO, GDEXTENSION_VARIANT_TYPE_NIL, {{"pos_ms", GDEXTENSION_VARIANT_TYPE_INT}});
    bind_method(class_sn, "set_speed", M_SET_SPEED, GDEXTENSION_VARIANT_TYPE_NIL, {{"speed", GDEXTENSION_VARIANT_TYPE_FLOAT}});
    bind_method(class_sn, "set_looping", M_SET_LOOPING, GDEXTENSION_VARIANT_TYPE_NIL, {{"loop", GDEXTENSION_VARIANT_TYPE_BOOL}});
    bind_method(class_sn, "set_volume", M_SET_VOLUME, GDEXTENSION_VARIANT_TYPE_NIL, {{"vol", GDEXTENSION_VARIANT_TYPE_FLOAT}});
    bind_method(class_sn, "set_audio_delay_ms", M_SET_AUDIO_DELAY_MS, GDEXTENSION_VARIANT_TYPE_NIL, {{"delay_ms", GDEXTENSION_VARIANT_TYPE_INT}});
    bind_method(class_sn, "select_audio_track", M_SELECT_AUDIO_TRACK, GDEXTENSION_VARIANT_TYPE_NIL, {{"track_id", GDEXTENSION_VARIANT_TYPE_INT}});
    bind_method(class_sn, "select_sub_track", M_SELECT_SUB_TRACK, GDEXTENSION_VARIANT_TYPE_NIL, {{"track_id", GDEXTENSION_VARIANT_TYPE_INT}});
    bind_method(class_sn, "set_bitmap_sub_visible", M_SET_BITMAP_SUB_VISIBLE, GDEXTENSION_VARIANT_TYPE_NIL, {{"visible", GDEXTENSION_VARIANT_TYPE_BOOL}});
    bind_method(class_sn, "get_position_ms", M_GET_POSITION_MS, GDEXTENSION_VARIANT_TYPE_INT);
    bind_method(class_sn, "get_duration_ms", M_GET_DURATION_MS, GDEXTENSION_VARIANT_TYPE_INT);
    bind_method(class_sn, "is_playing", M_IS_PLAYING, GDEXTENSION_VARIANT_TYPE_BOOL);
    bind_method(class_sn, "get_playback_state", M_GET_PLAYBACK_STATE, GDEXTENSION_VARIANT_TYPE_STRING);
    bind_method(class_sn, "get_video_width", M_GET_VIDEO_WIDTH, GDEXTENSION_VARIANT_TYPE_INT);
    bind_method(class_sn, "get_video_height", M_GET_VIDEO_HEIGHT, GDEXTENSION_VARIANT_TYPE_INT);
    bind_method(class_sn, "get_video_codec", M_GET_VIDEO_CODEC, GDEXTENSION_VARIANT_TYPE_STRING);
    bind_method(class_sn, "get_audio_codec", M_GET_AUDIO_CODEC, GDEXTENSION_VARIANT_TYPE_STRING);
    bind_method(class_sn, "get_audio_tracks_json", M_GET_AUDIO_TRACKS_JSON, GDEXTENSION_VARIANT_TYPE_STRING);
    bind_method(class_sn, "get_sub_tracks_json", M_GET_SUB_TRACKS_JSON, GDEXTENSION_VARIANT_TYPE_STRING);
    bind_method(class_sn, "get_sub_text", M_GET_SUB_TEXT, GDEXTENSION_VARIANT_TYPE_STRING);
    bind_method(class_sn, "get_hwdec_current", M_GET_HWDEC_CURRENT, GDEXTENSION_VARIANT_TYPE_STRING);
    bind_method(class_sn, "get_perf_stats", M_GET_PERF_STATS, GDEXTENSION_VARIANT_TYPE_STRING);
    bind_method(class_sn, "pop_error", M_POP_ERROR, GDEXTENSION_VARIANT_TYPE_STRING);
    bind_method(class_sn, "get_frame_seq", M_GET_FRAME_SEQ, GDEXTENSION_VARIANT_TYPE_INT);
    bind_method(class_sn, "get_frame_width", M_GET_FRAME_WIDTH, GDEXTENSION_VARIANT_TYPE_INT);
    bind_method(class_sn, "get_frame_height", M_GET_FRAME_HEIGHT, GDEXTENSION_VARIANT_TYPE_INT);
    bind_method(class_sn, "get_frame_rgba", M_GET_FRAME_RGBA, GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY);
    bind_method(class_sn, "upload_frame_to_rd", M_UPLOAD_FRAME_TO_RD, GDEXTENSION_VARIANT_TYPE_BOOL, {{"rd", GDEXTENSION_VARIANT_TYPE_OBJECT}, {"tex_rid", GDEXTENSION_VARIANT_TYPE_RID}});
    bind_method(class_sn, "configure_vulkan", M_CONFIGURE_VULKAN, GDEXTENSION_VARIANT_TYPE_BOOL, {{"vk_phys", GDEXTENSION_VARIANT_TYPE_INT}, {"vk_dev", GDEXTENSION_VARIANT_TYPE_INT}});
    bind_method(class_sn, "is_zero_copy_active", M_IS_ZERO_COPY_ACTIVE, GDEXTENSION_VARIANT_TYPE_BOOL);
    bind_method(class_sn, "get_zc_generation", M_GET_ZC_GENERATION, GDEXTENSION_VARIANT_TYPE_INT);
    bind_method(class_sn, "get_zc_vk_image", M_GET_ZC_VK_IMAGE, GDEXTENSION_VARIANT_TYPE_INT, {{"slot", GDEXTENSION_VARIANT_TYPE_INT}});
    bind_method(class_sn, "get_zc_active_slot", M_GET_ZC_ACTIVE_SLOT, GDEXTENSION_VARIANT_TYPE_INT);
    bind_method(class_sn, "ack_zc_generation", M_ACK_ZC_GENERATION, GDEXTENSION_VARIANT_TYPE_NIL, {{"gen", GDEXTENSION_VARIANT_TYPE_INT}});
    bind_method(class_sn, "decode_wic_image", M_DECODE_WIC_IMAGE, GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, {{"bytes", GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY}, {"max_dim", GDEXTENSION_VARIANT_TYPE_INT}});
    bind_method(class_sn, "get_wic_last_error", M_GET_WIC_LAST_ERROR, GDEXTENSION_VARIANT_TYPE_STRING);
    bind_method(class_sn, "webview_set_visible", M_WV_SET_VISIBLE, GDEXTENSION_VARIANT_TYPE_NIL, {{"visible", GDEXTENSION_VARIANT_TYPE_BOOL}});
    bind_method(class_sn, "webview_resize", M_WV_RESIZE, GDEXTENSION_VARIANT_TYPE_NIL, {{"width", GDEXTENSION_VARIANT_TYPE_INT}, {"height", GDEXTENSION_VARIANT_TYPE_INT}});
    bind_method(class_sn, "webview_load_url", M_WV_LOAD_URL, GDEXTENSION_VARIANT_TYPE_NIL, {{"url", GDEXTENSION_VARIANT_TYPE_STRING}});
    bind_method(class_sn, "webview_go_back", M_WV_GO_BACK, GDEXTENSION_VARIANT_TYPE_NIL);
    bind_method(class_sn, "webview_go_forward", M_WV_GO_FORWARD, GDEXTENSION_VARIANT_TYPE_NIL);
    bind_method(class_sn, "webview_reload", M_WV_RELOAD, GDEXTENSION_VARIANT_TYPE_NIL);
    bind_method(class_sn, "webview_mouse_event", M_WV_MOUSE_EVENT, GDEXTENSION_VARIANT_TYPE_NIL, {{"kind", GDEXTENSION_VARIANT_TYPE_INT}, {"x", GDEXTENSION_VARIANT_TYPE_FLOAT}, {"y", GDEXTENSION_VARIANT_TYPE_FLOAT}, {"buttons", GDEXTENSION_VARIANT_TYPE_INT}});
    bind_method(class_sn, "webview_scroll", M_WV_SCROLL, GDEXTENSION_VARIANT_TYPE_NIL, {{"delta_y", GDEXTENSION_VARIANT_TYPE_FLOAT}, {"x", GDEXTENSION_VARIANT_TYPE_FLOAT}, {"y", GDEXTENSION_VARIANT_TYPE_FLOAT}});
    bind_method(class_sn, "webview_inject_text", M_WV_INJECT_TEXT, GDEXTENSION_VARIANT_TYPE_NIL, {{"text", GDEXTENSION_VARIANT_TYPE_STRING}});
    bind_method(class_sn, "webview_send_key", M_WV_SEND_KEY, GDEXTENSION_VARIANT_TYPE_NIL, {{"vk", GDEXTENSION_VARIANT_TYPE_INT}, {"key_name", GDEXTENSION_VARIANT_TYPE_STRING}, {"code_name", GDEXTENSION_VARIANT_TYPE_STRING}, {"modifiers", GDEXTENSION_VARIANT_TYPE_INT}});
    bind_method(class_sn, "webview_clear_input", M_WV_CLEAR_INPUT, GDEXTENSION_VARIANT_TYPE_NIL);
    bind_method(class_sn, "webview_get_frame_seq", M_WV_GET_FRAME_SEQ, GDEXTENSION_VARIANT_TYPE_INT);
    bind_method(class_sn, "webview_get_frame_width", M_WV_GET_FRAME_WIDTH, GDEXTENSION_VARIANT_TYPE_INT);
    bind_method(class_sn, "webview_get_frame_height", M_WV_GET_FRAME_HEIGHT, GDEXTENSION_VARIANT_TYPE_INT);
    bind_method(class_sn, "webview_get_frame_rgba", M_WV_GET_FRAME_RGBA, GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY);
    bind_method(class_sn, "webview_pop_url_changed", M_WV_POP_URL_CHANGED, GDEXTENSION_VARIANT_TYPE_STRING);
    bind_method(class_sn, "webview_pop_video_link", M_WV_POP_VIDEO_LINK, GDEXTENSION_VARIANT_TYPE_STRING);
    bind_method(class_sn, "webview_set_plex_hook", M_WV_SET_PLEX_HOOK, GDEXTENSION_VARIANT_TYPE_NIL, {{"script", GDEXTENSION_VARIANT_TYPE_STRING}});
    bind_method(class_sn, "webview_plex_result", M_WV_PLEX_RESULT, GDEXTENSION_VARIANT_TYPE_NIL, {{"id", GDEXTENSION_VARIANT_TYPE_STRING}, {"success", GDEXTENSION_VARIANT_TYPE_BOOL}});
    bind_method(class_sn, "webview_pop_plex_request", M_WV_POP_PLEX_REQUEST, GDEXTENSION_VARIANT_TYPE_STRING);
    bind_method(class_sn, "webview_get_status", M_WV_GET_STATUS, GDEXTENSION_VARIANT_TYPE_STRING);
    bind_method(class_sn, "shutdown", M_SHUTDOWN, GDEXTENSION_VARIANT_TYPE_NIL);

    free_sn(parent_sn);
    free_sn(class_sn);
}

static void pw_deinitialize_level(void * /*userdata*/, GDExtensionInitializationLevel /*p_level*/) {}

extern "C" __declspec(dllexport) GDExtensionBool pw_win_player_init(
    GDExtensionInterfaceGetProcAddress p_get_proc_address,
    GDExtensionClassLibraryPtr p_library,
    GDExtensionInitialization *r_initialization
) {
    g_gd.library = p_library;
    auto load = [&](const char *name) { return p_get_proc_address(name); };

    g_gd.register_class4 = reinterpret_cast<GDExtensionInterfaceClassdbRegisterExtensionClass4>(load("classdb_register_extension_class4"));
    g_gd.register_method = reinterpret_cast<GDExtensionInterfaceClassdbRegisterExtensionClassMethod>(load("classdb_register_extension_class_method"));
    g_gd.construct_object2 = reinterpret_cast<GDExtensionInterfaceClassdbConstructObject2>(load("classdb_construct_object2"));
    g_gd.object_set_instance = reinterpret_cast<GDExtensionInterfaceObjectSetInstance>(load("object_set_instance"));
    g_gd.sn_new = reinterpret_cast<GDExtensionInterfaceStringNameNewWithLatin1Chars>(load("string_name_new_with_latin1_chars"));
    g_gd.str_new_utf8 = reinterpret_cast<GDExtensionInterfaceStringNewWithUtf8CharsAndLen>(load("string_new_with_utf8_chars_and_len"));
    g_gd.str_to_utf8 = reinterpret_cast<GDExtensionInterfaceStringToUtf8Chars>(load("string_to_utf8_chars"));
    g_gd.from_type = reinterpret_cast<GDExtensionInterfaceGetVariantFromTypeConstructor>(load("get_variant_from_type_constructor"));
    g_gd.to_type = reinterpret_cast<GDExtensionInterfaceGetVariantToTypeConstructor>(load("get_variant_to_type_constructor"));
    g_gd.get_ptr_ctor = reinterpret_cast<GDExtensionInterfaceVariantGetPtrConstructor>(load("variant_get_ptr_constructor"));
    g_gd.get_ptr_dtor = reinterpret_cast<GDExtensionInterfaceVariantGetPtrDestructor>(load("variant_get_ptr_destructor"));
    g_gd.variant_destroy = reinterpret_cast<GDExtensionInterfaceVariantDestroy>(load("variant_destroy"));
    g_gd.variant_call = reinterpret_cast<GDExtensionInterfaceVariantCall>(load("variant_call"));
    g_gd.pba_index = reinterpret_cast<GDExtensionInterfacePackedByteArrayOperatorIndex>(load("packed_byte_array_operator_index"));

    if (!g_gd.register_class4 || !g_gd.register_method || !g_gd.construct_object2 || !g_gd.object_set_instance) {
        return 0;
    }

    g_gd.v_from_bool = g_gd.from_type(GDEXTENSION_VARIANT_TYPE_BOOL);
    g_gd.v_from_int = g_gd.from_type(GDEXTENSION_VARIANT_TYPE_INT);
    g_gd.v_from_float = g_gd.from_type(GDEXTENSION_VARIANT_TYPE_FLOAT);
    g_gd.v_from_string = g_gd.from_type(GDEXTENSION_VARIANT_TYPE_STRING);
    g_gd.v_from_pba = g_gd.from_type(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY);

    g_gd.v_to_bool = g_gd.to_type(GDEXTENSION_VARIANT_TYPE_BOOL);
    g_gd.v_to_int = g_gd.to_type(GDEXTENSION_VARIANT_TYPE_INT);
    g_gd.v_to_float = g_gd.to_type(GDEXTENSION_VARIANT_TYPE_FLOAT);
    g_gd.v_to_string = g_gd.to_type(GDEXTENSION_VARIANT_TYPE_STRING);
    g_gd.v_to_pba = g_gd.to_type(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY);

    g_gd.pba_ctor = g_gd.get_ptr_ctor(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, 0);
    g_gd.str_dtor = g_gd.get_ptr_dtor(GDEXTENSION_VARIANT_TYPE_STRING);
    g_gd.sn_dtor = g_gd.get_ptr_dtor(GDEXTENSION_VARIANT_TYPE_STRING_NAME);
    g_gd.pba_dtor = g_gd.get_ptr_dtor(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY);

    r_initialization->initialize = pw_initialize_level;
    r_initialization->deinitialize = pw_deinitialize_level;
    r_initialization->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
    return 1;
}
