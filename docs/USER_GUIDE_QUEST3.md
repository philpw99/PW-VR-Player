<p align="center">
  <strong>English</strong> | <a href="USER_GUIDE_QUEST3_CN.md">简体中文</a>
</p>

# PW VR Player — Meta Quest 3 / Standalone XR User Guide

> [!WARNING]
> **Upgrading Pico or Android XR to v1.7.0:** The production signing key has replaced the old debug key. Before uninstalling the old build, note your settings and server details and back up files in app-private storage. Uninstalling clears app data, including playback history. Install the matching APK after removal. On Quest, update in place as usual.

Welcome to **PW VR Player** (**v1.7.0**) for **Meta Quest 3 / 2 / Pro**, **Pico**, and **Samsung Galaxy XR (Android XR)**. This guide covers installation, **USB OTG external drives** (exFAT / FAT32 / NTFS), **HEIC & Apple Spatial Photos**, **Frame Sequential 3D**, **DeoVR Alpha-Pack Passthrough**, **Quest 3 Boundary ON/OFF**, the **WebView** browser with optional Plex playback, **color profiles & Audio Delay**, **Kiosk Mode & 4-Digit PIN**, **Hand Tracking** (with expanded Left-Hand Pinch Menu sliders), VR controller & title-bar drag controls, the unified **File Manager Toolbar** (Search, Sort, Modify), every UI tab, and automatic format detection.

> Looking for the PCVR version? See the **[Windows OpenXR User Guide](USER_GUIDE_WINDOWS.md)**.

---

## Table of Contents

