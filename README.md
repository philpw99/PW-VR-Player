<p align="center">
  <strong>English</strong> | <a href="README_CN.md">简体中文</a>
</p>

<p align="center">
  <img width="900" height="270" alt="meta_hero_cover_3000x900" src="https://github.com/user-attachments/assets/bba9af9e-cdf7-4665-adf3-251583eb527a" />
</p>

**PW VR Player** is a **superfast, lightweight**, standalone multi-platform VR video & image player for **Meta Quest 3**, **Pico**, **Samsung Galaxy XR (Android XR)**, and **Windows OpenXR (PCVR)** built with **Godot 4.7** — with **no SteamVR required**.

- **Superfast & Lightweight:** Launches in seconds with a minimal, portable footprint (no installer, no background services, no bloat), direct hardware decoding, and ultra-low CPU/GPU overhead so your system stays cool and responsive even during 8K 60fps playback.
- **No SteamVR Required:** Talks directly to native **OpenXR** runtimes — launch straight into **Pimax OpenXR (Pimax Play)**, **Meta Quest Link / Air Link**, **Virtual Desktop (VDXR)**, or **Windows Mixed Reality** without installing or running SteamVR (and also works with SteamVR if you prefer), or run completely standalone on **Meta Quest 3**, **Pico**, or **Android XR**.
- **Standalone XR (Meta Quest 3 / Pico / Android XR):** Direct **OpenXR Composition Layers** (`Quad`, `Cylinder`, `Equirect`) at up to **8K** resolution, powered by a custom native Android plugin with **Media3 ExoPlayer**, **FFmpeg audio decoding**, **USB OTG external drive support** (exFAT / FAT32 / NTFS), **HEIC & Apple Spatial Photos**, **Frame Sequential 3D**, **DeoVR Alpha-Pack Passthrough** playback, **Quest 3 Boundary ON/OFF**, **SMBJ (SMB2/SMB3)**, **DLNA**, **Jellyfin & Emby WebSocket Cast**, optional **hand tracking** with expanded palm-menu sliders, standalone **3D Video Adjustments + Audio Delay**, **Kiosk Mode with 4-digit PIN**, and a **Flat/Curved WebView** browser.
- **Windows OpenXR (PCVR):** Native **libmpv GDExtension** (`PWWinPlayer`) with **NVDEC / D3D11VA** hardware decoding, **true Vulkan–OpenGL GPU-to-GPU zero-copy VRAM sharing**, **HEIC & Apple Spatial Photos**, **Frame Sequential 3D**, and **Audio Delay** for smooth **8K 60fps (true 4K per eye)** playback across **Pimax**, **Meta Quest Link**, **Virtual Desktop (VDXR)**, **WMR**, **Valve Index**, and **HTC Vive**, plus a live non-mirrored desktop UI window with edge-clamped VR mouse tracking, center Seek HUD, and full keyboard shortcuts.

