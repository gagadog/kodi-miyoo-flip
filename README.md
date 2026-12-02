# Kodi 19.4 for Miyoo Flip（原版系统 / RK3566）· Stock Firmware

[中文](#中文) · [English](#english)

![主界面 / Home](docs/screenshots/home.png)

![1080p 硬解播放 / 1080p hardware decode](docs/screenshots/video-1080p.png)

---

## 中文

用 Miyoo 官方 SDK 的 aarch64 工具链交叉编译 Kodi 19.4 Matrix，直接跑在原版
Buildroot 系统上：不 chroot、不装 Debian、不依赖 Weston/X11。

- GPU：Mali-G52，EGL + GLES 3.2，DRM/GBM 直接接管 `/dev/dri/card0`（640×480）
- 视频：**RKMPP 硬解（H.264 / HEVC）**，DRM PRIME 零拷贝
- 音频：ALSA（rk817），统一重采样到 48kHz
- 手柄：`miyoo_inputd` 的 “MIYOO Player1” → `miyoo-kodi-input` 映射成键盘
- 安装位置：`/mnt/SDCARD/App/Kodi/`，主界面 App 列表显示 **Kodi**
- 「游戏」分类里另有 **Kodi 视频**（`Emu/KODI`），列出 `/Video` 下的视频/播放列表
- 界面：Estuary 皮肤（字号整体放大 1.3 倍适配 640×480）、Arial 字体、中文

### 安装（开箱包）

1. 解压 `Kodi-Miyoo-Flip-1.0.zip`（[Release 下载](https://github.com/gagadog/kodi-miyoo-flip/releases/latest)）
2. 把里面的 `App` 和 `Emu` 文件夹放到 SD 卡根目录，和已有的合并
3. 重启设备，或在主界面重新扫描
4. App 列表 → **Kodi**；或「游戏」→ **Kodi 视频**

### 操作

| 按键 | 功能 |
|---|---|
| D-pad / 左摇杆 | 移动 |
| A | 确认 |
| B | 返回 |
| X | 菜单 |
| Y | 信息 |
| L1 / R1 | 上/下翻页 |
| START | 播放/暂停 |
| **长按 START+SELECT** | **强制关闭 Kodi**（约 1.5 秒，先 SIGTERM 再 SIGKILL） |

退出 Kodi 会自动恢复原版 UI。若手柄也无响应：

```bash
adb shell "killall -9 kodi.bin; /etc/init.d/S60mainui start"
```

### 视频 / 播放列表

`/mnt/SDCARD/Video` 里的文件会出现在「游戏」→ **Kodi 视频** 的列表里，选中就直接用
Kodi 打开。支持视频、音乐、图片，以及 `m3u` / `m3u8` / `pls` 播放列表（IPTV 也行）。

- 封面放 `/mnt/SDCARD/Imgs/Video`，和视频同名
- 列表为空时这个分类可能不显示，先放一个文件进去
- Kodi 启动约 8–10 秒，比 FFPLAY/MPV 慢；优势是媒体库、字幕、插件
- 音频统一重采样到 48kHz（`App/Kodi/.asoundrc`）：RK817 在 96kHz 下会 underrun，
  表现为切视频时转圈、爆音、画面卡住

### 插件源

- 官方库：`http://mirrors.tuna.tsinghua.edu.cn/kodi/addons/matrix`（HTTP 直连）
- 中文库：`repository.xbmc-addons-chinese`（taxigps，matrix 分支）
  - 地址是上游 `raw.githubusercontent.com`
  - 通过 `system/addon-manifest.xml` 预启用，不需要预置 Addons DB
  - 网络访问不到 GitHub raw 时需要代理/加速
- 已开启“未知来源”，可以装 zip

### 界面 / 字体

默认用 Kodi 自带的 **Estuary**，`package.sh` 会把它的字号整体放大 1.3 倍，适配
640×480。觉得字还小/想换风格：**设置 → 界面 → 皮肤**，包里也带了 Estouchy
（它的部分对话框导航有 bug，已用 `assets/skin-fixes/` 打过补丁）。

### 构建

前提：WSL2 Ubuntu 24.04，`build-essential bison flex gawk gettext
libncurses-dev unzip bc rsync cpio python3`，至少 20 GB 空闲；Miyoo Flip SDK。

```bash
cd miyoo-sdk/kodi
bash scripts/prepare.sh          # buildroot 2022.11.3 + libmali 头文件/库
bash scripts/setup-toolchain.sh  # SDK 工具链放到无空格路径
bash scripts/run-build.sh        # 完整构建（日志 /home/wang/miyoo-kodi/build.log）
# 硬解：编译带 RKMPP 的 ffmpeg 4.4（预先下载 jjm2473/ffmpeg-rk 的 4.4 分支到 /home/wang/ffmpeg-rk-4.4.tar.gz）
bash scripts/build-ffmpeg-rkmpp.sh
bash scripts/package.sh          # 生成 package/Kodi（自动替换 libav*）
bash scripts/make-zip.sh         # 生成 out/Kodi-Miyoo-Flip-*.zip
```

> 工具链必须放到无空格路径：SDK 目录名 `Miyoo Flip SDK` 里的空格会被
> Buildroot 的 external toolchain 检测当成参数分隔符。

构建脚本里的 `/home/wang/miyoo-kodi` 是本机路径，换机器时改 `scripts/*.sh`
顶部的 `TOP`/`REPO` 变量即可。

### 关键实现点

| 问题 | 处理 |
|---|---|
| SDK 的 `libEGL.so.1` / `libGLESv2.so.2` / `libgbm.so.1` 是 0 导出符号的空壳 | 链接时把 `libEGL.so` 等指向 `libmali.so`，Kodi 的 `NEEDED` 为 `libmali.so.1` |
| SDK 的 EGL 头没有 `EGL_PLATFORM_GBM_KHR` | 用 Buildroot `mesa3d-headers` 的 Khronos EGL 头 |
| Mali 只声明 `EGL_KHR_platform_gbm`，Kodi 19.4 找 `EGL_MESA_platform_gbm` | `patches/kodi/0001-gbm-egl-khr-platform.patch` |
| Kodi 的 GBM 缓冲在 Mali 上会导致 `EGL_BAD_ALLOC` | `patches/kodi/0002-gbm-cap-locked-buffers.patch` |
| **原版系统的 libmali 在 Kodi GBM 路径下黑屏** | 随包携带 SDK 的 g13p0 `libmali.so.1`（见 `LICENSE-libmali.txt`） |
| Kodi 自带 CA 太旧，HTTPS 报 Error(60) | 使用系统 CA bundle |
| Kodi 19.4 用 ffmpeg 4.4，没有 rkmpp 解码器 | 用 `jjm2473/ffmpeg-rk` 的 4.4 分支（同样 ABI 58）替换 `libav*`；Kodi 的 DRM PRIME 解码器会自动选 `h264_rkmpp` / `hevc_rkmpp`，GPU 直接上屏 |
| DRM PRIME 解码开关默认关闭 | `guisettings.xml` 预置 `videoplayer.useprimedecoder=1`、`useprimerenderer=1`（GLES） |
| 96kHz 音轨的片子会卡住/转圈、爆音 | RK817/I2S 在 96k 下 TX FIFO underrun；`app/.asoundrc` 把默认 PCM 固定重采样到 48k（只影响 Kodi） |
| 官方源 302 到 TLS 在 Kodi 里失败 | 官方源索引/zip 改清华 HTTP 直连 |
| **Kodi 19 只刷新带 `<checksum>` 的仓库目录** | 官方库保留 md5 校验（`mirrors.kodi.tv/addons/matrix/addons.xml.md5`），中文库用上游 `.md5`；缺这行插件库会一直显示「无法连接」 |
| 清华镜像没有每个 zip 的 `.sha256` | 去掉官方库的 `<hashes>sha256</hashes>`，否则所有插件都会卡在「校验失败」 |
| 中文库不支持 `file://` | 默认走上游 GitHub raw |
| 手柄不是键盘、peripheral.joystick 无映射 | `miyoo-kodi-input` 读 `/dev/input/js0` 发键盘事件 |
| Estouchy 皮肤的对话框 `onup>50</onup>`/`ondown>49</ondown>` 指向不存在的控件 | `assets/skin-fixes/` 覆盖修好的 XML（Estuary 无此问题） |
| 640×480 用 1080p 皮肤字太小 | 默认 Estuary，`package.sh` 把 `Font.xml` 字号 ×1.3 |

### 已知限制

- 硬解支持 **H.264 / HEVC**（RKMPP，DRM PRIME 零拷贝）；VP9/AV1 等仍会回退到软解。
- 中文插件库依赖 GitHub raw 的可达性。
- `libmali` 是厂商闭源用户态驱动，随包分发前请阅读 `LICENSE-libmali.txt`。

---

## English

Kodi 19.4 Matrix cross-compiled with Miyoo's official aarch64 SDK, running directly on
the stock Buildroot system — no chroot, no Debian, no Weston/X11.

- GPU: Mali-G52, EGL + GLES 3.2, GBM drives `/dev/dri/card0` directly (640×480)
- Video: **RKMPP hardware decoding (H.264 / HEVC)**, DRM PRIME zero-copy
- Audio: ALSA (rk817), everything resampled to 48 kHz
- Gamepad: `miyoo_inputd`'s “MIYOO Player1” → `miyoo-kodi-input` keyboard bridge
- Installed at `/mnt/SDCARD/App/Kodi/`, listed as **Kodi** in the stock App menu
- Adds a **Kodi Video** entry under Games (`Emu/KODI`) listing `/Video`
- UI: Estuary skin with fonts scaled ×1.3 for the 640×480 screen, Arial, Chinese

### Install

1. Download `Kodi-Miyoo-Flip-1.0.zip` from [Releases](https://github.com/gagadog/kodi-miyoo-flip/releases/latest)
2. Merge the `App` and `Emu` folders into the root of your SD card
3. Reboot, or rescan apps from the stock UI
4. Open **Kodi** from the App list, or **Games → Kodi Video**

### Controls

| Button | Action |
|---|---|
| D-pad / left stick | Navigate |
| A | Select |
| B | Back |
| X | Context menu |
| Y | Info |
| L1 / R1 | Page up / down |
| START | Play / pause |
| **Hold START+SELECT** | **Force-quit Kodi** (~1.5 s; SIGTERM then SIGKILL) |

Exiting Kodi restores the stock UI automatically. If the gamepad is unresponsive:

```bash
adb shell "killall -9 kodi.bin; /etc/init.d/S60mainui start"
```

### Video / playlists

Files under `/mnt/SDCARD/Video` show up in **Games → Kodi Video**; selecting one opens it
in Kodi. Videos, music, pictures and `m3u` / `m3u8` / `pls` playlists (IPTV lists work too).

- Thumbnails go in `/mnt/SDCARD/Imgs/Video`, same basename as the video
- If the folder is empty the entry may be hidden — drop a file in first
- Kodi takes ~8–10 s to start, slower than FFPLAY/MPV; the upside is library, subtitles, add-ons
- Audio is resampled to 48 kHz (`App/Kodi/.asoundrc`): the RK817 underruns at 96 kHz,
  which shows up as spinner/popping/stutter when switching videos

### Add-on repositories

- Official: `http://mirrors.tuna.tsinghua.edu.cn/kodi/addons/matrix` (plain HTTP mirror)
- Chinese: `repository.xbmc-addons-chinese` (taxigps, matrix branch)
  - Points at upstream `raw.githubusercontent.com`
  - Pre-enabled through `system/addon-manifest.xml`, no prebuilt Addons DB needed
  - Needs a proxy/VPN if GitHub raw is unreachable
- Unknown sources are enabled, so zip installs work

### UI / fonts

Estuary (Kodi's default skin) with all font sizes scaled ×1.3 by `package.sh` for the
640×480 panel. To change: **Settings → Interface → Skin**; Estouchy is bundled too
(its dialog navigation is patched via `assets/skin-fixes/`).

### Build

Requirements: WSL2 Ubuntu 24.04, `build-essential bison flex gawk gettext
libncurses-dev unzip bc rsync cpio python3`, ≥20 GB free, Miyoo Flip SDK.

```bash
cd miyoo-sdk/kodi
bash scripts/prepare.sh          # Buildroot 2022.11.3 + libmali headers/libs
bash scripts/setup-toolchain.sh  # copy the SDK toolchain to a space-free path
bash scripts/run-build.sh        # full build (log: /home/wang/miyoo-kodi/build.log)
# hardware decode: build FFmpeg 4.4 with RKMPP
# (pre-download jjm2473/ffmpeg-rk branch 4.4 to /home/wang/ffmpeg-rk-4.4.tar.gz)
bash scripts/build-ffmpeg-rkmpp.sh
bash scripts/package.sh          # produce package/Kodi (swaps libav*)
bash scripts/make-zip.sh         # produce out/Kodi-Miyoo-Flip-*.zip
```

> The toolchain must live on a path without spaces: the space in `Miyoo Flip SDK`
> is treated as an argument separator by Buildroot's external toolchain probe.

`/home/wang/miyoo-kodi` is the author's local path; adjust `TOP`/`REPO` at the top of
`scripts/*.sh` when building elsewhere.

### Implementation notes

| Problem | Fix |
|---|---|
| SDK `libEGL.so.1` / `libGLESv2.so.2` / `libgbm.so.1` are stubs with zero exports | Link `libEGL.so` etc. against `libmali.so`; Kodi's `NEEDED` becomes `libmali.so.1` |
| SDK EGL headers lack `EGL_PLATFORM_GBM_KHR` | Use Khronos EGL headers from Buildroot `mesa3d-headers` |
| Mali only advertises `EGL_KHR_platform_gbm`, Kodi 19.4 looks for `EGL_MESA_platform_gbm` | `patches/kodi/0001-gbm-egl-khr-platform.patch` |
| Kodi's GBM buffers hit `EGL_BAD_ALLOC` on Mali | `patches/kodi/0002-gbm-cap-locked-buffers.patch` |
| **Stock libmali renders black in Kodi's GBM path** | Ship the SDK's g13p0 `libmali.so.1` (see `LICENSE-libmali.txt`) |
| Kodi's bundled CA is too old, HTTPS fails with Error(60) | Use the system CA bundle |
| Kodi 19.4 uses FFmpeg 4.4, which has no rkmpp decoder | Swap `libav*` for `jjm2473/ffmpeg-rk` branch 4.4 (same ABI 58); Kodi's DRM PRIME codec then picks `h264_rkmpp` / `hevc_rkmpp` and scans out directly |
| DRM PRIME decoding is off by default | `guisettings.xml` presets `videoplayer.useprimedecoder=1`, `useprimerenderer=1` (GLES) |
| 96 kHz audio tracks hang/spin/pop | RK817/I2S TX FIFO underruns at 96 kHz; `app/.asoundrc` forces the default PCM to 48 kHz (Kodi only) |
| Official repo 302-to-TLS fails in Kodi | Point index/zips at the Tsinghua HTTP mirror |
| **Kodi 19 only refreshes repo dirs that declare `<checksum>`** | Keep the md5 checksum (official: `mirrors.kodi.tv/.../addons.xml.md5`; Chinese: upstream `.md5`), otherwise the repo shows “Unable to connect” forever |
| Tsinghua does not mirror per-zip `.sha256` | Remove `<hashes>sha256</hashes>` from the official repo, otherwise every install fails verification |
| Chinese repo does not support `file://` | Uses upstream GitHub raw |
| Gamepad is not a keyboard; `peripheral.joystick` has no mapping | `miyoo-kodi-input` reads `/dev/input/js0` and emits keyboard events |
| Estouchy dialogs point `onup>50</onup>`/`ondown>49</ondown>` at non-existent controls | `assets/skin-fixes/` ships fixed XML (Estuary is unaffected) |
| 1080p skin fonts are tiny on 640×480 | Default skin is Estuary; `package.sh` scales `Font.xml` ×1.3 |

### Known limitations

- Hardware decoding covers **H.264 / HEVC** (RKMPP, zero-copy DRM PRIME); VP9/AV1 fall back to software.
- The Chinese add-on repo needs `raw.githubusercontent.com` to be reachable.
- `libmali` is a closed-source vendor driver — read `LICENSE-libmali.txt` before redistributing.

---

## 授权 / License

- Kodi 本身是 GPL-2.0 / Kodi itself is GPL-2.0; patches and build scripts live in this repo.
- `libmali` 驱动来自 Miyoo Flip SDK，遵循其 EULA（包内 `LICENSE-libmali.txt`）/
  `libmali` comes from the Miyoo Flip SDK under its EULA (see `LICENSE-libmali.txt`).
- 第三方插件（中文库）版权归各自作者，本仓库不内置其 zip /
  Third-party add-ons belong to their authors; no add-on zips are bundled.
- 不是 Miyoo 官方项目，安装/刷机风险自行承担 /
  Not an official Miyoo project — install at your own risk.
