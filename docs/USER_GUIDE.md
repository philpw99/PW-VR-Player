# PW VR Player — User Guide

Welcome to **PW VR Player** for Meta Quest 3. This guide covers every controller button, hand-tracking gesture, on-screen UI control, and playback feature in detail.

---

## Table of Contents

1. [Quick Start](#1-quick-start)
2. [Hand Tracking & Gestures](#2-hand-tracking--gestures)
3. [Meta Quest Controller Controls](#3-meta-quest-controller-controls)
4. [Header Bar, Tabs & Footer](#4-header-bar-tabs--footer)
5. [Player Tab Controls](#5-player-tab-controls)
6. [Network (SMB) Tab](#6-network-smb-tab)
7. [Local Files Tab](#7-local-files-tab)
8. [Stream URL Tab](#8-stream-url-tab)
9. [WebView (In-VR Browser)](#9-webview-in-vr-browser)
10. [Automatic 3D / VR Filename Detection](#10-automatic-3d--vr-filename-detection)
11. [Desktop Preview Keyboard Shortcuts](#11-desktop-preview-keyboard-shortcuts)

---

## 1. Quick Start

1. Launch **PW VR Player** on your Meta Quest 3. By default, **Passthrough is ON** and the main control panel floats directly in front of you.
2. Choose a video source from the top tab bar:
   - **Network** — Browse and stream from a Windows PC or NAS over SMB2/SMB3.
   - **Local Files** — Play videos stored directly on your Quest 3.
   - **Stream URL** — Enter or pick a direct HTTP/HTTPS/HLS/DASH video URL.
   - **WebView** — Browse websites in VR and click any direct video link to launch it into the VR player.
3. Click outside the UI panel to hide it while watching:
   - **With Controllers:** Pull the **Trigger** in empty space outside the UI to hide or show it.
   - **With Hand Tracking:** **Single-hand pinch** outside the UI to hide it, and **pinch with BOTH hands simultaneously** to bring the UI back up.

---

## 2. Hand Tracking & Gestures

PW VR Player natively supports controller-free **optical hand tracking** on Meta Quest 3. Simply set down your controllers and hold up your hands—the app automatically switches to hand-tracking mode and displays your tracked hands (or hand joint dots with highlighted thumb and index fingertips).

| Gesture | Where / When | What It Does |
| :--- | :--- | :--- |
| **Point Hand** | Aiming at the UI panel | Shows the cyan laser pointer and cursor dot on the UI panel or WebView resize borders. |
| **Single-Hand Pinch** *(touch thumb & index finger together)* | Pointing **inside** the UI panel | Left-click / tap buttons, press VR keyboard keys, drag sliders (timeline, screen size, subtitle position), drag scrollbars, and tap/drag inside WebView pages. |
| **Single-Hand Pinch & Drag** | Pointing at a **WebView edge or corner** *(cursor turns cyan)* | Resizes the WebView browser window; size is saved automatically on release. |
| **Single-Hand Pinch** | Pointing **outside** the UI *(while UI is visible)* | **Hides the UI panel** so you can watch your video unobstructed. |
| **Both-Hand Pinch** *(pinch left hand + right hand at the same time)* | Anytime **while the UI is hidden** | **Shows the UI panel** directly in front of where you are currently looking. |

> [!IMPORTANT]
> **Why both hands are required to open the hidden UI:**
> When watching a video in hand-tracking mode with the UI hidden, a single-hand pinch in empty space is **intentionally ignored** so resting hands or casual finger movements do not accidentally pop up the menu. To summon the UI back, **pinch with both your left and right hands simultaneously**. Your pinch input is automatically suppressed until you release both hands so you will not accidentally click a button as the panel appears.

### Tips for Hand Tracking
- **Scrolling lists & webpages:** Pinch and drag the wide vertical scrollbar handle on the right side of any list (or pinch-drag directly on a webpage inside WebView).
- **Screen dragging:** Grip-to-drag screen repositioning is disabled in hand-tracking mode to prevent accidental drags. Use the header **Re-Center** button to place the video directly in front of your gaze (including up/down tilt), or use the **Size** and **Distance** sliders in the Player tab.
- **Switching back to controllers:** Pick up your Quest controllers at any time to immediately switch back to controller mode.

---

## 3. Meta Quest Controller Controls

All controller actions work identically on **both the Left and Right Meta Quest Touch controllers**.

| Button / Input | Context | Action |
| :--- | :--- | :--- |
| **Aim / Point** | Always | Aims the pointer ray. Cursor dot is **white** when hovering over UI, **green** when clicking, **cyan** when hovering a WebView resize border, and **amber** when resizing or grip-dragging. |
| **Index Trigger** | Pointing **inside UI** | Click buttons, drag sliders, tap input fields, drag scrollbars, or click/drag on webpages in WebView. |
| **Index Trigger** | Pointing at **WebView border/corner** | Click and drag to resize the WebView window. |
| **Index Trigger** | Pointing **outside UI** (empty space) | **Toggles the UI hidden / visible.** When shown, the UI appears in front of your current gaze at your saved vertical height. |
| **A** *(Right)* / **X** *(Left)* *(or Thumbstick Click)* | Anytime (UI open or hidden) | **Play / Pause** the current video. |
| **B** *(Right)* / **Y** *(Left)* | Anytime (UI open or hidden) | **Re-Center View** — aligns both the video screen (level horizon) and the UI panel horizontally in front of you. |
| **Grip / Squeeze** *(Hold & move)* | **Video playing** (or UI hidden) | **Drag the video screen** freely around you (left/right yaw and `-80°` to `+80°` vertical pitch). Laser turns amber while dragging. |
| **Grip / Squeeze** *(Hold & tilt up/down)* | **WebView open**, OR **UI visible while video is paused/stopped** | **Move the UI / WebView vertically** along an arc (`-75°` to `+75°`) for comfortable seated or reclined viewing. This vertical angle is saved automatically across restarts. |
| **Thumbstick Up / Down** | UI visible or WebView open | Smoothly **scrolls** the hovered list (Network files, Previous Servers, Local Files, Subtitle Picker) or scrolls the active WebView webpage vertically. |
| **Thumbstick Left / Right** | Video playback *(UI open or hidden)* | **Left** rewinds **−10 seconds**; **Right** skips forward **+30 seconds**. Hold the stick to repeat continuously. |
| **Thumbstick Left / Right** | **WebView open & visible** | Sends **Left / Right arrow keys** to the webpage (useful for web galleries, slideshows, or web video players). |

---

## 4. Header Bar, Tabs & Footer

The top header bar, tab bar, and bottom status footer remain accessible across all main tabs (`Player`, `Network`, `Local Files`, and `Stream URL`).

### Header Bar
- **Media Info Badge** *(top-left)*: Displays `READY` / `BUFFERING`, or the active video's resolution and codecs (e.g., `3840×2160 • H.265 • EAC3`), plus the current video filename/title below it.
- **Passthrough: ON / OFF**: Toggles between Meta Quest 3 color passthrough (default **ON**) and the dark cinema void background (**OFF**).
- **Close Video**: Stops playback, clears the active video and subtitles, hides the video layers, and automatically restores **Passthrough: ON**.
- **Re-Center**: Moves the video screen directly in front of your current head look direction—including **up/down pitch** (ideal when reclining or lying down).
- **Quit** *(red button)*: Cleanly shuts down ExoPlayer/WebView and exits the application.

### Tab Bar
- **Player**: Playback transport, projection, 3D stereo, audio/subtitle tracks, screen geometry, and language.
- **Network**: SMB2/SMB3 LAN share browser for Windows PCs and NAS devices.
- **Local Files**: Browser for videos stored locally on the Meta Quest 3.
- **Stream URL**: Direct stream URL launcher with history and VR keyboard.
- **WebView**: Launches the resizable in-VR Android browser.

### Footer Bar
- **Status / Tip Area** *(bottom-left)*: Displays control tips and live feedback (buffering state, subtitle loaded, audio track switched, permission prompts, or error messages).
- **Battery Indicator** *(bottom-right)*: Shows Quest headset battery icon and percentage (`+` indicates charging; turns amber at ≤30% and red at ≤15%).
- **FPS Counter** *(far bottom-right)*: Displays live rendering frame rate.

---

## 5. Player Tab Controls

![Player Tab](screenshots/01_player.png)

### Timeline & Transport Row
- **Timeline Slider**: Drag the grabber or click anywhere along the bar to seek immediately. Current playback time and total duration (`MM:SS / MM:SS` or `H:MM:SS`) appear on the right.
- **Audio Track Selector** *(appears automatically to the left of `−10s` when the video has 2 or more audio tracks)*: Switch between audio streams, labeled `<Language> • <Codec> • <Channel Layout>`. Supports hardware and FFmpeg-decoded audio including **DTS, DTS-HD, TrueHD, AC-3, E-AC-3, ALAC, and WMA**.
- **−10s**: Jumps backward 10 seconds.
- **▶ Play / ⏸ Pause**: Toggles video playback.
- **+30s**: Jumps forward 30 seconds.
- **Loop: OFF / ON**: Toggles automatic looping when the video reaches the end.

### Projection & Mode
Your last-used projection, sub-mode, and stereo settings are automatically saved across sessions.
- **Projection**:
  - **Flat** — Standard cinema screen. Contextual **Mode** choices:
    - **Flat**: Planar flat screen.
    - **Curve**: Curved cinema cylinder wrapping around your field of view.
  - **VR180** — 180° hemispherical VR video. Contextual **Mode** choices:
    - **EquiRect**: Standard 180° equirectangular projection.
    - **Fisheye**: 180° circular fisheye projection.
  - **VR360** — Full 360° spherical video (**EquiRect**).

### Stereo Mode
- **Mono**: 2D / single-eye video.
- **SBS**: Side-by-Side 3D video (left and right halves split horizontally).
- **Top-Bottom**: Over-Under 3D video (top and bottom halves split vertically).
- **Swap Eyes**: Swaps left-eye and right-eye images if a 3D video looks inverted or causes eye strain.

### Subtitles
Matching external subtitles in the same local or SMB folder are auto-loaded when a video starts, and embedded text or **PGS / VobSub bitmap** subtitles are also supported (with automatic 3D SBS/TB PGS deduplication and aspect correction).
- **Sub: ON / OFF**: Shows or hides subtitles without unloading them.
- **Sub Track** / **Sub Track (N)** *(appears automatically when the video contains embedded subtitle tracks)*: Opens a picker to choose among the video's built-in subtitle tracks.
- **Load Sub**: Opens the external subtitle picker for the current video's SMB or Local folder (`.srt`, `.vtt`, `.ass`, `.ssa`).
  - *Note for Quest Local Storage:* Android scoped storage can hide `.srt`/`.ass`/`.vtt` files by default. If prompted inside the picker, click **Allow All Files Access**, grant permission in Android Settings, then click **Refresh**.
- **Size** slider (`0.5×` – `2.0×`): Adjusts subtitle text/bitmap scale (saved automatically).
- **Pos Y** slider (`-80°` to `+80°`, default `-12°`): Moves subtitles smoothly up or down along a spherical arc around your viewpoint (saved automatically).

### Speed, Flat-Only Screen Options & Language
- **Speed**: Dropdown to set playback speed (`0.5x`, `1.0x`, `1.25x`, `1.5x`, `2.0x`).
- **Flat Only** *(active when Projection is `Flat`; greyed out in `VR180`/`VR360`)*:
  - **Full** vs **Half**: Use **Full** for normal 1:1 pixel ratio videos (2D or Full-SBS/Full-TB). Use **Half** for Half-SBS or Half-TB 3D movies so the squeezed image stretches back to its proper 2:1 aspect ratio.
  - **Size** slider (`0.6` – `2.0`): Adjusts the cinema screen size (or curved arc width).
  - **Distance** slider (`1.6 m` – `7.5 m`): Moves the screen closer or farther away.
- **Language** *(bottom-right)*: Switches the entire UI immediately between **English**, **中文 (Chinese)**, and **Español (Spanish)** (saved across restarts).

---

## 6. Network (SMB) Tab

![Network Tab](screenshots/02_network.png)

Stream videos directly over your local Wi-Fi from a Windows shared folder, macOS share, or NAS (SMB2 / SMB3).

1. **Enter Connection Details**:
   - **SMB Server IP/Name**: Enter your server IP or hostname (e.g. `192.168.1.50`), or include a share directly (e.g. `192.168.1.50/Movies`).
   - **User Name** & **Password**: Optional; leave blank for guest/anonymous shares, or enter your account credentials.
   - Clicking any input box opens the floating **VR Soft Keyboard** (`SHIFT` toggles uppercase, `⌫` deletes, `Close` hides the keyboard).
2. Click **Connect**:
   - Successful servers are automatically saved in the **Previous Server List** (left column, up to 10 servers) so you can reconnect with a single click next time.
3. **Browse & Play**:
   - Click any folder (`📁`) to open it, or click **UP** to go back to the parent folder / share list.
   - Click any video (`🎬`) to start streaming immediately and switch to the **Player** tab.
   - Your last visited server/folder and individual folder scroll positions are remembered automatically.

---

## 7. Local Files Tab

![Local Files Tab](screenshots/03_local_files.png)

Play videos copied directly onto your Meta Quest 3 internal storage (`/sdcard/Movies`, `Download`, `DCIM`, and `Videos`).

- Click **Scan Quest Storage** to refresh the list (on first run, allow the Android Video storage permission prompt).
- Each row shows the video title, file size, duration, and folder.
- Click any video to load it (with automatic matching subtitle detection) and switch to the **Player** tab.

---

## 8. Stream URL Tab

![Stream URL Tab](screenshots/04_stream_url.png)

Play direct network video URLs (`http://`, `https://`, `.mp4`, `.mkv`, HLS `.m3u8`, DASH `.mpd`).

- **URL Input Box**: Click to open the floating **VR Soft Keyboard**, which includes one-tap shortcut buttons (`https://`, `http://`, `192.168.`, `.mp4`, `.m3u8`, `.mpd`), `SHIFT`, `⌫`, and `Close`.
- **History (N) ▾**: Opens a dropdown of your **last 5 played URLs**. Click a URL to paste it into the input box, click **Play** on a row to play immediately, or click **Clear History** to wipe the list.
- **Play URL**: Loads the entered URL and switches to the **Player** tab.
- **Clear**: Empties the URL input box.

---

## 9. WebView (In-VR Browser)

![WebView](screenshots/05_webview.png)

Browse websites, media servers (Jellyfin, Plex, Emby, local web indexes), and direct video pages inside VR. Opening **WebView** closes any currently playing video and restores your last visited page and window size.

**Note to Stash users:** In order to open videos natively in the player, click on "File Details" and then click on the Stream Link.

### Top Toolbar Controls
| Button | Function |
| :--- | :--- |
| **`←`** / **`→`** / **`↻`** | Browser **Back**, **Forward**, and **Reload**. |
| **Address Bar** | Shows the current URL. Click it to open the soft keyboard in **Address Bar** mode. |
| **`▾`** *(next to address bar)* | Opens your **last 5 visited web URLs** (click any entry to navigate, or click **Clear** / **Close**). |
| **Go** | Navigates to the URL currently in the address bar. |
| **Keyboard Icon** | Toggles the floating **Dual-Target VR Soft Keyboard**. Clicking this button opens it in **Web Page** typing mode so you can type into webpage search boxes and login fields. |
| **`X`** *(red button)* | Closes WebView and returns to the main PW VR Player UI. |

### Dual-Target VR Soft Keyboard
At the top of the WebView keyboard, switch between:
- **Address Bar**: Types into the browser URL bar; the bottom-right action key is **Go**.
- **Web Page**: Injects text directly into the focused input field on the webpage; the bottom-right action key is **Enter**.
- Also includes **Clear** (clears the current target input), **Close**, quick-entry presets (`http://`, `https://`, `192.168.`, `www.`, `.com`, `.org`, `@`, `&`), `SHIFT`, `Space`, and `⌫`.

### Direct Video Link Interception
Clicking a link to a direct video file or stream (`.mp4`, `.m4v`, `.mkv`, `.mov`, `.webm`, `.avi`, `.ts`, `.m2ts`, `.flv`, `.wmv`, `.m3u8`, `.mpd`, or URLs ending in `/stream`) automatically:
1. Closes WebView,
2. Saves the URL to your **Stream URL History**, and
3. Launches the video directly in the hardware-accelerated VR player.

### Resizing, Scrolling & Positioning WebView
- **Resize Window**: Point at the **left edge, right edge, bottom edge, bottom corners, or the outer rim of the top edge** (away from the red `X`). When the cursor turns **cyan**, pull the **Trigger** (or **Pinch**) and drag to resize. Your chosen window size is saved automatically.
- **Reposition Vertically** *(controllers)*: Hold **Grip** and tilt up/down to raise or lower the WebView panel (saved automatically).
- **Scroll Webpage**: Push **Thumbstick Up/Down**, or click/pinch and drag directly on the webpage.
- **Arrow Keys** *(controllers)*: Push **Thumbstick Left/Right** to send Left/Right arrow key presses to the webpage.

---

## 10. Automatic 3D / VR Filename Detection

When loading a video from Local Files, SMB, Stream URL, or WebView, PW VR Player checks the filename (case-insensitive) and automatically applies matching projection and stereo settings:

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

## 11. Desktop Preview Keyboard Shortcuts

When previewing the project in Godot on a desktop computer outside of VR, the following keyboard shortcuts are available:

| Key | Action |
| :--- | :--- |
| **`Space`** | Toggle Play / Pause |
| **`R`** | Re-Center View |
| **`H`** | Hide / Show UI Panel |
| **`P`** | Toggle Passthrough / Dark Void |