> ### User Guides
> - **[Meta Quest 3 / Standalone XR User Guide](docs/USER_GUIDE_QUEST3.md)** — Sideloading, USB OTG, spatial photos, hand tracking, passthrough and safety boundaries, network playback, color profiles, WebView and Plex.
> - **[Windows OpenXR (PCVR) User Guide](docs/USER_GUIDE_WINDOWS.md)** — Setup, supported headsets, 4K-per-eye playback, file and network access, color profiles, desktop controls, WebView2, Plex and troubleshooting.
>
> See **[Changelog.txt](Changelog.txt)** for full **v1.7.0** release notes and download prebuilt packages (**Quest 3**, **Windows x64**, **Pico**, **Android XR**) on the **[Releases](https://github.com/philpw99/PW-VR-Player/releases)** page.

## What’s new in v1.7.0

> [!WARNING]
> **Pico and Android XR upgrades:** v1.7.0 switches from debug to production signing. Before uninstalling an older debug-signed build, record your settings and server details and back up app-private files. Uninstalling clears local app data. Then install the APK for your headset. Quest users can update in place.

- **One in-VR browser for standalone XR and Windows.** Choose **WebView** beside the tabs. **Size & Position** adjusts width, height, direction and distance independently. Opening WebView closes the current media.
- **Plex Web and optional native playback.** Choose **Apps → Open plex.tv** or enter your server’s `/web` URL. For native playback, select **Connect Plex** and enter the PIN at [plex.tv/link](https://plex.tv/link) on a phone or PC. This link is separate from browser sign-in and lasts until you disconnect or restart PW VR Player.
- **Picture controls.** Choose one of seven profiles and five color-space options, then fine-tune **Contrast** and **Gamma**. The Player tab groups related controls, and Network and Local Files share clearer selection highlights. Local Files also has larger checkbox targets.

**Windows:** Extract the full `PW-VR-Player-v1.7.0-Windows-x64.zip`, keeping `WebView2Loader.dll` beside the executable. WebView requires the **Microsoft Edge WebView2 Runtime**. The desktop still shows the main UI while mouse and keyboard input goes to the browser in your headset. The VR cursor turns gold at the edge if the mouse leaves the window. Press **Esc** to close WebView and return to the main UI.

---

## Screenshots

### Player
The `PW VR PLAYER v1.7.0` header has **Hide UI**, **Close Media** and **Re-Center** buttons. Grouped controls below it handle playback, projection, stereo mode and screen format. The footer shows media details and FPS, plus battery status on standalone headsets.

![Player Tab](docs/screenshots/01_player.png)

### Standalone 3D Video Adjustment Window
Use the independent right-side window to adjust the picture while the main UI is hidden. The live **ON / OFF** switch bypasses visual changes without resetting them. **Audio Delay** (`−1000 ms` to `+1000 ms`) stays active. The new controls are **Profile**, **Color Space**, **Contrast** and **Gamma**.

![Video Adjustment Window](docs/screenshots/07_adjustment.png)

### Kiosk Mode & 4-Digit PIN Keypad
Standalone 3D numeric keypad for locking the main UI in Kiosk Mode (with double-entry PIN confirmation when setting or changing your 4-digit PIN).

![Kiosk PIN Keypad](docs/screenshots/09_kiosk_pin.png)

### Network — SMB, DLNA, Jellyfin & Emby
Clean **Server List** + **`+`** modal dialog for adding Windows/NAS **SMB2/SMB3** shares, plus **DLNA** MediaServers — equipped with a unified file toolbar (**UP**, iconized **Images**, recursive **Search**, **Sort**, and multi-select **Modify** Copy/Move/Delete), cyan **`CC`** subtitle badges, and highlighted last-played video with a slim bottom red resume progress bar.

![Network SMB Panel](docs/screenshots/02_network.png)

### Network — Jellyfin & Emby Cast
Sign in once to connect via WebSocket API and appear in Jellyfin or Emby's Cast menu as **PW VR Player** — supporting remote Play/Pause/Seek/Stop, automatic external subtitle loading, and Resume/Watched progress sync.

![Network Jellyfin Panel](docs/screenshots/06_jellyfin.png)

### Local Files & USB OTG
Browse local folders, **USB OTG** external drives (exFAT / FAT32 / NTFS on Quest 3, Pico & Android XR), videos, `.jpg`/`.png`, and **`.heic`/`.heif` (including Apple Spatial Photos)** — with the unified **UP / Images / Search / Sort / Modify** toolbar, an automatic left **Storage** column for USB drives on Android or compact **Drives** column on Windows, **`CC`** subtitle badges, and highlighted last-played file with red resume bar.

![Local Files Tab](docs/screenshots/03_local_files.png)

### Stream URL
Play HTTP/HTTPS/HLS/DASH streams directly with a 5-entry URL history dropdown and a built-in VR soft keyboard featuring quick-entry shortcuts (`https://`, `http://`, `192.168.`, `.mp4`, `.m3u8`, `.mpd`).

![Stream URL Tab](docs/screenshots/04_stream_url.png)

### Help Tab
Built-in **User Guide** (opens language/platform-appropriate guide), **Button Map** (VR controller & hand gesture reference), **Key Map** (Windows shortcuts), **Change Log**, and **Privacy Claim**.

![Help Tab](docs/screenshots/08_help.png)

### WebView (Standalone XR & Windows OpenXR)
The independent **Flat / Curve** browser has a five-address history and a soft keyboard for the address bar or the web page. Drag an edge or corner to resize, or use **Size & Position** for precise adjustments. Supported direct links (`.mp4`, `.mkv`, `.m3u8`, `/stream`, etc.) can open in the native player.

With **Native playback** enabled, **Play / Resume** on a supported Plex movie or episode opens it in PW VR Player and reports progress to Plex. This requires a reachable server on the linked account and a directly playable single-file version. For multi-part titles, playlists, trailers or transcoding, turn off **Native playback** and use Plex Web.

![WebView](docs/screenshots/05_webview.png)

---

## Main Features

- **Superfast, Lightweight & No SteamVR Required**
  - **Portable & Instant Launch:** Zero installation or bloated background services — unpack and run on Windows (embedded single executable + native runtime DLLs) or sideload a single APK on Meta Quest 3, Pico, or Android XR.
  - **Native OpenXR Without SteamVR:** Runs directly on **Pimax OpenXR**, **Meta Quest Link / Air Link**, **Virtual Desktop (VDXR)**, and **WMR** with **no SteamVR required** (while still supporting SteamVR headsets such as Valve Index and HTC Vive).
- **High-Clarity 8K OpenXR Video Rendering & DeoVR Alpha-Pack**
  - **Standalone XR (Quest 3 / Pico / Android XR):** Direct `OpenXRCompositionLayerQuad`, `OpenXRCompositionLayerCylinder`, and `OpenXRCompositionLayerEquirect` decoding at up to **8K** with crisp `1.5×` UI rendering (FXAA disabled; MSAA toggled cleanly off during active video playback and `2×` when paused/idle).
  - **DeoVR Alpha-Pack Passthrough:** Native GLES shader unpacking for DeoVR's 6-segment corner alpha matte in VR180 Fisheye mode with alpha-first early-exit + edge-only 4-tap anti-aliasing at locked 72 FPS, automatic filename detection (`_alpha`, `-alpha`, `alphapack`, `alpha-pack`, `alpha_pack`), and adjustable room-anchored sphere distance (`0.60 m – 1.50 m`, default `0.80 m`).
  - **Windows OpenXR:** Native `libmpv` GDExtension with **NVDEC / D3D11VA** hardware decode and **true Vulkan–OpenGL GPU-to-GPU zero-copy VRAM sharing** (`VK_KHR_external_memory_win32` ↔ `GL_EXT_memory_object_win32`) for real-time **8K 60fps (true 4K per eye)** playback at `1.0` render multiplier, with automatic PBO fallback in non-XR mode.
  - **Projections, Stereo Modes & Spatial Photos:** `Flat` (Flat / Curve, Full 1:1 / Half 2:1, Size, Distance & vertical **Pos Y** `-60°..+60°`), `VR180` (EquiRect / Fisheye + Alpha Pack), `VR360` (EquiRect); `Mono`, `SBS`, `Top-Bottom`, **Frame Sequential 3D (`Frame Seq`)**, `Swap Eyes`, native **`.heic`/`.heif` & Apple Spatial Photos** (auto-stitched to Flat SBS 3D on Android & Windows), automatic filename format detection, and persistent last-used settings.
- **USB OTG External Storage *(Quest 3 / Pico / Android XR)***
  - Dual-path USB drive support: native Android `StorageManager` removable storage (Pico & Android XR) plus a zero-dependency pure-Kotlin Android USB Host (`UsbManager` / Bulk-Only SCSI + 4 MB LRU cache) engine for **Meta Quest 3** and fallback devices.
  - Supports **MBR / GPT / superfloppy** partitions with read-only **exFAT** (>4 GB VR movies), **FAT32** (full Long File Names), and **NTFS**, streaming directly into ExoPlayer with instant seeking, auto-subtitles, HEIC/image viewing, Search, Sort, one-tap **Grant Access**, and safe **Eject**.
- **Standalone 3D Video Adjustments & Audio Delay**
  - **Profiles:** Standard, Cinema, Vivid, Warm (Eye Care), Cool (Crisp), Shadow Boost and B&W. **Color Space:** Auto (sRGB), Rec.709 (2.4), DCI-P3 → sRGB, sRGB → DCI-P3 and Rec.2020 / HDR (SDR mapping, not native HDR output).
  - Adjust **Brightness**, **Contrast**, **Gamma**, **Hue**, **Saturation**, **H Offset** and **Zoom** with per-row resets. **Audio Delay** changes in 10 ms steps using an ExoPlayer video-clock offset on Android and `libmpv` `audio-delay` on Windows.
- **File Manager Toolbar & Cleaner SMB UI**
  - Unified toolbar across Local Files, SMB, and DLNA: **UP**, iconized **Images** toggle, recursive **Search** (with VR soft keyboard & jump-to-highlight), **Sort** (Name, Date, Size ascending/descending), and **Modify** (checkbox multi-select Copy, Move, and confirmed Delete on Local & SMB).
  - Cleaner SMB panel with a compact **Server List** and **`+`** modal Add Server dialog; highlighted last-played video row displays a slim inset **red bottom progress bar** indicating resume position.
- **Kiosk Mode & 4-Digit PIN Lock**
  - Lock the player with one click on **Kiosk**; first-time setup and **PIN** changes require entering your 4-digit PIN twice to confirm match. While locked, the main UI and hand-tracking palm menu cannot open until the correct 4-digit PIN is entered on the standalone 3D keypad.
- **Audio & Subtitle Support**
  - Full codec support (**DTS, DTS-HD, TrueHD, AC-3, E-AC-3, AAC, Opus, FLAC, ALAC, WMA**) via Media3 ExoPlayer + FFmpeg Audio Decoder on Android and `libmpv` on Windows, with an always-visible **Sound Track** selector and **Audio Delay** sync.
  - External `.srt` / `.ass` / `.ssa` / `.vtt` auto-loading and manual browsing, plus embedded text & **PGS / VobSub bitmap subtitles**, cyan **`CC`** file-list badges, 7-color popup dropdown picker, adjustable size, `-80°` to `+80°` vertical positioning, and a floating **Subtitle Y** degree badge whenever subtitle height changes.
- **Quest 3 Boundary Toggle, Hand Tracking, Windows PCVR Polish & Help Tab**
  - **Contextual Safety Boundary *(Quest 3)*:** Store-safe `Boundary: ON / OFF` toggle next to Passthrough (active only when Passthrough is ON), with a mandatory safety confirmation dialog every time switching Boundary from ON to OFF.
  - **Title Bar Dragging & Hide UI:** Grab the main UI title bar with a controller trigger or hand-tracking pinch to adjust UI height anytime, or click **Hide UI** in the header.
  - **Expanded Left-Hand Pinch Menu *(Quest 3 Hand Tracking)*:** Toggle **Hand Tracking: ON / OFF** explicitly; pinch-and-hold your left hand for transport controls plus 3 right-index-finger sliders (**Screen Size**, **Screen Y**, and **Subtitle Y**).
  - **Windows PCVR Polish:** Center-of-VR **Seek Progress HUD** when seeking with UI hidden, edge-clamped VR mouse cursor (gold when outside the desktop window) + visible cursors in Adjustments & PIN Pad, and updated shortcuts (`Esc` close WebView or toggle UI, `Enter` Maximize/Restore, `F1–F4` tabs, `Ctrl+Arrows` nudge UI/media, `Home`/`End` Re-Center).
  - **Built-in Help Tab & Multilingual UI:** One-tap **User Guide**, **Button Map**, **Key Map**, **Change Log**, and **Privacy Claim**; instant switching between **English**, **中文 (Chinese)**, and **Español (Spanish)**.

---

## Project Structure

```text
.
├── scenes/                     # Main OpenXR scene (main.tscn)
├── scripts/                    # Player, shared WebView UI, Plex client, adjustments, VR input, DLNA/Jellyfin/Emby, Windows stage, subtitles, i18n
├── addons/
│   ├── pw_win_player/          # Windows libmpv and WebView2 GDExtension (C++ source, build script, runtime DLLs)
│   └── godotopenxrvendors/     # Godot OpenXR Vendors plugin (Meta Quest, Pico & Android XR)
├── android/build/
│   ├── build.gradle            # Media3 ExoPlayer, FFmpeg decoder, SMBJ & WebView dependencies
│   └── src/main/java/com/pwplayer/exo/
│       ├── PWExoPlayerPlugin.kt        # Godot Android plugin (ExoPlayer, audio delay, subs, SMB, DLNA, USB OTG, HEIC, adjustments, battery)
│       ├── StereoSurfaceRenderer.kt    # OpenGL ES stereo/fisheye/Frame-Seq/Alpha-Pack & color-adjustment renderer
│       ├── UsbOtgManager.kt            # Android USB Host (Bulk-Only SCSI) & StorageManager OTG bridge + ExoPlayer DataSource
│       ├── UsbFilesystems.kt           # Pure-Kotlin MBR/GPT + exFAT/FAT32/NTFS filesystem parser
│       ├── HeicSpatialDecoder.kt       # Android HEIC & Apple Spatial Photo (stereo L+R) decoder
│       ├── SmbClientManager.kt         # SMB2/SMB3 share browser, file operations & HTTP range streaming server
│       └── WebViewManager.kt           # VirtualDisplay + Presentation native Android WebView
├── docs/
│   ├── USER_GUIDE_QUEST3.md      # Meta Quest 3 / Standalone XR user guide (EN)
│   ├── USER_GUIDE_QUEST3_CN.md   # Meta Quest 3 / Standalone XR user guide (ZH)
│   ├── USER_GUIDE_WINDOWS.md     # Windows OpenXR (PCVR) user guide (EN)
│   ├── USER_GUIDE_WINDOWS_CN.md  # Windows OpenXR (PCVR) user guide (ZH)
│   └── screenshots/              # Updated EN & ZH UI screenshots
├── Changelog.txt               # Version history & release notes (embedded in builds)
├── openxr_action_map.tres      # Multi-controller OpenXR action map (Touch, Index, Vive, WMR, Simple, Hand)
├── project.godot               # Godot 4.7 project configuration
└── export_presets.cfg          # Meta Quest 3, Windows Desktop, Pico & Android XR export presets
```

---

## Building from Source

### Meta Quest 3 / Pico / Android XR
- **Prerequisites:** Godot 4.7.2-stable (+ Android Export Templates), Android SDK (API 34/35 / minSdk 29), JDK 17.
- Copy `godot-lib.template_debug.aar` and `godot-lib.template_release.aar` from Godot 4.7.2's Android export template (`android_source.zip`) into `android/build/libs/debug/` and `android/build/libs/release/` (without overwriting `build.gradle` or `src/`).
- Configure a release signing keystore for each Android preset in Godot, then export the APK for your headset. The install command below uses the Quest 3 build:
  ```bash
  godot --headless --export-release "Meta Quest 3" "builds/PW-VR-Player-v1.7.0-Quest3.apk"
  godot --headless --export-release "Pico" "builds/PW-VR-Player-v1.7.0-Pico.apk"
  godot --headless --export-release "Android XR" "builds/PW-VR-Player-v1.7.0-AndroidXR.apk"
  adb install -r builds/PW-VR-Player-v1.7.0-Quest3.apk
  ```

### Windows OpenXR (PCVR)
- **Prerequisites:** Godot 4.7.2-stable (+ Windows Export Templates). Keep x64 `libmpv-2.dll` and `WebView2Loader.dll` in `addons/pw_win_player/bin/`. Install the Microsoft Edge WebView2 Runtime for browsing. To rebuild `pw_win_player.windows.x86_64.dll`, use MinGW64 `g++` and `addons/pw_win_player/src/build_windows.ps1`.
- Export:
  ```bash
  godot --headless --export-release "Windows Desktop" "builds/windows/PWPlayer-Windows.exe"
  ```

---

## License

This project is licensed under the **GNU General Public License v3.0 (GPL-3.0)** — see the [LICENSE](LICENSE) file for details.
