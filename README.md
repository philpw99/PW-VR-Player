<p align="center">
  <strong>English</strong> | <a href="README_CN.md">简体中文</a>
</p>

<p align="center">
  <img width="900" height="270" alt="meta_hero_cover_3000x900" src="https://github.com/user-attachments/assets/bba9af9e-cdf7-4665-adf3-251583eb527a" />
</p>

**PW VR Player** is a **superfast, lightweight**, standalone dual-platform VR video & image player for **Meta Quest 3 (Android)** and **Windows OpenXR (PCVR)** built with **Godot 4.7** — with **no SteamVR required**.

- **Superfast & Lightweight:** Launches in seconds with a minimal, portable footprint (no installer, no background services, no bloat), direct hardware decoding, and ultra-low CPU/GPU overhead so your system stays cool and responsive even during 8K 60fps playback.
- **No SteamVR Required:** Talks directly to native **OpenXR** runtimes — launch straight into **Pimax OpenXR (Pimax Play)**, **Meta Quest Link / Air Link**, **Virtual Desktop (VDXR)**, or **Windows Mixed Reality** without installing or running SteamVR (and also works with SteamVR if you prefer), or run completely standalone on **Meta Quest 3**.
- **Meta Quest 3:** Direct **OpenXR Composition Layers** (`Quad`, `Cylinder`, `Equirect`) at up to **8K** resolution, powered by a custom native Android plugin with **Media3 ExoPlayer**, **FFmpeg audio decoding**, **SMBJ (SMB2/SMB3)**, **DLNA**, **Jellyfin WebSocket Cast**, **hand tracking**, and a **Flat/Curved WebView** browser.
- **Windows OpenXR (PCVR):** Native **libmpv GDExtension** (`PWWinPlayer`) with **NVDEC / D3D11VA** hardware decoding and **true Vulkan–OpenGL GPU-to-GPU zero-copy VRAM sharing** for smooth **8K 60fps (true 4K per eye)** playback across **Pimax**, **Meta Quest Link**, **Virtual Desktop (VDXR)**, **WMR**, **Valve Index**, and **HTC Vive**, plus a live non-mirrored desktop UI window with full mouse & keyboard controls.

