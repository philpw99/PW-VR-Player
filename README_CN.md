<p align="center">
  <a href="README.md">English</a> | <strong>简体中文</strong>
</p>

<p align="center">
  <img width="900" height="270" alt="meta_hero_cover_3000x900" src="https://github.com/user-attachments/assets/bba9af9e-cdf7-4665-adf3-251583eb527a" />
</p>

**PW VR Player** 是一款基于 **Godot 4.7** 开发的**超快、轻量级**独立双平台 VR 视频与图片播放器，支持 **Meta Quest 3（Android）** 与 **Windows OpenXR（PCVR）**，且**无需 SteamVR**。

- **超快且轻量：** 绿色便携、无需安装、无后台驻留进程与冗余组件，秒级启动；全程硬件解码与极低 CPU/GPU 占用，即使播放 8K 60fps 视频也依然丝滑流畅。
- **无需 SteamVR：** 直接对接原生 **OpenXR** 运行时 — 可直接在 **Pimax Play（小派 OpenXR）**、**Meta Quest Link / Air Link**、**Virtual Desktop（VDXR）** 或 **Windows Mixed Reality** 上运行，完全**不依赖 SteamVR**（若你习惯使用 SteamVR 同样兼容）；在 **Meta Quest 3** 上更是完全独立运行。
- **Meta Quest 3：** 直接通过 **OpenXR 合成层**（`Quad`、`Cylinder`、`Equirect`）实现最高 **8K** 清晰度渲染，由原生 Android 插件驱动，集成 **Media3 ExoPlayer**、**FFmpeg 音频软解**、**SMBJ（SMB2/SMB3）**、**DLNA**、**Jellyfin WebSocket 投屏**、**手势追踪** 以及支持**平面/曲面切换的内置浏览器（WebView）**。
- **Windows OpenXR（PCVR）：** 基于原生 **libmpv GDExtension**（`PWWinPlayer`），采用 **NVDEC / D3D11VA** 硬件解码与 **Vulkan–OpenGL GPU 到 GPU 真零拷贝显存共享**，支持 **Pimax（小派）**、**Quest Link / Virtual Desktop（VDXR）**、**WMR**、**Valve Index**、**HTC Vive** 及 **SteamVR**，实现流畅的 **8K 60fps（真单眼 4K）** 播放，同时 Windows 桌面窗口直接显示完整实时主界面（不镜像 VR 画面），支持完整鼠标与键盘控制。

