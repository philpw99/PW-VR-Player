<p align="center">
  <strong>English</strong> | <a href="USER_GUIDE_WINDOWS_CN.md">简体中文</a>
</p>

# PW VR Player — Windows OpenXR (PCVR) User Guide

Welcome to **PW VR Player** (**v1.6.0**) for **Windows OpenXR (PCVR)** — a **superfast, lightweight** VR media player with **no SteamVR required**. Powered by **Godot 4.7 Vulkan**, native **OpenXR**, and a native **libmpv** backend with **NVDEC / D3D11VA** hardware decoding and **true Vulkan–OpenGL GPU-to-GPU zero-copy VRAM sharing**, PW VR Player launches in seconds and plays up to **8K 60fps (true 4K per eye)** flat, curved, 3D (SBS, Top-Bottom, **Frame Sequential**), VR180, and VR360 videos as well as `.jpg`, `.png`, and **`.heic`/`.heif` (including Apple Spatial Photos)** smoothly across Windows PCVR headsets.

> Looking for the standalone headset version? See the **[Meta Quest 3 / Standalone XR User Guide](USER_GUIDE_QUEST3.md)**.

---

## Table of Contents

1. [System Requirements & Quick Start](#1-system-requirements--quick-start)
2. [Supported Headsets & Controller Controls](#2-supported-headsets--controller-controls)
3. [Header Bar, Tabs & Footer](#3-header-bar-tabs--footer)
4. [Player Tab Controls](#4-player-tab-controls)
5. [Standalone 3D Video Adjustment Window](#5-standalone-3d-video-adjustment-window)
6. [Kiosk Mode & 4-Digit PIN Lock](#6-kiosk-mode--4-digit-pin-lock)
7. [Network Tab — SMB, DLNA, Jellyfin & Emby](#7-network-tab--smb-dlna-jellyfin--emby)
8. [Local Files Tab (Drive & Folder Browser)](#8-local-files-tab-drive--folder-browser)
9. [Stream URL Tab](#9-stream-url-tab)
10. [Help Tab](#10-help-tab)
11. [Automatic 3D / VR Filename Detection](#11-automatic-3d--vr-filename-detection)
12. [Desktop Window, Mouse & Keyboard Controls](#12-desktop-window-mouse--keyboard-controls)
13. [Troubleshooting](#13-troubleshooting)

---

## 1. System Requirements & Quick Start

### Requirements
- **OS:** Windows 10 / Windows 11 (64-bit)
- **GPU:** Vulkan-capable GPU (NVIDIA RTX/GTX, AMD Radeon, or Intel Arc with hardware video decode — NVDEC / D3D11VA — and external memory interop)
- **OpenXR Runtime (No SteamVR Required):** Works directly with any native Windows OpenXR runtime — **Pimax Play (Pimax OpenXR)**, **Meta Quest Link / Air Link**, **Virtual Desktop (VDXR)**, or **Windows Mixed Reality** — with **no SteamVR needed** (and is also compatible with **SteamVR** for Valve Index or HTC Vive).

### Installation & Launch
1. Download **`PW-VR-Player-v1.6.0-Windows-x64.zip`** from the [GitHub Releases](https://github.com/philpw99/PW-VR-Player/releases) page.
2. Extract the portable archive into any folder (no installer required). Keep the bundled files together:
   - `PWPlayer-Windows.exe` *(embedded `.pck` — no separate `.pck` needed)*
   - `pw_win_player.windows.x86_64.dll`
   - `libmpv-2.dll`
   - `libgodotopenxrvendors.dll`
3. Make sure your VR headset is connected and your preferred **OpenXR runtime** is active.
4. Run **`PWPlayer-Windows.exe`**. The control panel floats directly in front of you inside VR, while the Windows desktop window displays the **full live main UI** (instead of a VR mirror) with full mouse & keyboard controls.

> [!NOTE]
> Android-only controls (**WebView**, **Hand Tracking**, and **Alpha Pack**) are intentionally hidden on Windows.

---

## 2. Supported Headsets & Controller Controls

Includes OpenXR interaction profiles for **Oculus / Meta Touch**, **Pimax Crystal / Crystal Light / Crystal Super**, **Valve Index Knuckles**, **HTC Vive / Pimax Sword**, **Windows Mixed Reality**, and **KHR Simple Controller**.

All controls work identically on **both Left and Right VR controllers**:

| Button / Input | Context | Action |
| :--- | :--- | :--- |
| **Aim / Point** | Always | Aims the laser ray. Cursor dot is **white** when hovering UI, **green** when clicking, and **amber** on the draggable title bar or while dragging. |
| **Trigger / Select** | Pointing **inside UI** *(main UI, Adjustment window, or PIN pad)* | Click buttons, drag sliders, tap text inputs, and drag scrollbars. |
| **Trigger / Select (Hold & Drag)** | Pointing at the **main UI title bar** | **Drags the main UI vertically up or down** (`-75°` to `+75°`) anytime, even while a video is playing (saved on release). |
| **Trigger / Select** | Pointing **outside UI** (empty space) | When UI is visible, hides it on press. When UI is hidden, **press and release** to show the UI *(or open the PIN pad in Kiosk mode)*. |
| **A / X** *(or Thumbstick / Trackpad Click)* | Anytime | **Play / Pause** the current video. |
| **B / Y** *(or Menu button on Vive/WMR)* | Anytime | **Re-Center View** — aligns video, main UI, and any open Adjustment/PIN windows horizontally in front of you. |
| **Grip / Squeeze** *(Hold & tilt up/down)* | **Video playing** | **Drags the video vertically** (`-80°` to `+80°` pitch) without shifting horizontal yaw. |
| **Grip / Squeeze** *(Hold & tilt up/down)* | **UI visible while no video is playing** | **Moves the UI panel vertically** along an arc (`-75°` to `+75°`). |
| **Thumbstick / Trackpad Up & Down** | UI visible | Smoothly **scrolls** the hovered list. |
| **Thumbstick / Trackpad Left & Right** | Video playback *(UI open or hidden)* | **Left** rewinds **−10 seconds**; **Right** skips forward **+30 seconds**. Hold to repeat. |

### Automatic Controller & UI Visibility
- **Controller Idle Auto-Hide (5 seconds):** While a video is playing, idle controllers disappear automatically after 5 seconds and wake immediately on any movement or button press.
- **Playback UI Auto-Hide (5 seconds):** After a video begins playback, the main UI hides automatically after 5 seconds of no input.
- **Always Visible When Idle:** Whenever no video is loaded (and not in Kiosk Mode), the main UI stays visible in VR on Windows.

---

## 3. Header Bar, Tabs & Footer

### Header Bar
- **App Title & Version** *(top-left)*: Enlarged **`PW VR PLAYER v1.6.0`** branding with the current media title below it.
- **Hide UI** *(with icon)*: Immediately hides the main UI panel (with a 1-second cooldown before desktop mouse movement wakes the UI again).
- **Close Media** *(with icon)*: Stops playback, saves the last video position, clears the stage and subtitles, and restores the main UI. Automatically **greyed out and disabled** when no media is loaded.
- **Re-Center** *(with icon)*: Moves the video directly in front of your current gaze (including up/down tilt); when no media is loaded, re-centers the main UI panel.
- **Quit** *(red button)*: Saves your playback position, cleanly shuts down `libmpv`, and exits.

### Tab Bar & Footer
- **Tabs:** **Player** • **Network** (`SMB`, `DLNA`, `Jellyfin`, `Emby`) • **Local Files** • **Stream URL** • **Help**.
- **Footer:** Live status/tips on the left; media resolution & codecs (e.g. `3840×2160 • HEVC • DTS`) and live **FPS** counter on the right.

---

## 4. Player Tab Controls

![Player Tab](screenshots/01_player.png)

### Hardware Decoding & True 4K-Per-Eye 8K Zero-Copy Playback
- Uses **libmpv** with **NVDEC / D3D11VA** hardware GPU decoding and **true GPU-to-GPU zero-copy VRAM sharing** (`VK_KHR_external_memory_win32` ↔ `GL_EXT_memory_object_win32`), supporting up to **8192 px** total width (**true 4K per eye**) at 60fps with zero CPU/PCIe copy.
- Uses a **`1.0` OpenXR render target multiplier** on Windows so your PCVR runtime controls supersampling directly.

### Timeline, Last-Video Resume, Transport & Sound Track
- **Timeline & Last-Video Resume:** Drag or click anywhere to seek. Automatically remembers the last played video's timestamp across Local Files, SMB, DLNA, and Stream URL and jumps back to it on replay.
- **⏮ Previous** / **−10s** / **▶ Play / ⏸ Pause** / **+30s** / **Next ⏭**, **Loop: OFF / ON**, **Speed** (`0.5x–2.0x`), and always-visible **Sound Track** selector (**DTS, DTS-HD, TrueHD, AC-3, E-AC-3, AAC, Opus, FLAC, ALAC, WMA**).

### Projection, Stereo Mode, Subtitles & Bottom Row
- **Projection & Stereo:** `Flat` (`Flat` / `Curve`, `Full` 1:1 / `Half` 2:1, `Size`, `Distance`, and vertical **`Pos Y`** `-60°` to `+60°`), `VR180` (`EquiRect` / `Fisheye`), `VR360` (`EquiRect`); `Mono`, `SBS`, `Top-Bottom`, **Frame Seq** *(Frame Sequential 3D)*, and `Swap Eyes`. Opening an **Apple HEIC Spatial Photo** (`.heic`/`.heif`) decodes both eyes natively via Win32 WIC and switches automatically to Flat + SBS 3D.
- **Subtitles:** Automatic external `.srt`/`.ass`/`.ssa`/`.vtt` loading plus embedded text & **PGS / VobSub** bitmap subtitles, **Size**, **Pos Y** (`-80°` to `+80°`, displaying a floating **Subtitle Y** degree badge whenever changed), and compact 7-color **Color** popup dropdown.
- **Bottom Row:** **Passthrough: ON / OFF**, **Adjustment** *(toggles the Adjustment window open or closed)*, right-aligned **Kiosk** & **PIN** buttons, and **Language** switcher (**English**, **中文**, **Español**).

---

## 5. Standalone 3D Video Adjustment Window

![Video Adjustment Window](screenshots/07_adjustment.png)

Click **Adjustment** to open (or close) an **independent right-side 3D window** (also mirrored as a floating right-side overlay on the Windows desktop window with a visible VR cursor inside). Remains open even when the main UI is hidden.
- **ON / OFF Switch** *(top bar)*: Instantly bypasses or re-enables all visual adjustment shaders on the fly without resetting your sliders.
- Real-time Vulkan shader controls for **Brightness** (`-50%..+50%`), **Hue** (`-180°..+180°`), **Saturation** (`0%..200%`), **H Offset** (`-10.0%..+10.0%`), and **Zoom** (`50%..200%`).
- **Audio Delay** (`-1000ms` to `+1000ms`, `10ms` steps, below the divider): Live `libmpv` `audio-delay` sync for Bluetooth headphones or out-of-sync streams (stays active independent of the visual shader switch).
- Every slider includes **`-`** and **`+`** step buttons plus a circular **Reset** icon on the right edge, alongside **Reset** All and **`✕`** Close in the header.

---

## 6. Kiosk Mode & 4-Digit PIN Lock

![Kiosk PIN Keypad](screenshots/09_kiosk_pin.png)

- Click **Kiosk** on the right edge of the Player tab to lock the main UI (works in both VR and the Windows desktop window).
- **First-time setup & PIN changes** require entering the new 4-digit PIN **twice** to confirm both match.
- While locked, attempting to open the main UI displays only the standalone **3D PIN Keypad** (supports VR pointer clicks, desktop mouse clicks, and physical keyboard `0`–`9`, `Backspace`, `Esc`). Click **PIN** anytime to verify your current PIN and set a new one.

---

## 7. Network Tab — SMB, DLNA, Jellyfin & Emby

### SMB Panel
![Network SMB Panel](screenshots/02_network.png)

- Async non-blocking native Windows UNC browsing (`\\server\share`, fast 2.5 s timeout) with a clean **Server List** + **`+`** **Add SMB Server** modal dialog.
- Unified file toolbar: **UP** icon, iconized **Images** toggle, recursive **Search** (jump-to-highlight), **Sort** (Name, Date, Size ascending/descending), and **Modify** (multi-select Copy, Move, confirmed Delete), plus cyan **`CC`** subtitle badges and highlighted **last played video** with a slim bottom **red resume bar**.

### DLNA Panel
- Automatic SSDP MediaServer discovery across local network interfaces, UPnP folder browsing with **UP**, **Images**, recursive **Search**, and **Sort** (`Modify` disabled on read-only DLNA), **`CC`** subtitle badges, and highlighted last-played file with red resume bar.

### Jellyfin & Emby Panels
![Network Jellyfin Panel](screenshots/06_jellyfin.png)

- Dedicated sub-tabs for **Jellyfin** and **Emby** with independent credentials, **Auto-Connect**, remote Cast playback as **PW VR Player**, external subtitle loading, and live Resume/Watched sync.

---

## 8. Local Files Tab (Drive & Folder Browser)

![Local Files Tab](screenshots/03_local_files.png)

- **Compact Left Column (`Drives`):** Narrow drive list with crisp hard-disk icons (`C:\`, `D:\`, `E:\`, etc.) and active-drive highlighting.
- **Right Column (`File / Folder List`):** Current path, unified toolbar (**UP**, **Images**, recursive **Search**, **Sort**, and multi-select **Modify** Copy/Move/Delete), folders (`📁`), videos (`🎬`), `.jpg`/`.png`/`.heic`/`.heif` images (`🖼️`), cyan **`CC`** badges on videos with matching subtitles, persistent per-folder scroll memory, and highlighted **last played video** with a slim bottom **red resume bar**.

---

## 9. Stream URL Tab

![Stream URL Tab](screenshots/04_stream_url.png)

Play direct `http://`, `https://`, `.mp4`, `.mkv`, HLS `.m3u8`, DASH `.mpd`, `/stream`, or image URLs with 5-entry **History**, VR soft keyboard, and physical keyboard typing.

---

## 10. Help Tab

![Help Tab](screenshots/08_help.png)

- **User Guide** — Opens this guide in your desktop browser in your active UI language.
- **Button Map** — VR controller reference.
- **Key Map** — Full Windows keyboard shortcut list.
- **Change Log** — Built-in `Changelog.txt` viewer.
- **Privacy Claim** — Offline/no-tracking privacy statement.

---

## 11. Automatic 3D / VR Filename Detection

| Filename Keywords | Auto-Applied Setting |
| :--- | :--- |
| `fisheye`, `fish` | Projection: **VR180** → Mode: **Fisheye** |
| `180`, `vr180` | Projection: **VR180** → Mode: **EquiRect** |
| `360`, `vr360`, `equirect` | Projection: **VR360** → Mode: **EquiRect** |
| `curve`, `curved` | Projection: **Flat** → Mode: **Curve** |
| `sbs`, `lr`, `side-by-side`, `side_by_side` | Stereo Mode: **SBS** |
| `tb`, `ou`, `top-bottom`, `over_under`, `over-under` | Stereo Mode: **Top-Bottom** |
| `frameseq`, `frame-seq`, `frame_seq`, `3d.fs`, `_fs.`, `-fs.` | Stereo Mode: **Frame Seq** *(Frame Sequential 3D)* |
| `mono`, `2d` | Stereo Mode: **Mono** |
| `.heic` / `.heif` *(Apple Spatial Photo)* | Automatically stitches Left+Right eyes → **Flat + SBS 3D** |

---

## 12. Desktop Window, Mouse & Keyboard Controls

- **Live Main UI Desktop Window & Edge-Clamped VR Mouse Cursor:** Displays the live UI (`1280×760`) instead of a VR mirror, with desktop mouse priority and visible VR mouse cursors inside the main UI, **Adjustment** window, and **PIN Keypad**. When your desktop mouse leaves the window area, the VR cursor stays visible pinned to the nearest window edge (tinted **gold**) and glides along the edge in sync with your OS cursor so you always know which way to move back.
- **Center-of-VR Seek Progress HUD:** When the main UI is hidden during video playback, seeking (via keyboard arrows or controller thumbstick) pops up a compact progress bar with current/total time in the center of your VR view and fades away automatically 1 second after seeking stops.
- **Hide UI Cooldown:** Clicking **Hide UI** hides the UI immediately and waits 1 second before desktop mouse movement can wake the UI again.

### Desktop Keyboard Shortcuts

| Key | Action |
| :--- | :--- |
| **`Space`** | Toggle Play / Pause |
| **`Left`** / **`Right`** | **Backward (`−10s`)** / **Forward (`+30s`)** *(shows center Seek HUD when UI is hidden)* |
| **`PgUp`** / **`PgDn`** | **Previous** / **Next** video in folder |
| **`Ctrl + Left`** / **`Ctrl + Right`** | Move **UI horizontally** when UI is visible; adjust **media horizontal position** when UI is hidden & media is loaded |
| **`Ctrl + Up`** / **`Ctrl + Down`** | Move **UI vertically** when UI is visible; adjust **media vertical position** when UI is hidden & media is loaded |
| **`Up`** / **`Down`** | Adjust **Subtitle Pos Y** (`+1°` / `−1°`, shows floating **Subtitle Y** badge) |
| **`Esc`** | **Hide / Show UI Panel** *(or close PIN Keypad when open)* |
| **`Enter`** | **Maximize / Restore** Windows desktop window |
| **`F1` / `F2` / `F3` / `F4`** | Switch directly to **Player** / **Network** / **Local Files** / **Help** tab |
| **`Home`** / **`End`** | **Re-Center** video *(or Re-Center UI when no media is loaded)* |
| **`R`** | Re-Center View & UI |
| **`H`** | Hide / Show UI Panel *(opens PIN Keypad in Kiosk Mode)* |
| **`P`** | Toggle Passthrough / Dark Void |
| **`0`–`9`**, **`Backspace`** | Enter digits when the **PIN Keypad** is open |

---

## 13. Troubleshooting

- **Headset not detected / Desktop preview mode:** Make sure your VR headset is awake and your desired OpenXR runtime (Pimax Play, SteamVR, Quest Link, or Virtual Desktop) is active before launching `PWPlayer-Windows.exe`.
- **Missing `libmpv-2.dll` error:** Ensure all files from `PW-VR-Player-v1.6.0-Windows-x64.zip` were extracted together into the same directory as `PWPlayer-Windows.exe`.
- **Verify 8K Zero-Copy Mode:** Check `%APPDATA%\Godot\app_userdata\PW Player\logs\godot.log` for `PWWinPlayer Vulkan-GL GPU zero-copy enabled (up to 8K / 4K per eye)`.
- **SMB share fails to list shares by IP alone:** Enter the share name directly in the Server field (e.g. `192.168.1.50/Movies`).
