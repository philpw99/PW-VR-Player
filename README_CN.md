<p align="center">
  <a href="README.md">English</a> | <strong>简体中文</strong>
</p>

<p align="center">
  <img width="900" height="270" alt="meta_hero_cover_3000x900" src="https://github.com/user-attachments/assets/bba9af9e-cdf7-4665-adf3-251583eb527a" />
</p>

**PW VR Player** 是一款基于 **Godot 4.7** 开发的**超快、轻量级**独立多平台 VR 视频与图片播放器，支持 **Meta Quest 3**、**Pico**、**三星 Galaxy XR（Android XR）** 与 **Windows OpenXR（PCVR）**，且**无需 SteamVR**。

- **超快且轻量：** 绿色便携、无需安装、无后台驻留进程与冗余组件，秒级启动；全程硬件解码与极低 CPU/GPU 占用，即使播放 8K 60fps 视频也依然丝滑流畅。
- **无需 SteamVR：** 直接对接原生 **OpenXR** 运行时 — 可直接在 **Pimax Play（小派 OpenXR）**、**Meta Quest Link / Air Link**、**Virtual Desktop（VDXR）** 或 **Windows Mixed Reality** 上运行，完全**不依赖 SteamVR**（若你习惯使用 SteamVR 同样兼容）；在 **Meta Quest 3**、**Pico** 与 **Android XR** 上更是完全独立运行。
- **独立头显（Meta Quest 3 / Pico / Android XR）：** 直接通过 **OpenXR 合成层**（`Quad`、`Cylinder`、`Equirect`）实现最高 **8K** 清晰度渲染，由原生 Android 插件驱动，集成 **Media3 ExoPlayer**、**FFmpeg 音频软解**、**DeoVR Alpha-Pack 透视抠像播放**、**SMBJ（SMB2/SMB3）**、**DLNA**、**Jellyfin & Emby WebSocket 投屏**、可选 **手势追踪**、独立 **3D 画面调节窗口**、**4 位密码锁定模式（Kiosk）** 以及支持**平面/曲面切换的内置浏览器（WebView）**。
- **Windows OpenXR（PCVR）：** 基于原生 **libmpv GDExtension**（`PWWinPlayer`），采用 **NVDEC / D3D11VA** 硬件解码与 **Vulkan–OpenGL GPU 到 GPU 真零拷贝显存共享**，支持 **Pimax（小派）**、**Quest Link / Virtual Desktop（VDXR）**、**WMR**、**Valve Index**、**HTC Vive** 及 **SteamVR**，实现流畅的 **8K 60fps（真单眼 4K）** 播放，同时 Windows 桌面窗口直接显示完整实时主界面（不镜像 VR 画面），支持完整鼠标与键盘控制。

