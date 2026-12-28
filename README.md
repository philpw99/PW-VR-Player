<p align="center">
<img width="456" height="456" alt="PW VR Player Logo" src="https://github.com/user-attachments/assets/bcf720f3-3873-4366-99dd-a68a562134d4" />
</p>

**PW VR Player** is a standalone VR video player built for **Meta Quest 3** using **Godot 4.7**, **OpenXR Composition Layers**, and a custom native Android plugin powered by **Media3 ExoPlayer**, **FFmpeg audio decoding**, **SMBJ (SMB2/SMB3)**, **Jellyfin WebSocket Cast**, and an embedded **Android WebView**.

Video frames are decoded directly onto OpenXR hardware composition layers (`Quad`, `Cylinder`, and `Equirect`) at up to **8K** resolution for maximum clarity and low latency inside the headset.

> **New to PW VR Player?** See the **[Detailed User Guide](docs/USER_GUIDE.md)** for full instructions on controller buttons, hand-tracking gestures (including two-hand pinch to summon the hidden UI), every UI control, SMB/Jellyfin/Local/Stream playback, and WebView tips.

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
Scan and play videos stored directly on Meta Quest 3 storage (`/sdcard/Movies`, `Download`, `DCIM`, `Videos`) via Android MediaStore, with automatic matching subtitle loading.

![Local Files Tab](docs/screenshots/03_local_files.png)

### Stream URL
Play HTTP/HTTPS/HLS/DASH streams directly with a 5-entry URL history dropdown and a built-in VR soft keyboard featuring quick-entry shortcuts (`https://`, `http://`, `192.168.`, `.mp4`, `.m3u8`, `.mpd`).

![Stream URL Tab](docs/screenshots/04_stream_url.png)

### WebView
Resizable in-VR browser with **Flat / Curve** surface toggle, address bar history, dual-target soft keyboard (address bar & web page inputs), drag repositioning, and automatic interception of direct video links (`.mp4`, `.mkv`, `.mov`, `.m3u8`, `/stream`, etc.) to launch straight into the VR player.

![WebView](docs/screenshots/05_webview.png)

---

## Main Features

- **High-Clarity Direct OpenXR Video Rendering**
  - Renders directly onto `OpenXRCompositionLayerQuad`, `OpenXRCompositionLayerCylinder`, and `OpenXRCompositionLayerEquirect` surfaces at native resolution up to **8K** (with 1.5× overall XR supersampling).
  - **Projections & Modes:**
    - `Flat` → **Flat** / **Curve** (with `Full` 1:1 and `Half` 2:1 aspect options for Half-SBS/Half-TB 3D movies, plus adjustable `Size` and `Distance`).
    - `VR180` → **EquiRect** / **Fisheye**.
    - `VR360` → **EquiRect**.
  - **Stereo Modes:** `Mono`, `SBS` (Side-by-Side), `Top-Bottom` (with visual icons), plus `Swap Eyes`, with automatic filename format detection and persistent last-used settings.
- **Audio & Subtitle Support**
  - Hardware-accelerated video playback via **Android Media3 ExoPlayer 1.6.1** plus **Jellyfin Media3 FFmpeg Audio Decoder** for **DTS, DTS-HD, TrueHD, AC-3, E-AC-3, ALAC, and WMA**.
  - Always-visible **Sound Track** selector displaying `<Language> • <Codec> • <Channel Layout>`.
  - Full subtitle support for external `.srt` / `.ass` files (auto-loaded from matching SMB or local folders) and embedded text & **PGS / VobSub bitmap subtitles** — including automatic 3D SBS/TB PGS deduplication and 2:1 SBS aspect correction, 7-color text color picker (`White`, `Yellow`, `Green`, `Orange`, `Cyan`, `Magenta`, `Blue`), adjustable size, and `-80°` to `+80°` vertical positioning.