> ### User Guides
> - **[Meta Quest 3 User Guide](docs/USER_GUIDE_QUEST3.md)** — Standalone Quest 3 setup, hand tracking & Left-Hand Pinch Quick Playback Menu, Quest Touch controls, SMB/Jellyfin/Local/Stream playback, and curved/flat WebView.
> - **[Windows OpenXR (PCVR) User Guide](docs/USER_GUIDE_WINDOWS.md)** — Windows PCVR setup, true 4K-per-eye GPU zero-copy, desktop window mouse/keyboard controls, supported controllers, Drive & Folder browser, SMB/Jellyfin/Stream playback, and troubleshooting.
>
> See **[Changelog.txt](Changelog.txt)** for full **v1.4.0** release notes and download prebuilt binaries on the **[Releases](https://github.com/philpw99/PW-VR-Player/releases)** page.

---

## Screenshots

### Player
Playback controls, speed selector, resolution/codec readout, always-visible Sound Track switcher, projection & stereo modes (with icons), subtitle controls & 7-color text color picker, compact screen size/distance sliders, battery & FPS monitor, and language switcher.

![Player Tab](docs/screenshots/01_player.png)

### Network — SMB
Browse Windows/NAS SMB2 & SMB3 shares directly inside VR, save previous servers, remember folder scroll positions, and stream videos over LAN with automatic matching subtitle detection.

![Network SMB Panel](docs/screenshots/02_network.png)

### Network — Jellyfin Cast
Sign in once to connect via the Jellyfin WebSocket API and appear in Jellyfin's Cast menu as **PW VR Player** — supporting remote Play/Pause/Seek/Stop, automatic external subtitle loading, and Resume/Watched progress sync.

![Network Jellyfin Panel](docs/screenshots/06_jellyfin.png)

### Local Files
Browse local folders, videos, and `.jpg`/`.png` images — with a directory & file browser (**UP** navigation and persistent folder/scroll memory) on Meta Quest 3 and a two-column **Drive & Folder Browser** on Windows, both with automatic matching subtitle loading.

![Local Files Tab](docs/screenshots/03_local_files.png)

### Stream URL
Play HTTP/HTTPS/HLS/DASH streams directly with a 5-entry URL history dropdown and a built-in VR soft keyboard featuring quick-entry shortcuts (`https://`, `http://`, `192.168.`, `.mp4`, `.m3u8`, `.mpd`).

![Stream URL Tab](docs/screenshots/04_stream_url.png)

### WebView *(Meta Quest 3)*
Resizable in-VR browser with **Flat / Curve** surface toggle, address bar history, dual-target soft keyboard (address bar & web page inputs), drag repositioning, and automatic interception of direct video links (`.mp4`, `.mkv`, `.mov`, `.m3u8`, `/stream`, etc.) to launch straight into the VR player.

![WebView](docs/screenshots/05_webview.png)

---

## Main Features

- **Superfast, Lightweight & No SteamVR Required**
  - **Portable & Instant Launch:** Zero installation or bloated background services — unpack and run on Windows (embedded single executable + native runtime DLLs) or sideload a single APK on Meta Quest 3.
  - **Native OpenXR Without SteamVR:** Runs directly on **Pimax OpenXR**, **Meta Quest Link / Air Link**, **Virtual Desktop (VDXR)**, and **WMR** with **no SteamVR required** (while still supporting SteamVR headsets such as Valve Index and HTC Vive).
- **High-Clarity 8K OpenXR Video Rendering**
  - **Meta Quest 3:** Direct `OpenXRCompositionLayerQuad`, `OpenXRCompositionLayerCylinder`, and `OpenXRCompositionLayerEquirect` decoding at up to **8K** with 1.5× overall XR supersampling.
  - **Windows OpenXR:** Native `libmpv` GDExtension with **NVDEC / D3D11VA** hardware decode and **true Vulkan–OpenGL GPU-to-GPU zero-copy VRAM sharing** (`VK_KHR_external_memory_win32` ↔ `GL_EXT_memory_object_win32`) for real-time **8K 60fps (true 4K per eye)** playback at `1.0` render multiplier, with automatic PBO fallback in non-XR mode.
  - **Projections & Modes:**
    - `Flat` → **Flat** / **Curve** (with `Full` 1:1 and `Half` 2:1 aspect options for Half-SBS/Half-TB 3D movies, plus adjustable `Size` and `Distance`).
    - `VR180` → **EquiRect** / **Fisheye**.
    - `VR360` → **EquiRect**.
  - **Stereo Modes:** `Mono`, `SBS` (Side-by-Side), `Top-Bottom` (with visual icons), plus `Swap Eyes`, automatic filename format detection, and persistent last-used settings.
- **Audio & Subtitle Support**
  - Full codec support (**DTS, DTS-HD, TrueHD, AC-3, E-AC-3, AAC, Opus, FLAC, ALAC, WMA**) via Media3 ExoPlayer + FFmpeg Audio Decoder on Quest 3 and `libmpv` on Windows.
  - Always-visible **Sound Track** selector displaying `<Language> • <Codec> • <Channel Layout>`.
  - External `.srt` / `.ass` / `.ssa` / `.vtt` auto-loading and manual browsing, plus embedded text & **PGS / VobSub bitmap subtitles** (with 2:1 SBS aspect correction and deduplication), 7-color text color picker (`White`, `Yellow`, `Green`, `Orange`, `Cyan`, `Magenta`, `Blue`), adjustable size, and `-80°` to `+80°` vertical positioning.
- **Media Sources & Built-in Browser**
  - **SMB2 / SMB3 Network Shares** (SMBJ + local proxy on Quest 3; async non-blocking native UNC with 2.5 s timeout on Windows) with saved servers and per-folder scroll memory.
  - **Jellyfin WebSocket Cast & Sync** inside the **Network** tab — cast directly from Jellyfin web/mobile/WebView to **PW VR Player** with remote Play/Pause/Seek/Stop and Resume/Watched progress sync.
  - **Local Files:** Quest MediaStore scanner on Quest 3; two-column **Drive & Folder Browser** with **Up** navigation and persistent scroll memory on Windows.
  - **Direct Stream URLs** with 5-item history and VR soft keyboard.
  - **Integrated Native WebView** *(Quest 3)* with **Flat / Curve** surface toggle, resizable borders, dual-target soft keyboard, and one-click video link interception.
- **VR Ergonomics, Controllers & Hand Tracking**
  - **Passthrough ON by default** (clears cleanly to passthrough when closing a video).
  - **Quest 3 Hand Tracking & Left-Hand Pinch Playback Menu:** Tracked hand visuals, single-hand pinch UI clicks, both-hand pinch to summon hidden main UI, plus a compact 3-row **Left-Hand Pinch Quick Playback Menu** (top tactile time seek bar; Prev / `-10s` / Play-Pause / `+30s` / Next in folder; Passthrough / Center / Show UI) operated directly with your right index finger.
  - **Cross-Platform VR Controllers & Windows Desktop Control:** Supports Meta Touch, Pimax, Valve Index, HTC Vive, WMR, and KHR Simple Controller — `A/X` Play/Pause, `B/Y` Re-Center, thumbstick Left/Right seek (`-10s`/`+30s`), thumbstick Up/Down scroll, vertical-only **Grip** drag, **Previous / Next** folder buttons on the main UI, 5-second playback UI auto-hide, and 5-second Windows controller idle auto-hide. On Windows, the desktop window shows the full live main UI (no VR mirroring) with mouse priority, moving VR cursor, 5-second mouse-exit UI hide, and full keyboard shortcuts (`Left`/`Right`, `PgUp`/`Ctrl+Left`, `PgDn`/`Ctrl+Right`, `Up`/`Down`, `Esc`, `Home`).
- **Multilingual UI**
  - Instant switching between **English**, **中文 (Chinese)**, and **Español (Spanish)**.

---

## Project Structure

```text
.
├── scenes/                     # Main OpenXR scene (main.tscn)
├── scripts/                    # GDScript player, VR UI, pointer/hand input, palm menu, Windows stage/bridge, subtitles, i18n
├── addons/
│   ├── pw_win_player/          # Native Windows libmpv GDExtension (C++ source, build script, Windows DLL)
│   └── godotopenxrvendors/     # Godot OpenXR Vendors plugin (Meta Quest passthrough & hand tracking)
├── android/build/
│   ├── build.gradle            # Media3 ExoPlayer, FFmpeg decoder, SMBJ & WebView dependencies
│   └── src/main/java/com/pwplayer/exo/
│       ├── PWExoPlayerPlugin.kt        # Godot Android plugin (ExoPlayer, audio/subs, SMB, battery)
│       ├── StereoSurfaceRenderer.kt    # OpenGL ES stereo/fisheye surface router
│       ├── SmbClientManager.kt         # SMB2/SMB3 share browser & HTTP range streaming server
│       └── WebViewManager.kt           # VirtualDisplay + Presentation native Android WebView
├── docs/
│   ├── USER_GUIDE_QUEST3.md    # Meta Quest 3 user guide
│   ├── USER_GUIDE_WINDOWS.md   # Windows OpenXR (PCVR) user guide
│   └── screenshots/            # UI screenshots displayed above
├── Changelog.txt               # Version history & release notes
├── openxr_action_map.tres      # Multi-controller OpenXR action map (Touch, Index, Vive, WMR, Simple, Hand)
├── project.godot               # Godot 4.7 project configuration
└── export_presets.cfg          # Meta Quest 3 (Android) & Windows Desktop export presets
```

---

## Building from Source

### Meta Quest 3 (Android)
- **Prerequisites:** Godot 4.7.2-stable (+ Android Export Templates), Android SDK (API 36 / minSdk 29), JDK 17, Meta Quest 3 with USB Debugging enabled.
- Copy `godot-lib.template_debug.aar` and `godot-lib.template_release.aar` from Godot 4.7.2's Android export template (`android_source.zip`) into `android/build/libs/debug/` and `android/build/libs/release/` (without overwriting `build.gradle` or `src/`).
- Export & install:
  ```bash
  godot --headless --export-debug "Meta Quest 3" "builds/PWPlayer-Quest3.apk"
  adb install -r builds/PWPlayer-Quest3.apk
  ```

### Windows OpenXR (PCVR)
- **Prerequisites:** Godot 4.7.2-stable (+ Windows Export Templates), `libmpv-2.dll` (x86_64, placed in `addons/pw_win_player/bin/`), and MinGW64 `g++` if rebuilding `pw_win_player.windows.x86_64.dll` via `addons/pw_win_player/src/build_windows.ps1`.
- Export:
  ```bash
  godot --headless --export-release "Windows Desktop" "builds/windows/PWPlayer-Windows.exe"
  ```

---

## License

This project is licensed under the **GNU General Public License v3.0 (GPL-3.0)** — see the [LICENSE](LICENSE) file for details.