> ### 用户指南
> - **[Meta Quest 3 / 独立头显用户指南](docs/USER_GUIDE_QUEST3_CN.md)** — 安装配置、DeoVR Alpha-Pack 透视播放、独立 3D 画面调整、锁定模式（Kiosk）与 4 位密码、手势追踪与左手捏合快捷播放菜单、Touch 手柄操作、SMB/DLNA/Jellyfin/Emby/本地目录/流媒体播放、帮助页与 WebView 浏览器说明。
> - **[Windows OpenXR (PCVR) 用户指南](docs/USER_GUIDE_WINDOWS_CN.md)** — Windows PCVR 配置、单眼 4K GPU 零拷贝渲染、独立 3D 画面调整、锁定模式与密码、桌面窗口鼠标/键盘控制、支持的手柄型号、磁盘与文件夹浏览、SMB/DLNA/Jellyfin/Emby/流媒体播放、帮助页与常见问题排查。
>
> 查看 **[Changelog.txt](Changelog.txt)** 获取 **v1.5.5** 完整更新日志，并在 **[Releases](https://github.com/philpw99/PW-VR-Player/releases)** 页面下载全平台预编译安装包（**Quest 3**、**Windows x64**、**Pico**、**Android XR**）。

---

## 界面截图

### 播放器（Player）
大号 `PW VR PLAYER v1.5.5` 标题栏搭配带图标的 **关闭媒体** 与 **重置居中** 按钮，包含播控与倍速、常驻音轨选择、投影与立体模式（Android 端 VR180 鱼眼模式下支持 **Alpha Pack**）、紧凑的字幕颜色下拉选择器、**透视**、**手势追踪: 开/关**、**画面调整**、右对齐的 **锁定模式** 与 **密码** 按钮、底部分辨率/编解码/电量/FPS 状态栏以及多语言切换。

![播放器界面](docs/screenshots/zh/01_player.png)

### 独立 3D 画面与立体调整窗口
位于视野右侧的独立 3D 悬浮窗口（即使隐藏主界面或切换标签页也保持显示），提供实时 **亮度**、**色调**、**饱和度**、**水平偏移** 与 **缩放** 滑块，每行均配有 `-`、`+` 微调按钮与单项重置图标按钮。

![画面与立体调整窗口](docs/screenshots/zh/07_adjustment.png)

### 锁定模式（Kiosk）与 4 位密码键盘
独立 3D 数字密码键盘，用于进入或解锁锁定模式（首次设置或修改密码均需连续输入两次 4 位密码确认一致）。

![密码键盘](docs/screenshots/zh/09_kiosk_pin.png)

### 网络 — SMB、DLNA、Jellyfin 与 Emby
直接在 VR 内浏览 Windows / NAS 的 **SMB2/SMB3** 共享与 **DLNA** 媒体服务器，带 **上一级** 图标按钮、**显示图片** 开关、同名外挂字幕青色 **`CC`** 标记，并高亮显示上次播放的视频文件。

![网络 SMB 面板](docs/screenshots/zh/02_network.png)

### 网络 — Jellyfin 与 Emby 投屏
登录一次即可通过 WebSocket API 连接服务器，并在 Jellyfin 或 Emby 的投屏菜单中显示为 **PW VR Player** — 支持远程播放/暂停/跳转/停止、自动加载外挂字幕，以及观看进度与已看状态实时同步。

![网络 Jellyfin 面板](docs/screenshots/zh/06_jellyfin.png)

### 本地文件（Local Files）
浏览并打开本地文件夹、视频与 `.jpg`/`.png` 图片 — 独立头显提供目录与文件浏览器，Windows 提供精简窄栏硬盘图标 **磁盘驱动器** + 文件夹双栏浏览器，支持 **显示图片** 开关、**`CC`** 字幕标记、高亮上次播放文件与断点续播。

![本地文件界面](docs/screenshots/zh/03_local_files.png)

### 流媒体链接（Stream URL）
直接播放 HTTP/HTTPS/HLS/DASH 视频流，支持最近 5 条链接历史下拉菜单，内置 VR 软键盘并提供快捷输入按钮（`https://`、`http://`、`192.168.`、`.mp4`、`.m3u8`、`.mpd`）。

![流媒体链接界面](docs/screenshots/zh/04_stream_url.png)

### 帮助（Help）
内置 **用户指南**（按当前语言与平台打开在线指南）、**手柄按键**（VR 手柄与手势说明）、**键盘快捷键**（Windows 快捷键）、**更新日志** 与 **隐私声明**。

![帮助界面](docs/screenshots/zh/08_help.png)

### 内置浏览器 WebView *(Meta Quest 3 / 独立头显)*
支持自由拖拽缩放边框、**平面 / 曲面** 显示切换、地址栏历史记录、地址栏/网页双目标软键盘、上下拖动定位，并自动拦截视频直链（`.mp4`、`.mkv`、`.mov`、`.m3u8`、`/stream` 等）一键转入 VR 播放器播放。

![内置浏览器](docs/screenshots/zh/05_webview.png)

---

## 核心特性

- **超快轻量 & 无需 SteamVR**
  - **绿色便携、极速启动：** 无需繁琐安装程序，无后台常驻进程；Windows 端解压即用（单可执行文件内嵌资源 + 原生运行库），Quest 3 / Pico / Android XR 端仅需单个 APK。
  - **原生 OpenXR 直连（免 SteamVR）：** 无需安装或启动 SteamVR，即可直接在 **Pimax OpenXR**、**Meta Quest Link / Air Link**、**Virtual Desktop（VDXR）** 与 **WMR** 上原生运行（同时兼容 Valve Index、HTC Vive 等 SteamVR 头显）。
- **高清 8K OpenXR 渲染与 DeoVR Alpha-Pack 透视播放**
  - **独立头显（Quest 3 / Pico / Android XR）：** 直接通过 `OpenXRCompositionLayerQuad`、`Cylinder` 与 `Equirect` 硬件直通渲染最高 **8K** 视频，保持 `1.5×` 清晰 UI 分辨率（禁用模糊 FXAA；视频播放时关闭 MSAA 提升帧率，暂停/空闲时恢复 `2×` MSAA）。
  - **DeoVR Alpha-Pack 透视抠像：** 原生 GLES 着色器实时解包 VR180 鱼眼 6 分区 Alpha 蒙版并叠加至真实透视环境，采用 Alpha 优先提前退出 + 仅边缘 4 采样抗锯齿，稳锁 72 FPS；支持文件名自动识别（`_alpha`、`-alpha`、`alphapack`、`alpha-pack`、`alpha_pack`）与 `0.60m – 1.50m`（默认 `0.80m`）房间锚定距离调节。
  - **Windows OpenXR：** 原生 `libmpv` GDExtension 驱动，结合 **NVDEC / D3D11VA** 硬件解码与 **Vulkan–OpenGL GPU 到 GPU 真零拷贝显存共享**，流畅输出 **8K 60fps（单眼真 4K）**。
  - **投影与立体模式：** `平面`（平面/曲面、全幅/半幅、大小与距离）、`VR180`（等距柱状/鱼眼 + Alpha Pack）、`VR360`（等距柱状）；`单眼`、`左右 (SBS)`、`上下 (Top-Bottom)`、`交换左右眼` 及文件名自动识别。
- **独立 3D 画面与立体调整窗口**
  - 位于视野右侧的独立 3D 面板（主界面隐藏时仍可使用），支持 Android/Quest（GLES）与 Windows（Vulkan）双平台实时调节 **亮度**、**色调**、**饱和度**、**水平偏移**（立体汇聚）与 **缩放**，每行均配 `-` / `+` 步进与单项重置图标。
- **锁定模式（Kiosk）与 4 位密码保护**
  - 点击播放器页右下角的 **锁定模式** 一键锁屏隐藏主界面与手势菜单，只有通过独立 3D 数字键盘输入正确 4 位密码才能解锁；首次设置或通过 **密码** 按钮修改密码时需连续输入两次确认一致。
- **断点续播、字幕角标与高亮上次播放文件**
  - 自动记住上次播放的视频时间位置（覆盖本地文件、SMB、DLNA、流媒体链接），再次播放同一视频时自动跳转续播。
  - 在本地文件、SMB 与 DLNA 列表中实时高亮显示上次播放的视频文件，并为存在同名外挂字幕的视频在右边缘显示青色 **`CC`** 图标。
- **全格式音频与字幕支持**
  - 完整支持 **DTS、DTS-HD、TrueHD、AC-3、E-AC-3、AAC、Opus、FLAC、ALAC、WMA** 与常驻音轨选择；支持外挂 `.srt` / `.ass` / `.ssa` / `.vtt` 及内嵌文本与 **PGS / VobSub 图形字幕**、7 色下拉选择、大小与 `-80°` 至 `+80°` 高度调节。
- **多片源、帮助页与人性化 VR 交互**
  - 支持 **SMB2/SMB3**、**DLNA**、**Jellyfin & Emby 投屏**、**本地文件与 `.jpg`/`.png` 图片浏览（带显示图片开关）**、**直链流媒体** 与 **集成 WebView 浏览器**。
  - **拖动标题栏调节 UI 高度：** 手柄扳机或手势捏合主界面标题栏即可随时上下拖动调整 UI 垂直高度。
  - **手势追踪显式开关：** 播放器页提供 **手势追踪: 开/关** 按钮（默认关闭自动切换）；双手同时捏合在播放媒体且界面可见时隐藏界面，界面隐藏时则呼出界面；扳机/捏合呼出隐藏界面严格等待按下并松开后才显示，杜绝误触按钮。
  - **内置帮助标签页：** 一键查看 **用户指南**、**手柄按键**、**键盘快捷键**、**更新日志** 与 **隐私声明**；支持 **English**、**中文**、**Español** 即时切换。

---

## 项目结构

```text
.
├── scenes/                     # OpenXR 主场景 (main.tscn)
├── scripts/                    # GDScript 播放控制、VR 界面、独立画面调整与密码键盘、手柄/手势指针、手掌菜单、DLNA/Jellyfin/Emby、Windows 视频舞台与桥接、字幕解析、多语言
├── addons/
│   ├── pw_win_player/          # Windows 原生 libmpv GDExtension（C++ 源码、编译脚本、Windows DLL）
│   └── godotopenxrvendors/     # Godot OpenXR Vendors 插件（Meta Quest、Pico 与 Android XR）
├── android/build/
│   ├── build.gradle            # Media3 ExoPlayer、FFmpeg 解码器、SMBJ 与 WebView 依赖配置
│   └── src/main/java/com/pwplayer/exo/
│       ├── PWExoPlayerPlugin.kt        # Godot Android 原生插件（ExoPlayer、音轨/字幕、SMB、DLNA、画面调节、电量）
│       ├── StereoSurfaceRenderer.kt    # OpenGL ES 立体/鱼眼/Alpha-Pack 与色彩调节渲染器
│       ├── SmbClientManager.kt         # SMB2/SMB3 目录浏览与本地 HTTP Range 代理
│       └── WebViewManager.kt           # VirtualDisplay + Presentation 原生 Android WebView
├── docs/
│   ├── USER_GUIDE_QUEST3.md      # Meta Quest 3 / 独立头显用户指南（英文）
│   ├── USER_GUIDE_QUEST3_CN.md   # Meta Quest 3 / 独立头显用户指南（中文）
│   ├── USER_GUIDE_WINDOWS.md     # Windows OpenXR (PCVR) 用户指南（英文）
│   ├── USER_GUIDE_WINDOWS_CN.md  # Windows OpenXR (PCVR) 用户指南（中文）
│   └── screenshots/              # 最新英文与中文界面截图
├── Changelog.txt               # 版本更新记录（已内嵌至安装包）
├── openxr_action_map.tres      # 多手柄 OpenXR 输入映射（Touch、Index、Vive、WMR、Simple、手势）
├── project.godot               # Godot 4.7 项目配置
└── export_presets.cfg          # Meta Quest 3、Windows 桌面、Pico 与 Android XR 导出预设
```

---

## 从源码构建

### Meta Quest 3 / Pico / Android XR
- **环境要求：** Godot 4.7.2-stable（含 Android 导出模板）、Android SDK（API 34/35 / minSdk 29）、JDK 17。
- 将 Godot 4.7.2 Android 导出模板（`android_source.zip`）中的 `godot-lib.template_debug.aar` 与 `godot-lib.template_release.aar` 复制到 `android/build/libs/debug/` 与 `android/build/libs/release/`（切勿覆盖 `build.gradle` 或 `src/`）。
- 导出并安装：
  ```bash
  godot --headless --export-debug "Meta Quest 3" "builds/PW-VR-Player-v1.5.5-Quest3.apk"
  godot --headless --export-debug "Pico" "builds/PW-VR-Player-v1.5.5-Pico.apk"
  godot --headless --export-debug "Android XR" "builds/PW-VR-Player-v1.5.5-AndroidXR.apk"
  adb install -r builds/PW-VR-Player-v1.5.5-Quest3.apk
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