> ### 用户指南
> - **[Meta Quest 3 用户指南](docs/USER_GUIDE_QUEST3_CN.md)** — Quest 3 独立安装配置、手势追踪与左手捏合快捷播放菜单、Touch 手柄操作、SMB/Jellyfin/本地目录与文件浏览/流媒体播放、`.jpg`/`.png` 图片浏览，以及曲面/平面 WebView 浏览器说明。
> - **[Windows OpenXR (PCVR) 用户指南](docs/USER_GUIDE_WINDOWS_CN.md)** — Windows PCVR 配置、单眼 4K GPU 零拷贝渲染、桌面窗口鼠标/键盘控制、支持的手柄型号、本地磁盘与文件夹浏览、SMB/Jellyfin/流媒体播放、`.jpg`/`.png` 图片浏览与常见问题排查。
>
> 查看 **[Changelog.txt](Changelog.txt)** 获取 **v1.4.0** 完整更新日志，并在 **[Releases](https://github.com/philpw99/PW-VR-Player/releases)** 页面下载预编译安装包。

---

## 界面截图

### 播放器（Player）
包含播放/暂停、上一集/下一集、快退/快进、倍速选择、分辨率/编解码显示、常驻音轨切换、带图标的投影与立体模式按钮、字幕控制与 7 色文字颜色选择器、紧凑的平面画面大小/距离滑块、电量与 FPS 监控，以及多语言切换。

![播放器界面](docs/screenshots/zh/01_player.png)

### 网络 — SMB
直接在 VR 内浏览 Windows / NAS 的 SMB2 与 SMB3 共享文件夹，自动保存历史服务器列表、记住各文件夹的滚动位置，并支持局域网直接串流播放与同名外挂字幕自动加载。

![网络 SMB 面板](docs/screenshots/zh/02_network.png)

### 网络 — Jellyfin 投屏
登录一次即可通过 Jellyfin WebSocket API 连接服务器，并在 Jellyfin 的投屏菜单中显示为 **PW VR Player** — 支持远程播放/暂停/跳转/停止、自动加载外挂字幕，以及观看进度与已看状态实时同步。

![网络 Jellyfin 面板](docs/screenshots/zh/06_jellyfin.png)

### 本地文件（Local Files）
浏览并打开本地文件夹、视频与 `.jpg`/`.png` 图片 — Meta Quest 3 上提供目录与文件浏览器（支持 **上一级** 返回与文件夹/滚动位置记忆），Windows 上提供双栏原生 **磁盘驱动器与文件夹浏览器**，双平台均支持自动加载同目录同名外挂字幕。

![本地文件界面](docs/screenshots/zh/03_local_files.png)

### 流媒体链接（Stream URL）
直接播放 HTTP/HTTPS/HLS/DASH 视频流，支持最近 5 条链接历史下拉菜单，内置 VR 软键盘并提供快捷输入按钮（`https://`、`http://`、`192.168.`、`.mp4`、`.m3u8`、`.mpd`）。

![流媒体链接界面](docs/screenshots/zh/04_stream_url.png)

### 内置浏览器 WebView *(Meta Quest 3)*
支持自由拖拽缩放边框、**平面 / 曲面** 显示切换、地址栏历史记录、地址栏/网页双目标软键盘、上下拖动定位，并自动拦截视频直链（`.mp4`、`.mkv`、`.mov`、`.m3u8`、`/stream` 等）一键转入 VR 播放器播放。

![内置浏览器](docs/screenshots/zh/05_webview.png)

---

## 核心特性

- **超快轻量 & 无需 SteamVR**
  - **绿色便携、极速启动：** 无需繁琐安装程序，无后台常驻进程；Windows 端解压即用（单可执行文件内嵌资源 + 原生运行库），Quest 3 端仅需单个 APK。
  - **原生 OpenXR 直连（免 SteamVR）：** 无需安装或启动 SteamVR，即可直接在 **Pimax OpenXR**、**Meta Quest Link / Air Link**、**Virtual Desktop（VDXR）** 与 **WMR** 上原生运行（同时兼容 Valve Index、HTC Vive 等 SteamVR 头显）。
- **高清 8K OpenXR 视频渲染**
  - **Meta Quest 3：** 直接通过 `OpenXRCompositionLayerQuad`、`OpenXRCompositionLayerCylinder` 与 `OpenXRCompositionLayerEquirect` 硬件直通渲染，最高支持 **8K** 视频与 1.5× 全局 XR 超采样。
  - **Windows OpenXR：** 原生 `libmpv` GDExtension 驱动，结合 **NVDEC / D3D11VA** 硬件解码与 **Vulkan–OpenGL GPU 到 GPU 真零拷贝显存共享**（`VK_KHR_external_memory_win32` ↔ `GL_EXT_memory_object_win32`），以 `1.0` 渲染倍率流畅输出 **8K 60fps（单眼真 4K）**，非 XR 模式下自动回退至异步 PBO 管线。
  - **投影与显示模式：**
    - `平面（Flat）` → **平面** / **曲面（Curve）**（支持 `全幅 1:1` 与 `半幅 2:1` 像素比例以适配半宽 3D 电影，并可调节屏幕 `大小` 与 `距离`）。
    - `VR180` → **等距柱状（EquiRect）** / **鱼眼（Fisheye）**。
    - `VR360` → **等距柱状（EquiRect）**。
  - **立体模式：** `单眼（Mono）`、`左右（SBS）`、`上下（Top-Bottom）`（带图形图标），支持 `交换左右眼`、根据文件名自动识别 3D/VR 格式，并持久记住上次设置。
- **全格式音频与字幕支持**
  - 完整支持 **DTS、DTS-HD、TrueHD、AC-3、E-AC-3、AAC、Opus、FLAC、ALAC、WMA** 等音轨（Quest 3 使用 Media3 ExoPlayer + FFmpeg 音频解码器，Windows 使用 `libmpv`）。
  - 常驻 **音轨（Sound Track）** 选择框，清晰显示 `<语言> • <编码> • <声道布局>`。
  - 支持自动加载及手动浏览 `.srt` / `.ass` / `.ssa` / `.vtt` 外挂字幕，支持内嵌文本字幕与 **PGS / VobSub 图形字幕**（SBS 下自动校正 2:1 宽高比并去重），支持 7 种文字颜色（`白`、`黄`、`绿`、`橙`、`青`、`品红`、`蓝`）、字体大小调节及 `-80°` 至 `+80°` 垂直高度定位。
- **多片源支持与内置浏览器**
  - **SMB2 / SMB3 局域网共享：** Quest 3 采用 SMBJ + 本地流媒体代理；Windows 采用非阻塞后台原生 UNC 访问（2.5 秒快速超时防卡死），保存历史服务器与每个文件夹的滚动位置。
  - **Jellyfin WebSocket 投屏与进度同步：** 集成在 **网络** 标签页内，支持从手机/电脑浏览器或 Quest 内置浏览器一键投屏至 **PW VR Player**，同步远程控制与观看进度。
  - **本地文件与图片浏览：** Quest 3 与 Windows 均支持浏览文件夹、视频与 `.jpg`/`.png` 图片（Quest 3 为目录与文件浏览器，Windows 为双栏磁盘与文件夹浏览器，均支持 **上一级** 导航与文件夹/滚动位置持久化记忆）。
  - **直链流媒体播放：** 支持 5 条历史记录与 VR 软键盘快捷输入。
  - **原生集成浏览器 WebView** *(Quest 3)*：支持 **平面 / 曲面** 切换、边框缩放、双目标软键盘与视频直链自动拦截播放。
- **VR 人体工学、手柄、手势与 Windows 键鼠操控**
  - **默认开启透视（Passthrough）：** 关闭视频后立即清空画面并恢复透视，且无视频加载时自动置灰禁用“关闭视频”按钮。
  - **Quest 3 手势追踪与左手捏合快捷菜单：** 支持逼真手部模型、单手捏合点击 UI、双手同时捏合呼出隐藏的主界面，以及紧凑的 3 行 **左手捏合快捷播放菜单**（顶部触控进度条；上一集 / `-10s` / 播放暂停 / `+30s` / 下一集；透视 / 居中 / 显示主界面），用右手食指即可直接点按。
  - **跨平台手柄与 Windows 桌面控制：** 支持 Meta Touch、Pimax、Valve Index、HTC Vive、WMR 及 KHR 通用手柄 — `A/X` 播放/暂停、`B/Y` 重置居中、摇杆左右快退/快进（`-10s`/`+30s`）、摇杆上下滚动列表、握键仅垂直方向调节画面仰角或 UI 高度；主界面提供 **上一个 / 下一个** 切集按钮、视频开始播放 5 秒无操作自动隐藏主界面，以及 Windows 播放时手柄静止 5 秒自动隐藏。Windows 桌面窗口直接呈现完整实时主界面（无 VR 画面镜像），支持桌面鼠标优先控制、VR 内同步显示移动鼠标指针、鼠标移出桌面窗口 5 秒后自动隐藏 VR 主界面，以及完整键盘快捷键（`左`/`右`、`PgUp`/`Ctrl+左`、`PgDn`/`Ctrl+右`、`上`/`下`、`Esc`、`Home`）。
- **多语言界面**
  - 支持 **English（英语）**、**中文**、**Español（西班牙语）** 一键即时切换。

---

## 项目结构

```text
.
├── scenes/                     # OpenXR 主场景 (main.tscn)
├── scripts/                    # GDScript 播放控制、VR 界面、手柄/手势指针、手掌菜单、Windows 视频舞台与桥接、字幕解析、多语言
├── addons/
│   ├── pw_win_player/          # Windows 原生 libmpv GDExtension（C++ 源码、编译脚本、Windows DLL）
│   └── godotopenxrvendors/     # Godot OpenXR Vendors 插件（Meta Quest 透视与手势追踪）
├── android/build/
│   ├── build.gradle            # Media3 ExoPlayer、FFmpeg 解码器、SMBJ 与 WebView 依赖配置
│   └── src/main/java/com/pwplayer/exo/
│       ├── PWExoPlayerPlugin.kt        # Godot Android 原生插件（ExoPlayer、音轨/字幕、SMB、电量）
│       ├── StereoSurfaceRenderer.kt    # OpenGL ES 立体与鱼眼渲染路由
│       ├── SmbClientManager.kt         # SMB2/SMB3 目录浏览与本地 HTTP Range 代理
│       └── WebViewManager.kt           # VirtualDisplay + Presentation 原生 Android WebView
├── docs/
│   ├── USER_GUIDE_QUEST3.md      # Meta Quest 3 用户指南（英文）
│   ├── USER_GUIDE_QUEST3_CN.md   # Meta Quest 3 用户指南（中文）
│   ├── USER_GUIDE_WINDOWS.md     # Windows OpenXR (PCVR) 用户指南（英文）
│   ├── USER_GUIDE_WINDOWS_CN.md  # Windows OpenXR (PCVR) 用户指南（中文）
│   └── screenshots/              # 上方展示的英文与中文界面截图
├── Changelog.txt               # 版本更新记录
├── openxr_action_map.tres      # 多手柄 OpenXR 输入映射（Touch、Index、Vive、WMR、Simple、手势）
├── project.godot               # Godot 4.7 项目配置
└── export_presets.cfg          # Meta Quest 3 (Android) 与 Windows 桌面导出预设
```

---

## 从源码构建

### Meta Quest 3（Android）
- **环境要求：** Godot 4.7.2-stable（含 Android 导出模板）、Android SDK（API 36 / minSdk 29）、JDK 17、开启 USB 调试的 Meta Quest 3。
- 将 Godot 4.7.2 Android 导出模板（`android_source.zip`）中的 `godot-lib.template_debug.aar` 与 `godot-lib.template_release.aar` 复制到 `android/build/libs/debug/` 与 `android/build/libs/release/`（切勿覆盖 `build.gradle` 或 `src/`）。
- 导出并安装：
  ```bash
  godot --headless --export-debug "Meta Quest 3" "builds/PWPlayer-Quest3.apk"
  adb install -r builds/PWPlayer-Quest3.apk
  ```

### Windows OpenXR（PCVR）
- **环境要求：** Godot 4.7.2-stable（含 Windows 导出模板）、`libmpv-2.dll`（x86_64，放入 `addons/pw_win_player/bin/`）；如需重新编译 `pw_win_player.windows.x86_64.dll`，安装 MinGW64 `g++` 并运行 `addons/pw_win_player/src/build_windows.ps1`。
- 导出：
  ```bash
  godot --headless --export-release "Windows Desktop" "builds/windows/PWPlayer-Windows.exe"
  ```

---

## 开源协议

本项目基于 **GNU 通用公共许可证 v3.0（GPL-3.0）** 开源发布 — 详情请参阅 [LICENSE](LICENSE) 文件。
