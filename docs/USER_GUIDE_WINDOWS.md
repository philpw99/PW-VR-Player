<p align="center">
  <strong>English</strong> | <a href="USER_GUIDE_WINDOWS_CN.md">简体中文</a>
</p>

# PW VR Player — Windows OpenXR (PCVR) User Guide

Welcome to **PW VR Player** for **Windows OpenXR (PCVR)** (v1.3.0) — a **superfast, lightweight** VR media player with **no SteamVR required**. Powered by **Godot 4.7 Vulkan**, native **OpenXR**, and a native **libmpv** backend with **NVDEC / D3D11VA** hardware decoding and **true Vulkan–OpenGL GPU-to-GPU zero-copy VRAM sharing**, PW VR Player launches in seconds and plays up to **8K 60fps (true 4K per eye)** flat, curved, 3D, VR180, and VR360 videos and `.jpg`/`.png` images smoothly across Windows PCVR headsets.

> Looking for the standalone headset version? See the **[Meta Quest 3 User Guide](USER_GUIDE_QUEST3.md)**.

---

## Table of Contents

1. [System Requirements & Quick Start](#1-system-requirements--quick-start)
2. [Supported Headsets & Controller Controls](#2-supported-headsets--controller-controls)
3. [Header Bar, Tabs & Footer](#3-header-bar-tabs--footer)
4. [Player Tab Controls](#4-player-tab-controls)
5. [Network Tab — SMB & Jellyfin Cast](#5-network-tab--smb--jellyfin-cast)
6. [Local Files Tab (Drive & Folder Browser)](#6-local-files-tab-drive--folder-browser)
7. [Stream URL Tab](#7-stream-url-tab)
8. [Automatic 3D / VR Filename Detection](#8-automatic-3d--vr-filename-detection)
9. [Desktop Window, Mouse & Keyboard Controls](#9-desktop-window-mouse--keyboard-controls)
10. [Troubleshooting](#10-troubleshooting)

---

## 1. System Requirements & Quick Start

### Requirements
- **OS:** Windows 10 / Windows 11 (64-bit)
- **GPU:** Vulkan-capable GPU (NVIDIA RTX/GTX, AMD Radeon, or Intel Arc with hardware video decode — NVDEC / D3D11VA — and external memory interop)
- **OpenXR Runtime (No SteamVR Required):** Works directly with any native Windows OpenXR runtime — **Pimax Play (Pimax OpenXR)**, **Meta Quest Link / Air Link**, **Virtual Desktop (VDXR)**, or **Windows Mixed Reality** — with **no SteamVR needed** (and is also compatible with **SteamVR** if you use Valve Index or HTC Vive).

### Installation & Launch
1. Download **`PW-VR-Player-v1.3.0-Windows-x64.zip`** from the [GitHub Releases](https://github.com/philpw99/PW-VR-Player/releases) page.
2. Extract the portable archive into any folder (no installer required). Keep the bundled files together in the same folder:
   - `PWPlayer-Windows.exe`
   - `pw_win_player.windows.x86_64.dll`
   - `libmpv-2.dll`
   - `libgodotopenxrvendors.dll`
3. Make sure your VR headset is connected and your preferred **OpenXR runtime** is set as active (for example in Pimax Play, SteamVR Settings → OpenXR, or Meta Quest Link).
4. Run **`PWPlayer-Windows.exe`**. The control panel floats directly in front of you inside VR, while the Windows desktop window displays the **full live main UI** (instead of a VR mirror) so you can also control playback with your mouse and keyboard.

> [!NOTE]
> The Android **WebView** tab is Quest-only and is intentionally omitted on Windows, where you can browse with any desktop browser and cast directly via **Jellyfin** or open streams via **Stream URL**.

---

## 2. Supported Headsets & Controller Controls

PW VR Player includes OpenXR interaction profiles for **Oculus / Meta Touch**, **Pimax Crystal / Crystal Light / Crystal Super**, **Valve Index Knuckles**, **HTC Vive / Pimax Sword**, **Windows Mixed Reality**, and **KHR Simple Controller** (with an unshaded PCVR controller wand model and laser pointer rendered automatically).

All controls work identically on **both Left and Right VR controllers**:

| Button / Input | Context | Action |
| :--- | :--- | :--- |
| **Aim / Point** | Always | Aims the laser ray. Cursor dot is **white** when hovering UI, **green** when clicking, and **amber** when grip-dragging. |
| **Trigger / Select** | Pointing **inside UI** | Click buttons, drag sliders, tap text inputs, and drag scrollbars. |
| **Trigger / Select** | Pointing **outside UI** (empty space) | **Toggles the main UI hidden / visible** centered in front of your gaze at your saved vertical height. |
| **A / X** *(or Thumbstick / Trackpad Click)* | Anytime (UI open or hidden) | **Play / Pause** the current video. |
| **B / Y** *(or Menu button on Vive/WMR)* | Anytime (UI open or hidden) | **Re-Center View** — aligns both the video screen (level horizon) and the UI panel horizontally in front of you. |
| **Grip / Squeeze** *(Hold & tilt up/down)* | **Video playing** | **Drags the video vertically** (`-80°` to `+80°` pitch) without shifting horizontal yaw. Laser turns amber while dragging. |
| **Grip / Squeeze** *(Hold & tilt up/down)* | **UI visible while no video is playing** | **Moves the UI panel vertically** along an arc (`-75°` to `+75°`) while always facing your eyes (saved automatically across restarts). |
| **Thumbstick / Trackpad Up & Down** | UI visible | Smoothly **scrolls** the hovered list (Drives, Local Files, SMB files, Previous Servers, Jellyfin Activity, or Subtitle Picker). |
| **Thumbstick / Trackpad Left & Right** | Video playback *(UI open or hidden)* | **Left** rewinds **−10 seconds**; **Right** skips forward **+30 seconds**. Hold to repeat. |

### Automatic Controller & UI Visibility
- **Controller Idle Auto-Hide (5 seconds):** While a video is playing, if neither controller moves or receives a button press for **5 seconds**, both controllers (meshes, laser rays, and pointer dots) disappear automatically for unobstructed viewing. Any controller movement or button press (or pausing/closing the video) brings them back immediately.
- **Playback UI Auto-Hide (5 seconds):** After a video begins playback, if no controller button press occurs for **5 seconds**, the main UI hides automatically in VR. Any fresh button press during those 5 seconds cancels auto-hide so you can finish adjusting settings.
- **Always Visible When Idle:** Whenever **no video is loaded**, the main UI always remains visible in VR on Windows.

---

## 3. Header Bar, Tabs & Footer

### Header Bar
- **Media Info Badge** *(top-left)*: Shows `READY` / `BUFFERING`, or the video's resolution and codecs (e.g., `7680×3840 • HEVC • DTS`), plus the filename below it.
- **Passthrough: ON / OFF**: Toggles between OpenXR passthrough (on supported runtimes) and the dark cinema void background (**OFF**).
- **Close Video**: Stops playback, clears the video stage and subtitles, and restores the main UI in VR. Automatically **greyed out and disabled** when no video is loaded.
- **Re-Center**: Moves the video directly in front of your current gaze (including up/down tilt for seated or reclined viewing).
- **Quit** *(red button)*: Cleanly shuts down the native `libmpv` decoder and exits.

### Tab Bar
- **Player** • **Network** (`SMB` + `Jellyfin`) • **Local Files** (Windows Drive & Folder browser) • **Stream URL**.

### Footer Bar
- **Status / Tip Area** *(bottom-left)*: Live status feedback (loading, SMB/Jellyfin connection status, subtitles, audio tracks, errors).
- **FPS Counter** *(bottom-right)*: Live VR rendering frame rate.

---

## 4. Player Tab Controls

![Player Tab](screenshots/01_player.png)

### Hardware Decoding & True 4K-Per-Eye 8K Zero-Copy Playback
- Uses **libmpv** with **NVDEC / D3D11VA** hardware GPU decoding (`hwdec=nvdec,d3d11va,dxva2,auto-safe`) and **true GPU-to-GPU zero-copy VRAM sharing** (`VK_KHR_external_memory_win32` ↔ `GL_EXT_memory_object_win32` + Godot `RenderingDevice.texture_create_from_extension`).
- Supports up to **8192 px** total width (**true 4K per eye**, e.g. `3840×3840` or `4096×4096` per eye on 8K VR180 SBS) at 60fps with **zero CPU/PCIe copy**, automatically falling back to double-buffered async PBO (`4096` cap) in non-XR desktop preview mode.
- Uses a **`1.0` OpenXR render target multiplier** on Windows so your PCVR runtime (Pimax Play, SteamVR, Virtual Desktop) controls supersampling directly without double-scaling.

### Timeline, Transport & Sound Track
- **Timeline Seek Bar**: Drag or click anywhere to seek immediately.
- **⏮ Previous** / **−10s** / **▶ Play / ⏸ Pause** / **+30s** / **Next ⏭**: Core playback transport. **Previous** and **Next** cycle through videos in the current local or SMB folder.
- **Loop: OFF / ON**: Toggle continuous video looping.
- **Speed** *(next to Loop)*: Select `0.5x`, `1.0x`, `1.25x`, `1.5x`, or `2.0x`.
- **Sound Track** *(always visible below transport)*: Switch audio tracks (`<Language> • <Codec> • <Channel Layout>`). Full FFmpeg/libmpv audio support including **DTS, DTS-HD, TrueHD, AC-3, E-AC-3, AAC, Opus, FLAC, ALAC, and WMA**.

### Projection, Mode & Stereo Mode
Last-used projection, sub-mode, and stereo settings are remembered automatically across restarts.
- **Projection & Mode**:
  - **Flat** → **Flat** (planar screen) or **Curve** (48-segment curved cylinder).
  - **VR180** → **EquiRect** (180° equirectangular) or **Fisheye** (180° circular fisheye).
  - **VR360** → **EquiRect** (360° spherical dome).
- **Stereo Mode**: **Mono**, **SBS** (Side-by-Side), **Top-Bottom**, and **Swap Eyes** (rendered via single-pass multiview stereo shader).

### Subtitles
- Matching `.srt`, `.ass`, `.ssa`, or `.vtt` files in the same local or SMB folder load automatically when a video opens.
- Supports both embedded text subtitles (rendered cleanly on 3D `Label3D`) and embedded **PGS / VobSub bitmap subtitles**.
- **Sub: ON / OFF**, **Sub Track (N)** *(for embedded tracks)*, **Load Sub** *(browse external subtitles in the video's folder)*, **Size** (`0.5×` – `2.0×`), **Pos Y** (`-80°` to `+80°`), and **Color** (`White`, `Yellow`, `Green`, `Orange`, `Cyan`, `Magenta`, `Blue`) — all remembered across restarts.

### Flat Only Screen Options & Language
- **Flat Only** *(active in `Flat` projection; greyed out in `VR180`/`VR360`)*:
  - **Full** (1:1 ratio) / **Half** (2:1 ratio for Half-SBS / Half-TB 3D movies).
  - **Size** (`0.6` – `2.0`) and **Distance** (`1.6 m` – `7.5 m`) sliders.
- **Language** *(bottom-right)*: Instant UI switching between **English**, **中文 (Chinese)**, and **Español (Spanish)**.

---

## 5. Network Tab — SMB & Jellyfin Cast

### SMB Panel
![Network SMB Panel](screenshots/02_network.png)

Browse and play videos directly from Windows/NAS SMB shares using native Windows UNC networking (`\\server\share`) on asynchronous background threads (so slow or unreachable servers never freeze VR rendering, timing out cleanly in ~2.5 seconds).
1. Enter **SMB Server IP/Name** (e.g. `192.168.1.50` or `192.168.1.50/Movies`), optional **User Name**, and optional **Password** (using either the floating VR soft keyboard or your physical keyboard), then click **Connect**.
2. Connected servers are saved to the **Previous Server List** (left column, up to 10 entries).
3. Click folders (`📁`) to browse, **UP** to return to the parent folder (restoring your saved scroll position), or click any video (`🎬`) or `.jpg`/`.png` image (`🖼️`) to open immediately (with automatic matching subtitle detection for videos).

### Jellyfin Panel
![Network Jellyfin Panel](screenshots/06_jellyfin.png)

Connect directly to your **Jellyfin** server via WebSocket to cast from Jellyfin web or mobile apps straight to **PW VR Player**:
1. Enter your **Server URL** (e.g. `http://192.168.1.50:8096`), **Username**, and **Password**, then click **Connect**.
2. Enable **Auto-Connect** to reconnect automatically on startup.
3. In any Jellyfin client (browser or mobile app), click the **Cast** icon, choose **PW VR Player**, and start playback. Supports remote Play/Pause/Seek/Stop, automatic external subtitle loading, and live Resume/Watched sync.

---

## 6. Local Files Tab (Drive & Folder Browser)

On Windows, the **Local Files** tab provides a fast two-column native filesystem browser:
- **Left Column (`Drives`):** Lists all accessible Windows drives (`C:\`, `D:\`, `E:\`, etc.) with active-drive highlighting. Click any drive to switch directly to it.
- **Right Column (`File / Folder List`):** Shows the current Windows path, an **Up** button (automatically disabled at drive root), and a scrollable list of subfolders (`📁`), supported video files (`🎬`), and `.jpg`/`.png` images (`🖼️`) with file sizes.
- **Persistent Scroll & Folder Memory:**
  - Automatically remembers your last browsed folder across restarts.
  - Remembers the scroll position of every visited folder — when you enter a subfolder and click **Up** (or switch tabs and come back), the list restores right to where you left off.
- **Auto Subtitles:** Opening any local video automatically loads a matching `.srt`, `.ass`, `.ssa`, or `.vtt` subtitle file in the same folder.

---

## 7. Stream URL Tab

![Stream URL Tab](screenshots/04_stream_url.png)

Play direct `http://`, `https://`, `.mp4`, `.mkv`, HLS `.m3u8`, DASH `.mpd`, `/stream` video URLs, or `.jpg`/`.png` image URLs.
- Supports both the floating **VR Soft Keyboard** (with `https://`, `http://`, `192.168.`, `.mp4`, `.m3u8`, `.mpd` shortcuts) and a physical keyboard.
- **History (N) ▾** stores your **last 5 played URLs** for instant replay.

---

## 8. Automatic 3D / VR Filename Detection

| Filename Keywords | Auto-Applied Setting |
| :--- | :--- |
| `fisheye`, `fish` | Projection: **VR180** → Mode: **Fisheye** |
| `180`, `vr180` | Projection: **VR180** → Mode: **EquiRect** |
| `360`, `vr360`, `equirect` | Projection: **VR360** → Mode: **EquiRect** |
| `curve`, `curved` | Projection: **Flat** → Mode: **Curve** |
| `sbs`, `lr`, `side-by-side`, `side_by_side` | Stereo Mode: **SBS** |
| `tb`, `ou`, `top-bottom`, `over_under`, `over-under` | Stereo Mode: **Top-Bottom** |
| `mono`, `2d` | Stereo Mode: **Mono** |

You can always override any detected setting manually on the **Player** tab.

---

## 9. Desktop Window, Mouse & Keyboard Controls

### Live Main UI Desktop Window (No VR Mirroring)
On Windows, OpenXR renders exclusively to your headset while the desktop window (`1280×760`) displays the **full live main UI** (**Player**, **Network**, **Local Files**, and **Stream URL**) instead of a VR eye mirror.
- **Full Mouse & Keyboard Control:** Click buttons, drag sliders, open dropdowns, scroll lists with the mouse wheel, and type directly into text inputs (SMB, Jellyfin, Stream URL) with your physical keyboard. Desktop mouse input automatically takes priority over active VR controllers so clicks never conflict.
- **VR Mouse Cursor & Auto Show/Hide:**
  - Moving your mouse **inside** the Windows desktop window automatically brings up the main UI in VR view and renders a crisp moving mouse cursor across the panel so you can operate it comfortably while wearing your headset.
  - Moving your mouse **outside** the desktop window hides the cursor immediately and hides the main UI in VR after **5 seconds** while a video is loaded (when no video is loaded, the main UI stays visible in VR).

### Desktop Keyboard Shortcuts

When no text input box is focused, these keyboard shortcuts work at any time on Windows:

| Key | Action |
| :--- | :--- |
| **`Space`** | Toggle Play / Pause |
| **`Left`** / **`Right`** | **Backward (`−10s`)** / **Forward (`+30s`)** |
| **`PgUp`** or **`Ctrl + Left`** | **Previous** video in folder |
| **`PgDn`** or **`Ctrl + Right`** | **Next** video in folder |
| **`Up`** / **`Down`** | Adjust **Subtitle Pos Y** (`+1°` / `−1°`, hold to move smoothly) |
| **`Esc`** | **Close Video** |
| **`Home`** | **Re-Center** video (or view if no video is loaded) |
| **`R`** | Re-Center View |
| **`H`** | Hide / Show UI Panel *(while a video is loaded)* |
| **`P`** | Toggle Passthrough / Dark Void |

*(When a visible text input such as SMB, Jellyfin, or Stream URL is focused, keyboard keys type directly into that field without triggering shortcuts.)*

---

## 10. Troubleshooting

- **Headset not detected / Desktop preview mode:** Make sure your VR headset is awake and your desired OpenXR runtime (Pimax Play, SteamVR, Quest Link, or Virtual Desktop) is set as the active Windows OpenXR runtime before launching `PWPlayer-Windows.exe`.
- **Missing `libmpv-2.dll` error:** Ensure all files from `PW-VR-Player-v1.3.0-Windows-x64.zip` were extracted together into the same directory as `PWPlayer-Windows.exe`.
- **Verify 8K Zero-Copy Mode:** When running with an active OpenXR headset, the diagnostic log prints `PWWinPlayer Vulkan-GL GPU zero-copy enabled (up to 8K / 4K per eye)`.
- **SMB share fails to list shares by IP alone:** Some Windows/NAS servers disable `net view` share enumeration. Enter the share name directly in the Server field (for example `192.168.1.50/Movies`).
- **Diagnostic Log:** Runtime OpenXR and playback logs are saved to:
  ```text
  %APPDATA%\Godot\app_userdata\PW Player\logs\godot.log
  ```