- **Media Sources & Built-in Browser**
  - **SMB2 / SMB3 Network Shares** via SMBJ + DCERPC share enumeration with local HTTP range-streaming proxy.
  - **Jellyfin WebSocket Cast & Sync** inside the **Network** tab — cast directly from Jellyfin web/mobile/WebView to **PW VR Player** with live Play/Pause/Seek/Stop control and Resume/Watched progress reporting.
  - **Local Quest Storage** via Android MediaStore + All Files Access fallback for external subtitle browsing.
  - **Direct Stream URLs** with 5-item history and VR soft keyboard.
  - **Integrated Native WebView** rendered via Android `VirtualDisplay` + `Presentation` onto either a **Flat** (`OpenXRCompositionLayerQuad`) or **Curved** (`OpenXRCompositionLayerCylinder`) surface, with resizable borders, HTML `<select>` compatibility, and one-click video link interception.
- **VR Ergonomics & Controls**
  - **Passthrough ON by default** (clears cleanly to passthrough when closing a video).
  - **Quest Controllers & Hand Tracking:** Quest controller meshes, tracked hand visuals, trigger/pinch UI interaction, click outside UI to hide, two-hand pinch to summon UI in hand-tracking mode.
  - **Quick Controls:** `A/X` for Play/Pause, thumbstick Left/Right for `-10s` / `+30s` seek (or browser Left/Right arrows in WebView), thumbstick Up/Down for list scrolling, and Grip button to drag the video screen or reposition the UI / WebView vertically (remembered across restarts).
- **Multilingual UI**
  - Instant UI switching between **English**, **中文 (Chinese)**, and **Español (Spanish)** with CJK system font support on Quest 3.

---

## Project Structure

```text
.
├── scenes/                     # Main OpenXR scene (main.tscn)
├── scripts/                    # GDScript player, VR UI, pointer/hand input, subtitles, i18n
├── android/build/
│   ├── build.gradle            # Media3 ExoPlayer, FFmpeg decoder, SMBJ & WebView dependencies
│   └── src/main/java/com/pwplayer/exo/
│       ├── PWExoPlayerPlugin.kt        # Godot Android plugin (ExoPlayer, audio/subs, SMB, battery)
│       ├── StereoSurfaceRenderer.kt    # OpenGL ES stereo/fisheye surface router
│       ├── SmbClientManager.kt         # SMB2/SMB3 share browser & HTTP range streaming server
│       └── WebViewManager.kt           # VirtualDisplay + Presentation native Android WebView
├── addons/godotopenxrvendors/  # Godot OpenXR Vendors plugin (Meta Quest passthrough & hand tracking)
├── docs/
│   ├── USER_GUIDE.md           # Detailed usage, controller buttons & hand gesture instructions
│   └── screenshots/            # UI screenshots displayed above
├── project.godot               # Godot 4.7 project configuration
└── export_presets.cfg          # Meta Quest 3 Android export preset
```

---

## Building for Meta Quest 3

### Prerequisites
- **Godot 4.7.2-stable** (with Android Export Templates installed)
- **Android SDK** (API 36 / minSdk 29) & **JDK 17**
- **Meta Quest 3** with Developer Mode & USB Debugging (`adb`) enabled

### Setup & Export
1. Clone this repository and open `project.godot` in **Godot 4.7.2**.
2. Godot's large template libraries (`android/build/libs/debug/godot-lib.template_debug.aar` and `release/godot-lib.template_release.aar`) are excluded from Git due to GitHub's 100 MB file limit. Copy those two `.aar` files from Godot 4.7.2's Android export template (`android_source.zip`) into `android/build/libs/debug/` and `android/build/libs/release/` (without overwriting `android/build/build.gradle` or `android/build/src/`).
3. Export the APK using the **Meta Quest 3** preset (`Project → Export → Meta Quest 3`) or via CLI:
   ```bash
   godot --headless --export-debug "Meta Quest 3" "builds/PWPlayer-Quest3.apk"
   ```
4. Install onto your Meta Quest 3:
   ```bash
   adb install -r builds/PWPlayer-Quest3.apk
   ```

---

## License

This project is licensed under the **GNU General Public License v3.0 (GPL-3.0)** — see the [LICENSE](LICENSE) file for details.