1. [Installation & Quick Start](#1-installation--quick-start)
2. [Hand Tracking & Quick Playback Menu](#2-hand-tracking--quick-playback-menu)
3. [VR Controller Controls](#3-vr-controller-controls)
4. [Header Bar, Tabs & Footer](#4-header-bar-tabs--footer)
5. [Player Tab Controls & DeoVR Alpha-Pack](#5-player-tab-controls--deovr-alpha-pack)
6. [Standalone 3D Video Adjustment Window](#6-standalone-3d-video-adjustment-window)
7. [Kiosk Mode & 4-Digit PIN Lock](#7-kiosk-mode--4-digit-pin-lock)
8. [Network Tab — SMB, DLNA, Jellyfin & Emby](#8-network-tab--smb-dlna-jellyfin--emby)
9. [Local Files Tab & USB OTG Drives](#9-local-files-tab--usb-otg-drives)
10. [Stream URL Tab](#10-stream-url-tab)
11. [Help Tab](#11-help-tab)
12. [WebView (In-VR Browser)](#12-webview-in-vr-browser)
    - [Plex Web and native playback](#plex-web-and-native-playback)
13. [Automatic 3D / VR Filename Detection](#13-automatic-3d--vr-filename-detection)

---

## 1. Installation & Quick Start

1. Download the APK for your headset from the [GitHub Releases](https://github.com/philpw99/PW-VR-Player/releases) page:
   - **Meta Quest 3 / 2 / Pro:** `PW-VR-Player-v1.7.0-Quest3.apk`
   - **Pico:** `PW-VR-Player-v1.7.0-Pico.apk`
   - **Samsung Galaxy XR / Android XR:** `PW-VR-Player-v1.7.0-AndroidXR.apk`
2. Sideload the matching APK with SideQuest or ADB. On Quest, for example, run `adb install -r PW-VR-Player-v1.7.0-Quest3.apk`, then launch **PW VR Player** from **App Library → Unknown Sources**. On Pico or Android XR, use the corresponding filename above and follow the signing-change warning before upgrading.
3. By default, **Passthrough is ON** and the main control panel floats directly in front of you.
4. Pick a media source from the top tab strip:
   - **Network** — Browse Windows/NAS **SMB** shares, discover **DLNA** MediaServers, or connect **Jellyfin** / **Emby** for remote casting.
   - **Local Files** — Browse folders, **USB OTG** external drives, videos, `.jpg`/`.png`, and **`.heic`/`.heif` Spatial Photos**.
   - **Stream URL** — Open a direct HTTP/HTTPS/HLS/DASH video or image URL.
   - **WebView** — Browse in VR, open supported video links or connect Plex. Opening WebView closes the current media.
5. Hide or show the main UI while watching:
   - **Auto-Hide (5 seconds):** After a video begins playback, if there is no controller button press or hand pinch for **5 seconds**, the main UI hides automatically.
   - **Controllers:** Pull the **Index Trigger** in empty space outside the UI to hide it; when hidden, press **and release** the trigger to bring the UI back (waiting for full release ensures UI buttons are never accidentally clicked on open).
   - **Hand Tracking:** Enable **Hand Tracking: ON** on the Player tab first. Single-hand pinch outside the UI hides it; **both-hands pinch + release** hides the UI while media is playing and shows it when hidden.

---

## 2. Hand Tracking & Quick Playback Menu

Hand tracking is controlled explicitly via the **Hand Tracking: ON / OFF** toggle on the **Player** tab (defaults to **OFF** so controllers never unexpectedly switch to hand mode; saved across restarts). When turned **ON**, set down your controllers and hold up your hands to switch to optical hand tracking.

### Core Hand Gestures

| Gesture | Where / When | What It Does |
| :--- | :--- | :--- |
| **Point Hand** | Aiming at any UI window | Shows the cyan laser pointer and cursor dot on the main UI, right-side Video Adjustment window, PIN keypad, or WebView resize borders. |
| **Single-Hand Pinch** *(thumb + index finger)* | Pointing **inside** a UI window | Click buttons, type on VR keyboards/PIN keypad, drag sliders, drag scrollbars, and tap/drag inside WebView. |
| **Single-Hand Pinch & Drag on Title Bar** | Pointing at the **main UI title bar** *(cursor turns amber)* | **Drags the main UI vertically up or down** (`-75°` to `+75°`) even while media is playing (saved automatically on release). |
| **Single-Hand Pinch & Drag on WebView Border** | Pointing at a **WebView edge or corner** *(cursor turns cyan)* | Resizes the WebView window; size is saved automatically on release. |
| **Single-Hand Pinch** | Pointing **outside** the UI *(while main UI is visible)* | **Hides the main UI panel** for unobstructed viewing. |
| **Left-Hand Pinch & Hold** | Anytime *(when not in Kiosk mode and left hand is not hovering UI)* | Opens the compact **Quick Playback Control Menu** right above your left hand; poke or scrub controls directly with your **right index fingertip**. |
| **Both-Hand Pinch & Release** | **UI visible + video/image playing** → **Hides UI**<br>**UI hidden** → **Shows UI** *(or PIN pad in Kiosk mode)* | Toggles the main UI cleanly on release without clicking buttons. |

### Left-Hand Pinch Quick Playback Menu

While watching a video with Hand Tracking **ON**, **pinch and hold with your left hand** to float a compact tactile playback dock near your hand. Approach with your **right index finger** to poke buttons or drag sliders directly. Release your left pinch to dismiss the menu.

| Row | Controls | Function |
| :--- | :--- | :--- |
| **Row 1 (Top)** | **Time Readout + Seeking Bar** | Shows `MM:SS / MM:SS`. Touch and slide your right index finger horizontally across the bar to scrub live; pull back to commit the seek. |
| **Row 2 (Middle)** | **`⏮ Prev`** • **`⏪ -10s`** • **`▶ / ⏸`** • **`⏩ +30s`** • **`⏭ Next`** | Open previous/next media in the same folder, seek backward 10s / forward 30s, or toggle Play/Pause. |
| **Row 3** | **`Passthrough`** • **`Center`** • **`Show UI`** | Toggle Passthrough ON/OFF, recenter video & UI to your gaze, or open the full main UI. |
| **Row 4 (Sliders)** | **`Screen Size`** • **`Screen Y`** • **`Subtitle Y`** | Tactile right-index-finger sliders: **Screen Size** adjusts flat screen scale (`0.6–2.0`, Flat videos only); **Screen Y** adjusts vertical elevation (`-60°..+60°`, **always active** across all projections); **Subtitle Y** adjusts subtitle height (`-80°..+80°`, active when subtitles are loaded, displaying the floating **Subtitle Y** degree badge). |

---

## 3. VR Controller Controls

All controller bindings work identically on **both Left and Right VR controllers**:

| Button / Input | Context | Action |
| :--- | :--- | :--- |
| **Aim / Point** | Always | Aims the pointer ray. Cursor dot is **white** when hovering UI, **green** when clicking, **amber** on the draggable title bar or while dragging, and **cyan** on WebView resize borders. |
| **Index Trigger** | Pointing **inside UI** *(main UI, Adjustment window, or PIN pad)* | Click buttons, drag sliders, tap input fields, drag scrollbars, or interact with WebView pages. |
| **Index Trigger (Hold & Drag)** | Pointing at the **main UI title bar** | **Drags the main UI vertically up or down** (`-75°` to `+75°`) anytime, even during playback (saved on release). |
| **Index Trigger (Hold & Drag)** | Pointing at **WebView border/corner** | Resizes the WebView window. |
| **Index Trigger** | Pointing **outside UI** (empty space) | When UI is visible, hides it on press. When UI is hidden, **press and release** to show the UI *(or open the PIN pad in Kiosk mode)*. |
| **A** *(Right)* / **X** *(Left)* *(or Thumbstick Click)* | Anytime | **Play / Pause** the current video. |
| **B** *(Right)* / **Y** *(Left)* | Anytime | **Re-Center View** — aligns video, main UI, and any open Adjustment/PIN windows in front of you. |
| **Grip / Squeeze** *(Hold & tilt up/down)* | **Video playing** | **Drags the video vertically** (`-80°` to `+80°` pitch) without shifting horizontal yaw. |
| **Grip / Squeeze** *(Hold & tilt up/down)* | **WebView open**, OR **UI visible while no video is playing** | **Moves the UI / WebView vertically** along an arc (`-75°` to `+75°`). |
| **Thumbstick Up / Down** | UI visible or WebView open | Smoothly **scrolls** the hovered list or WebView page. |
| **Thumbstick Left / Right** | Video playback *(UI open or hidden)* | **Left** rewinds **−10 seconds**; **Right** skips forward **+30 seconds**. Hold to repeat. |

---

## 4. Header Bar, Tabs & Footer

### Header Bar
- **App Title & Version** *(top-left)*: Enlarged **`PW VR PLAYER v1.7.0`** branding with the current media title directly below it.
- **Hide UI** *(with icon)*: Immediately hides the main UI panel for unobstructed viewing.
- **Close Media** *(with icon)*: Stops playback, saves the last video position, clears video/image layers and subtitles, and restores **Passthrough: ON**. Automatically **greyed out and disabled** whenever no media is loaded.
- **Re-Center** *(with icon)*: Centers the video directly in front of your current gaze (including up/down tilt—ideal when reclining); when no media is loaded, re-centers the main UI panel.
- **Quit** *(red button)*: Saves your playback position, cleanly shuts down ExoPlayer/WebView, and exits.

### Connected Tab Panels + WebView Button
- **Player** • **Network** • **Local Files** • **Stream URL** • **Help** appear as connected folder-style panels, with the standalone **WebView** button on the right.
- The Player tab groups transport, projection and stereo buttons into rows. **Network** and **Local Files** use the same list styling, with clearer hover and selection highlights. Local Files also has larger checkbox targets for multi-select.

### Footer Bar
- **Status / Tip Area** *(bottom-left)*: Control hints and live playback/connection status.
- **Media Resolution & Codecs** *(bottom-right)*: Displays active resolution, video codec, and audio codec (e.g. `3840×2160 • HEVC • DTS`).
- **Battery Icon & Percentage** *(bottom-right)*: Shows headset battery (`+` while charging; amber ≤30%, red ≤15%).
- **FPS Counter** *(far bottom-right)*: Live rendering frame rate.

---

## 5. Player Tab Controls & DeoVR Alpha-Pack

![Player Tab](screenshots/01_player.png)

### Timeline, Transport & Last-Video Resume
- **Timeline Seek Bar**: Drag or click anywhere to seek; elapsed and total time appear on the right.
- **Last-Video Resume**: Automatically remembers the last played video's timestamp across Local Files, SMB, DLNA, and Stream URL. Replaying that same video jumps right back to where you left off (playing a different video replaces the remembered entry, and viewing images does not erase it).
- **⏮ Previous** / **−10s** / **▶ Play / ⏸ Pause** / **+30s** / **Next ⏭**: Core transport controls (**Previous / Next** cycle through the current folder).
- **Loop: OFF / ON** & **Speed** (`0.5x`, `1.0x`, `1.25x`, `1.5x`, `2.0x`).
- **Sound Track**: Always-visible selector (`<Language> • <Codec> • <Channel Layout>`) supporting **DTS, DTS-HD, TrueHD, AC-3, E-AC-3, AAC, Opus, FLAC, ALAC, and WMA**.

### Projection, Mode, DeoVR Alpha-Pack & Stereo Mode
- **Projection & Mode**:
  - **Flat** → **Flat** / **Curve** (with `Full` 1:1 / `Half` 2:1, `Size` `0.6–2.0`, `Distance` `1.6m–7.5m`, and vertical **`Pos Y`** `-60°` to `+60°`).
  - **VR180** → **EquiRect** / **Fisheye**.
  - **VR360** → **EquiRect**.
- **Alpha Pack** *(right-aligned on the Projection/Mode row; appears automatically on Android whenever **VR180 + Fisheye** is selected)*:
  - Unpacks DeoVR's 40%-scaled 6-segment red-channel alpha matte in a native GLES shader and composites the subject directly over **Quest 3 Passthrough** at a locked **72 FPS** (alpha-first early-exit + edge-only 4-tap anti-aliasing).
  - Auto-enables when the filename contains `_alpha`, `-alpha`, `alphapack`, `alpha-pack`, or `alpha_pack`.
  - Unlocks the **Distance** slider (`0.60m – 1.50m`, default `0.80m`) so the cutout subject stays naturally room-anchored during 6DoF head movement without clipping UI, hands, or subtitles.
- **Stereo Mode**: **Mono**, **SBS**, **Top-Bottom**, **Frame Seq** *(Frame Sequential 3D)*, and **Swap Eyes**.

### Subtitles
- Matching external subtitles (`.srt`, `.ass`, `.ssa`, `.vtt`) load automatically; embedded text and **PGS / VobSub bitmap subtitles** are supported.
- **Sub: ON / OFF**, **Sub Track (N)**, **Load Sub**, **Size** (`0.5×–2.0×`), **Pos Y** (`-80°` to `+80°`, displays a floating **Subtitle Y** degree badge whenever changed), and a compact **Color** popup dropdown with 7 color swatches (`White`, `Yellow`, `Green`, `Orange`, `Cyan`, `Magenta`, `Blue`).

### Bottom Control Row, Boundary Toggle & Language
- **Passthrough: ON / OFF**: Toggle color passthrough vs dark cinema void.
- **Boundary: ON / OFF** *(Quest 3)*: Uses Meta's Store-safe `XR_META_boundary_visibility` extension to suppress the Quest Guardian boundary while **Passthrough is ON** (greyed out when Passthrough is OFF; preference persisted across sessions). Every time you switch **Boundary** from **ON** to **OFF**, a **safety warning confirmation dialog** appears — Boundary only turns OFF after clicking **`OK, I understand.`** (clicking `Cancel` or `✕` keeps Boundary ON).
- **Hand Tracking: ON / OFF**: Enable or disable optical hand tracking and the palm quick menu.
- **Adjustment**: Opens/closes the independent right-side **3D Video Adjustment** window.
- **Kiosk** & **PIN** *(right edge)*: Lock the player in Kiosk Mode or set/change your 4-digit PIN.
- **Language** *(bottom-right)*: Instant switching between **English**, **中文 (Chinese)**, and **Español (Spanish)**.

---

## 6. Standalone 3D Video Adjustment Window

![Video Adjustment Window](screenshots/07_adjustment.png)

Click **Adjustment** on the Player tab to open an **independent 3D window on the right side of your view**. Because it is separate from the main UI, you can hide the main UI (or switch tabs) while keeping Adjustments open to fine-tune the live video unobstructed.

- **ON / OFF Switch** *(top bar)*: Instantly bypasses or re-enables all visual adjustment shaders on the fly so you can A/B compare without losing your slider values.
- **Profile:** Use ◀ / ▶ to cycle, or select the name to open the list. Choose **Standard**, **Cinema**, **Vivid**, **Warm (Eye Care)**, **Cool (Crisp)**, **Shadow Boost**, or **B&W**. Try Shadow Boost if detail disappears in dark scenes.
- **Color Space:** Start with **Auto (sRGB)**. Other options are **Rec.709 (2.4)**, **DCI-P3 → sRGB**, **sRGB → DCI-P3**, and **Rec.2020 / HDR**. The last applies a conversion for SDR viewing, not native HDR output.
- **Contrast** (`50%–200%`) and **Gamma** (`0.50–2.00`) work alongside the profile. Start at `100%` and `1.00`; use the reset icon on either row to undo just that change. These settings are saved between sessions.
- **Brightness** (`-50%` to `+50%`)
- **Hue** (`-180°` to `+180°`)
- **Saturation** (`0%` to `200%`)
- **H Offset** (`-10.0%` to `+10.0%`, shifts left/right eyes horizontally to fine-tune 3D convergence)
- **Zoom** (`50%` to `200%`)
- **Audio Delay** (`-1000ms` to `+1000ms`, `10ms` steps, below the thin divider): Syncs audio to video across both hardware and FFmpeg audio decoders — ideal for Bluetooth headphones (stays active independent of the visual shader ON/OFF switch).
- Every row includes **`-`** and **`+`** step buttons plus a circular **Reset** icon on the right edge; click **Reset** in the header to reset all sliders at once, or **`✕`** to close.

---

## 7. Kiosk Mode & 4-Digit PIN Lock

![Kiosk PIN Keypad](screenshots/09_kiosk_pin.png)

Use **Kiosk Mode** to hand your headset to guests or demo a video without allowing access to the main UI:
1. Click **Kiosk** on the right edge of the Player tab.
   - **First time (no PIN set):** The standalone 3D numeric keypad prompts you to **Set 4-Digit PIN** and then **Confirm 4-Digit PIN** (both entries must match). Once confirmed, the PIN is saved and Kiosk Mode engages immediately.
   - **Subsequent times:** Engages Kiosk Mode immediately.
2. While in Kiosk Mode, the main UI, Video Adjustment window, and Hand-Tracking Palm Menu stay hidden. Attempting to open the main UI opens only the **3D PIN Keypad** — the main UI remains locked until the correct 4-digit PIN is entered.
3. Click **PIN** next to **Kiosk** anytime to change your PIN: enter your **current PIN** first, then type your **new 4-digit PIN twice** to confirm.

---

## 8. Network Tab — SMB, DLNA, Jellyfin & Emby

The **Network** tab contains 4 sub-tabs: **SMB**, **DLNA**, **Jellyfin**, and **Emby**.

### SMB Panel
![Network SMB Panel](screenshots/02_network.png)

- Stream videos, `.jpg`/`.png`, and **`.heic`/`.heif` Spatial Photos** over Wi-Fi from Windows/macOS/NAS SMB2 & SMB3 shares.
- Clean **Server List** (up to 10 saved servers) with a **`+`** button that opens a dedicated **Add SMB Server** modal dialog (with toggleable VR soft keyboard).
- Unified file toolbar: **UP** icon, iconized **Images** toggle, recursive **Search** (finds matching files in subfolders and jumps directly to highlight your selection), **Sort** (Name A–Z/Z–A, Date Newest/Oldest, Size Largest/Smallest), and **Modify** (checkbox multi-select **Copy**, **Move**, and confirmed **Delete**).
- Displays cyan **`CC`** badges on videos with matching subtitles and bright cyan highlighting + a slim bottom **red resume progress bar** on the **last played video**.

### DLNA Panel
- Automatically discovers local **DLNA / UPnP MediaServers** over SSDP multicast, browses paginated folders with the unified toolbar (**UP**, **Images**, recursive **Search**, **Sort**; `Modify` disabled on read-only DLNA), shows **`CC`** badges, highlights the last played video with its red resume bar, and supports Previous/Next folder cycling.

### Jellyfin & Emby Panels
![Network Jellyfin Panel](screenshots/06_jellyfin.png)

- Dedicated sub-tabs for **Jellyfin** and **Emby** with independent saved credentials and **Auto-Connect**.
- Appear as **PW VR Player** in Jellyfin or Emby's Cast menu for remote Play/Pause/Seek/Stop, automatic external subtitle loading, and live Resume/Watched progress sync.

---

## 9. Local Files Tab & USB OTG Drives

![Local Files Tab](screenshots/03_local_files.png)

- Browse folders (`📁`), videos (`🎬`), `.jpg`/`.png` images, and **`.heic`/`.heif` (including Apple Spatial Photos)** (`🖼️`) with the unified toolbar: **UP**, **Images**, recursive **Search**, **Sort**, **Modify** (multi-select Copy/Move/Delete on internal storage), and **`USB`** scan button.
- Displays cyan **`CC`** subtitle badges and highlights the **last played video** with a slim bottom **red resume bar**.
- **USB OTG External Drives:** Plug in a USB-C flash drive or SSD (MBR, GPT, or superfloppy formatted as **exFAT**, **FAT32**, or **NTFS**). Click **`USB`** (or plug in automatically) to open the left-side **Storage** sidebar:
  - Select **Internal** or any connected USB volume (shows filesystem badge).
  - On Meta Quest 3, click **`Grant Access`** once to approve the Android USB device prompt; PW VR Player mounts the drive read-only directly via pure-Kotlin USB Host Bulk-Only SCSI and streams >4 GB VR movies directly into ExoPlayer with instant seeking, auto-subtitles, HEIC/image viewing, Search, and Sort.
  - Click **`Eject`** to safely unmount before unplugging.
- On first launch, grant the Android media permission prompt (for full access to non-media folders or external `.srt`/`.ass` subtitles on internal storage, enable **All Files Access** in Android Settings).

---

## 10. Stream URL Tab

![Stream URL Tab](screenshots/04_stream_url.png)

Play direct network streams (`http://`, `https://`, `.mp4`, `.mkv`, HLS `.m3u8`, DASH `.mpd`, `/stream`) or image URLs with a 5-entry **History** dropdown and VR soft keyboard shortcuts.

---

## 11. Help Tab

![Help Tab](screenshots/08_help.png)

Access built-in documentation right inside VR:
- **User Guide** — Opens the standalone guide in WebView (Chinese for 中文, English otherwise).
- **Button Map** — Quick reference for VR controllers and hand-tracking gestures.
- **Key Map** — Reference for Windows keyboard shortcuts.
- **Change Log** — Displays the full version history (`Changelog.txt`).
- **Privacy Claim** — Displays the app's offline/no-tracking privacy statement.

---

## 12. WebView (In-VR Browser)

![WebView](screenshots/05_webview.png)

Select **WebView** beside the tabs. Opening the browser **closes the current media** and hides the main panel in VR. Use the red **X** to close the browser.

- **Browse:** Switch between **Flat** and **Curve**, use Back, Forward or Reload, or pick one of the last five addresses. On the soft keyboard, choose **Address Bar** for a URL or **Web Page** to type into a field you selected on the page.
- **Size & Position:** Select the resize icon. Use the **Size** arrows to adjust width and height independently, or drag a border or corner with the VR pointer. **↺** restores `1.92 × 1.14 m`. The **Position** arrows move the window left/right or up/down. Use **Closer / Farther** for distance (`0.85–4.00 m`); **⌖** recenters it and resets the distance to `1.65 m`. Size and distance are saved.
- **Video links:** Recognized direct links such as `.mp4`, `.mkv`, `.m3u8` and `/stream` can open in the native player. An embedded website player is not necessarily a direct link. In **Stash**, open **File Details → Stream Link**.

### Plex Web and native playback

1. Select **Apps → Open plex.tv**, or enter your server’s `/web` address, for example `http://192.168.1.10:32400/web`. Sign in to Plex Web if prompted. You can browse and play in Plex Web without linking PW VR Player.
2. For native playback, choose **Apps → Connect Plex**. On a phone or PC, visit [plex.tv/link](https://plex.tv/link) and enter the displayed PIN. This is separate from browser sign-in and the Kiosk PIN. If it expires, choose **Connect Plex** again.
3. Once connected, **Native playback** is enabled. Select **Play** or **Resume** on a movie or individual episode. When the decoder is ready, WebView closes and the Player tab opens. PW VR Player uses the Plex resume point and reports progress back to the server.

Native playback needs a reachable server listed for the linked account and a directly playable, single-file version. Use Plex Web for multi-part titles, trailers, playlists or items requiring transcoding. If a title fails to open, turn off **Native playback** and try again in Plex Web. **Disconnect** ends the player link; link again after restarting PW VR Player.

---

## 13. Automatic 3D / VR Filename Detection

| Filename Keywords | Auto-Applied Setting |
| :--- | :--- |
| `_alpha`, `-alpha`, `alphapack`, `alpha-pack`, `alpha_pack` | Projection: **VR180** → Mode: **Fisheye** + **Alpha Pack ON** *(Android)* |
| `fisheye`, `fish` | Projection: **VR180** → Mode: **Fisheye** |
| `180`, `vr180` | Projection: **VR180** → Mode: **EquiRect** |
| `360`, `vr360`, `equirect` | Projection: **VR360** → Mode: **EquiRect** |
| `curve`, `curved` | Projection: **Flat** → Mode: **Curve** |
| `sbs`, `lr`, `side-by-side`, `side_by_side` | Stereo Mode: **SBS** |
| `tb`, `ou`, `top-bottom`, `over_under`, `over-under` | Stereo Mode: **Top-Bottom** |
| `frameseq`, `frame-seq`, `frame_seq`, `3d.fs`, `_fs.`, `-fs.` | Stereo Mode: **Frame Seq** *(Frame Sequential 3D)* |
| `mono`, `2d` | Stereo Mode: **Mono** |
| `.heic` / `.heif` *(Apple Spatial Photo)* | Automatically stitches Left+Right eyes → **Flat + SBS 3D** |
