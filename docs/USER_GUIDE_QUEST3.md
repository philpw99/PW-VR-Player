<p align="center">
  <strong>English</strong> | <a href="USER_GUIDE_QUEST3_CN.md">简体中文</a>
</p>

# PW VR Player — Meta Quest 3 User Guide

Welcome to **PW VR Player** for **Meta Quest 3** (v1.3.0). This guide covers installation, hand-tracking gestures (including the **Left-Hand Pinch Quick Playback Menu**), Quest Touch controller controls, every UI tab, Jellyfin Cast, SMB streaming, `.jpg`/`.png` image viewing, subtitles, and the built-in WebView browser.

> Looking for the PCVR version? See the **[Windows OpenXR User Guide](USER_GUIDE_WINDOWS.md)**.

---

## Table of Contents

1. [Installation & Quick Start](#1-installation--quick-start)
2. [Hand Tracking & Quick Playback Menu](#2-hand-tracking--quick-playback-menu)
3. [Meta Quest Controller Controls](#3-meta-quest-controller-controls)
4. [Header Bar, Tabs & Footer](#4-header-bar-tabs--footer)
5. [Player Tab Controls](#5-player-tab-controls)
6. [Network Tab — SMB & Jellyfin Cast](#6-network-tab--smb--jellyfin-cast)
7. [Local Files Tab](#7-local-files-tab)
8. [Stream URL Tab](#8-stream-url-tab)
9. [WebView (In-VR Browser)](#9-webview-in-vr-browser)
10. [Automatic 3D / VR Filename Detection](#10-automatic-3d--vr-filename-detection)

---

## 1. Installation & Quick Start

1. Download **`PW-VR-Player-v1.3.0-Quest3.apk`** from the [GitHub Releases](https://github.com/philpw99/PW-VR-Player/releases) page and sideload it onto your Meta Quest 3 (via SideQuest or `adb install -r PW-VR-Player-v1.3.0-Quest3.apk`).
2. Launch **PW VR Player** from **App Library → Unknown Sources**.
3. By default, **Passthrough is ON** and the main control panel floats directly in front of you.
4. Pick a media source from the top tab strip:
   - **Network** — Browse Windows/NAS **SMB** shares or connect **Jellyfin** to cast remotely.
   - **Local Files** — Browse folders, videos, and `.jpg`/`.png` images stored on your Quest 3 internal storage.
   - **Stream URL** — Open a direct HTTP/HTTPS/HLS/DASH video or image URL.
   - **WebView** — Open the resizable flat/curved in-VR browser and click any video link to play natively.
5. Hide the main UI while watching:
   - **Auto-Hide (5 seconds):** After a video begins playback, if there is no controller button press or hand pinch for **5 seconds**, the main UI hides automatically.
   - **Controllers:** Pull the **Index Trigger** in empty space outside the UI to hide or show it.
   - **Hand Tracking:** **Single-hand pinch** outside the UI to hide it; use **Left-Hand Pinch** for the compact Quick Playback Menu, or **pinch with BOTH hands simultaneously** to bring the main UI back.

---

## 2. Hand Tracking & Quick Playback Menu

PW VR Player natively supports controller-free **optical hand tracking** on Meta Quest 3. Set down your controllers and hold up your hands—the app automatically switches to tracked hand meshes (and cleanly hides controller models even when a bare hand leaves the camera view).

### Core Hand Gestures

| Gesture | Where / When | What It Does |
| :--- | :--- | :--- |
| **Point Hand** | Aiming at the UI panel | Shows the cyan laser pointer and cursor dot on the UI panel or WebView resize borders. |
| **Single-Hand Pinch** *(thumb + index finger)* | Pointing **inside** the UI panel | Click buttons, type on VR keyboards, drag sliders (timeline, screen size, subtitle size/Y), drag scrollbars, and tap/drag inside WebView. |
| **Single-Hand Pinch & Drag** | Pointing at a **WebView edge or corner** *(cursor turns cyan)* | Resizes the WebView window; size is saved automatically on release. |
| **Single-Hand Pinch** | Pointing **outside** the UI *(while main UI is visible)* | **Hides the main UI panel** for unobstructed viewing. |
| **Left-Hand Pinch & Hold** | Anytime *(when left hand is not hovering main UI)* | Opens the compact **Quick Playback Control Menu** right above your left hand; poke or scrub controls directly with your **right index fingertip**. |
| **Both-Hand Pinch** *(pinch left + right hands simultaneously)* | While the **main UI is hidden** | **Shows the main UI panel** centered in front of your current gaze. |

### Left-Hand Pinch Quick Playback Menu

While watching a video in hand-tracking mode, **pinch and hold with your left hand** to float a compact 3-row tactile playback dock near your hand. Approach with your **right index finger** (a glowing fingertip cursor dot appears for depth perception) to poke buttons or scrub the timeline directly. Release your left pinch to dismiss the menu.

| Row | Controls | Function |
| :--- | :--- | :--- |
| **Row 1 (Top)** | **Time Readout + Seeking Bar** | Shows `MM:SS / MM:SS`. Touch and slide your right index finger horizontally across the bar to scrub live; pull back to commit the seek. |
| **Row 2 (Middle)** | **`⏮ Prev`** • **`⏪ -10s`** • **`▶ / ⏸`** • **`⏩ +30s`** • **`⏭ Next`** | Open previous/next video in the same folder (SMB or Quest local folder), seek backward 10s / forward 30s, or toggle Play/Pause. |
| **Row 3 (Bottom)** | **`Passthrough`** • **`Center`** • **`Show UI`** | Toggle Passthrough ON/OFF (highlighted blue when ON), recenter the video & UI directly to your gaze, or close the quick menu and open the full main UI. |

> [!TIP]
> **Preventing accidental taps:** While your right index finger is near the Quick Playback Menu, the floating dock automatically stabilizes to reduce hand jitter, and your right hand's distant laser pointer is temporarily suppressed so poking never triggers accidental main-UI clicks.

---

## 3. Meta Quest Controller Controls

All controller bindings work identically on **both Left and Right Meta Quest Touch controllers**.

| Button / Input | Context | Action |
| :--- | :--- | :--- |
| **Aim / Point** | Always | Aims the pointer ray. Cursor dot is **white** when hovering UI, **green** when clicking, **cyan** on WebView resize borders, and **amber** when resizing or grip-dragging. |
| **Index Trigger** | Pointing **inside UI** | Click buttons, drag sliders, tap input fields, drag scrollbars, or interact with WebView pages. |
| **Index Trigger** | Pointing at **WebView border/corner** | Click and drag to resize the WebView window. |
| **Index Trigger** | Pointing **outside UI** (empty space) | **Toggles the main UI hidden / visible** centered in front of your gaze at your saved vertical height. |
| **A** *(Right)* / **X** *(Left)* *(or Thumbstick Click)* | Anytime (UI open or hidden) | **Play / Pause** the current video. |
| **B** *(Right)* / **Y** *(Left)* | Anytime (UI open or hidden) | **Re-Center View** — aligns both the video screen (level horizon) and the UI panel horizontally in front of you. |
| **Grip / Squeeze** *(Hold & tilt up/down)* | **Video playing** | **Drags the video vertically** (`-80°` to `+80°` pitch) without shifting horizontal yaw. Laser turns amber while dragging. |
| **Grip / Squeeze** *(Hold & tilt up/down)* | **WebView open**, OR **UI visible while no video is playing** | **Moves the UI / WebView vertically** along an arc (`-75°` to `+75°`) while always facing your eyes (saved automatically across restarts). |
| **Thumbstick Up / Down** | UI visible or WebView open | Smoothly **scrolls** the hovered list (SMB files, Previous Servers, Local Files, Jellyfin Activity, Subtitle Picker) or scrolls WebView vertically. |
| **Thumbstick Left / Right** | Video playback *(UI open or hidden)* | **Left** rewinds **−10 seconds**; **Right** skips forward **+30 seconds**. Hold to repeat. |
| **Thumbstick Left / Right** | **WebView open & visible** | Sends **Left / Right arrow keys** to the active webpage. |

---

## 4. Header Bar, Tabs & Footer

### Header Bar
- **Media Info Badge** *(top-left)*: Shows `READY` / `BUFFERING`, or resolution + codecs (e.g., `7680×3840 • HEVC • DTS`), with the current video title below it.
- **Passthrough: ON / OFF**: Toggles between Meta Quest 3 color passthrough (default **ON**) and dark cinema void (**OFF**).
- **Close Video**: Stops playback, clears video/image layers and subtitles, and restores **Passthrough: ON**. Automatically **greyed out and disabled** when no media is loaded.
- **Re-Center**: Centers the video directly in front of your current head look direction (including up/down tilt—ideal when reclining).
- **Quit** *(red button)*: Cleanly shuts down ExoPlayer/WebView and exits the app.

### Connected Tab Panels + WebView Button
- **Player** • **Network** • **Local Files** • **Stream URL** appear as connected folder-style panels, with a standalone **WebView** action button on the right.

### Footer Bar
- **Status / Tip Area** *(bottom-left)*: Displays control hints and live feedback (buffering, subtitle loaded, audio track switched, Jellyfin status, or errors).
- **Battery Icon & Percentage** *(bottom-right)*: Shows Quest headset battery (`+` while charging; amber ≤30%, red ≤15%).
- **FPS Counter** *(far bottom-right)*: Live rendering frame rate.

---

## 5. Player Tab Controls

![Player Tab](screenshots/01_player.png)

### Timeline & Playback Row
- **Timeline Seek Bar**: Thick track with a large rectangular cursor for easy VR aiming. Drag or click anywhere to seek; elapsed and total time appear on the right.
- **⏮ Previous** / **−10s** / **▶ Play / ⏸ Pause** / **+30s** / **Next ⏭**: Core transport controls. **Previous** and **Next** open the previous or next video/image in the current local or SMB folder.
- **Loop: OFF / ON**: Loops the active video continuously when enabled.
- **Speed** *(to the right of Loop)*: Dropdown to select playback speed (`0.5x`, `1.0x`, `1.25x`, `1.5x`, `2.0x`).

### Sound Track Row
- Always visible directly below transport controls; displays `<Language> • <Codec> • <Channel Layout>` (e.g. `English • DTS • 5.1`).
- Powered by **Media3 ExoPlayer** + **FFmpeg Audio Decoder**, supporting **DTS, DTS-HD, TrueHD, AC-3, E-AC-3, AAC, Opus, FLAC, ALAC, and WMA**.

### Projection, Mode & Stereo Mode
Your last-used projection, sub-mode, and stereo settings persist across restarts.
- **Projection & Mode** *(compact single row)*:
  - **Flat** → **Flat** (planar) or **Curve** (curved cinema cylinder).
  - **VR180** → **EquiRect** (180° equirectangular) or **Fisheye** (180° circular fisheye).
  - **VR360** → **EquiRect** (full 360° sphere).
- **Stereo Mode** *(with visual icons)*: **Mono**, **SBS** (Side-by-Side), **Top-Bottom**, plus **Swap Eyes**.

### Subtitles
Matching external subtitles (`.srt`, `.ass`, `.ssa`, `.vtt`) in the same SMB or local folder load automatically. Embedded text and **PGS / VobSub bitmap subtitles** are also supported (with automatic 3D SBS deduplication and 2:1 aspect correction).
- **Sub: ON / OFF**: Toggle subtitle visibility.
- **Sub Track (N)** *(shown when embedded tracks exist)*: Pick a built-in subtitle track.
- **Load Sub**: Browse external subtitle files in the active video's SMB or local folder.
  - *Quest Local Storage note:* If Android scoped storage hides `.srt`/`.ass` files, click **Allow All Files Access** inside the picker, grant permission in Android Settings, then click **Refresh**.
- **Size** (`0.5×` – `2.0×`) & **Pos Y** (`-80°` to `+80°`, default `-12°`): Adjust subtitle scale and vertical elevation (saved automatically).
- **Color**: Choose from 7 subtitle text colors (`White`, `Yellow`, `Green`, `Orange`, `Cyan`, `Magenta`, `Blue`, saved automatically).

### Flat Only Screen Options & Language
- **Flat Only** *(active in `Flat` projection; greyed out in `VR180`/`VR360`)*:
  - **Full** (1:1 pixel ratio) / **Half** (2:1 stretch for Half-SBS / Half-TB 3D videos).
  - **Size** (`0.6` – `2.0`) & **Distance** (`1.6 m` – `7.5 m`) compact sliders.
- **Language** *(bottom-right, with globe icon)*: Instant switching between **English**, **中文 (Chinese)**, and **Español (Spanish)**.

---

## 6. Network Tab — SMB & Jellyfin Cast

The **Network** tab contains two sub-panels: **SMB** and **Jellyfin**.

### SMB Panel
![Network SMB Panel](screenshots/02_network.png)

Stream videos over Wi-Fi from a Windows shared folder, macOS share, or NAS (SMB2 / SMB3).
1. Enter **SMB Server IP/Name** (e.g. `192.168.1.50` or `192.168.1.50/Movies`), optional **User Name**, and optional **Password** on the top row (click any input to open the VR soft keyboard), then click **Connect**.
2. Connected servers are saved to the **Previous Server List** (left column, up to 10 entries) for one-tap reconnection.
3. Click folders (`📁`) to browse, **UP** to return to the parent folder (automatically restoring your previous scroll position), or click any video (`🎬`) or `.jpg`/`.png` image (`🖼️`) to open immediately. Your last SMB folder and scroll positions are remembered across restarts.

### Jellyfin Panel
![Network Jellyfin Panel](screenshots/06_jellyfin.png)

Connect directly to your **Jellyfin** server via its WebSocket API so **PW VR Player** appears as a remote Cast target in Jellyfin web, mobile apps, or WebView.
1. Enter your **Server URL** (e.g. `http://192.168.1.50:8096`), **Username**, and **Password**, then click **Connect**.
2. Toggle **Auto-Connect** to reconnect automatically on launch.
3. Once connected (green indicator), open Jellyfin on your phone, PC, or inside WebView, click the **Cast** icon, select **PW VR Player**, and hit **Play** on any movie or episode.
4. Supports remote **Play, Pause, Seek, Stop**, automatic Resume position (`StartPositionTicks`), external `.srt` subtitle auto-loading, and live **Resume / Watched progress reporting** back to Jellyfin.

---

## 7. Local Files Tab

![Local Files Tab](screenshots/03_local_files.png)

Browse folders, videos (`🎬`), and `.jpg`/`.png` images (`🖼️`) stored on your Meta Quest 3 internal storage (`/sdcard`, `Movies`, `Download`, `DCIM`, `Pictures`, `Videos`, etc.).
- Shows the current directory path, an **UP** button to return to the parent folder (disabled at the storage root), and a scrollable **File / Folder List**.
- Click any folder (`📁`) to enter it, or click any video/image to open it immediately (videos automatically load matching external subtitles in the same folder).
- Remembers your last browsed folder and per-folder scroll position across restarts; **Previous / Next** cycles through media in the same folder.
- On first launch, grant the Android media storage permission prompt (for full browsing of non-media folders or external `.srt`/`.ass` subtitles, you can also enable **All Files Access** in Android Settings).

---

## 8. Stream URL Tab

![Stream URL Tab](screenshots/04_stream_url.png)

Play direct network streams (`http://`, `https://`, `.mp4`, `.mkv`, HLS `.m3u8`, DASH `.mpd`, `/stream`).
- Click the URL field to open the VR soft keyboard with one-tap shortcuts (`https://`, `http://`, `192.168.`, `.mp4`, `.m3u8`, `.mpd`).
- **History (N) ▾** remembers your **last 5 played URLs** for quick replay or editing.

---

## 9. WebView (In-VR Browser)

![WebView](screenshots/05_webview.png)

Browse websites, Jellyfin/Plex/Emby web UIs, and direct video indexes inside VR. Opening **WebView** closes any active video and restores your last URL, window size, and Flat/Curve preference.

**Note to Stash users:** In order to open videos natively in the player, click on "File Details" and then click on the Stream Link.

### Toolbar Controls
- **`←` / `→` / `↻`**: Browser Back, Forward, Reload.
- **Address Bar & `▾` History**: Click the address bar to edit with the soft keyboard, or click `▾` to pick from your **last 5 visited URLs**.
- **Go**: Load the entered URL.
- **Keyboard Icon**: Toggles the **Dual-Target VR Soft Keyboard** (switch between **Address Bar** and **Web Page** typing targets).
- **`Flat` / `Curve` Toggle** *(next to red `X`)*: Switches the WebView rendering surface between a flat quad and a comfortable curved cylinder (remembered across restarts).
- **`X`** *(red button)*: Closes WebView and returns to the main UI.

### Direct Video Link Interception & Window Controls
- Clicking any direct video link (`.mp4`, `.m4v`, `.mkv`, `.mov`, `.webm`, `.avi`, `.ts`, `.m2ts`, `.flv`, `.wmv`, `.m3u8`, `.mpd`, or URLs ending in `/stream`) automatically closes WebView, records the URL to Stream History, and launches native VR playback.
- **Resize**: Point at the left, right, bottom, or top-outer border until the cursor turns **cyan**, then drag with Trigger or Pinch.
- **Reposition Vertically**: Hold **Grip** (controllers) and tilt up/down.
- **Scroll & Arrow Keys**: Thumbstick Up/Down scrolls; Thumbstick Left/Right sends Left/Right arrow keys.

---

## 10. Automatic 3D / VR Filename Detection

When opening any video, PW VR Player checks the filename (case-insensitive) and automatically applies matching projection and stereo settings:

| Filename Keywords | Auto-Applied Setting |
| :--- | :--- |
| `fisheye`, `fish` | Projection: **VR180** → Mode: **Fisheye** |
| `180`, `vr180` | Projection: **VR180** → Mode: **EquiRect** |
| `360`, `vr360`, `equirect` | Projection: **VR360** → Mode: **EquiRect** |
| `curve`, `curved` | Projection: **Flat** → Mode: **Curve** |
| `sbs`, `lr`, `side-by-side`, `side_by_side` | Stereo Mode: **SBS** |
| `tb`, `ou`, `top-bottom`, `over_under`, `over-under` | Stereo Mode: **Top-Bottom** |
| `mono`, `2d` | Stereo Mode: **Mono** |

You can always override any auto-detected setting on the **Player** tab.
