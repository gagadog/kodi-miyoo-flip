# Kodi 19.4 for Miyoo Flip（原版系统 / RK3566）

用 Miyoo 官方 SDK 的 aarch64 工具链交叉编译 Kodi 19.4 Matrix，直接跑在原版
Buildroot 系统上：不 chroot、不装 Debian、不依赖 Weston/X11。

- GPU：Mali-G52，EGL + GLES 3.2，DRM/GBM 直接接管 `/dev/dri/card0`（640×480）
- 视频：**RKMPP 硬解（H.264 / HEVC）**，DRM PRIME 零拷贝
- 音频：ALSA（rk817）
- 手柄：`miyoo_inputd` 的 “MIYOO Player1” → `miyoo-kodi-input` 映射成键盘
- 安装位置：`/mnt/SDCARD/App/Kodi/`，主界面 App 列表显示 **Kodi**
- 「游戏」分类里另有 **Kodi 视频**（`Emu/KODI`），列出 `/Video` 下的视频/播放列表
- 界面：Estuary 皮肤（字号整体放大 1.3 倍适配 640×480）、Arial 字体、中文

## 安装（开箱包）

1. 解压 `Kodi-Miyoo-Flip-1.0.zip`（[Release 下载](https://github.com/gagadog/kodi-miyoo-flip/releases/latest)）
2. 把里面的 `App` 和 `Emu` 文件夹放到 SD 卡根目录，和已有的合并
3. 重启设备，或在主界面重新扫描
4. App 列表 → **Kodi**；或「游戏」→ **Kodi 视频**

## 截图

![主界面](docs/screenshots/home.png)

![1080p 硬解播放](docs/screenshots/video-1080p.png)

操作：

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

## 视频 / 播放列表

`/mnt/SDCARD/Video` 里的文件会出现在「游戏」→ **Kodi 视频** 的列表里，选中就直接用
Kodi 打开。支持视频、音乐、图片，以及 `m3u` / `m3u8` / `pls` 播放列表（IPTV 也行）。

- 封面放 `/mnt/SDCARD/Imgs/Video`，和视频同名
- 列表为空时这个分类可能不显示，先放一个文件进去
- Kodi 启动约 8–10 秒，比 FFPLAY/MPV 慢；优势是媒体库、字幕、插件
- 音频统一重采样到 48kHz（`App/Kodi/.asoundrc`）：RK817 在 96kHz 下会 underrun，
  表现为切视频时转圈、爆音、画面卡住

## 插件源

- 官方库：`http://mirrors.tuna.tsinghua.edu.cn/kodi/addons/matrix`（HTTP 直连）
- 中文库：`repository.xbmc-addons-chinese`（taxigps，matrix 分支）
  - 地址是上游 `raw.githubusercontent.com`
  - 通过 `system/addon-manifest.xml` 预启用，不需要预置 Addons DB
  - 网络访问不到 GitHub raw 时需要代理/加速
- 已开启“未知来源”，可以装 zip

## 界面 / 字体

默认用 Kodi 自带的 **Estuary**，`package.sh` 会把它的字号整体放大 1.3 倍，适配
640×480。觉得字还小/想换风格：**设置 → 界面 → 皮肤**，包里也带了 Estouchy
（它的部分对话框导航有 bug，已用 `assets/skin-fixes/` 打过补丁）。

## 构建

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

## 关键实现点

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

## 已知限制

- 硬解支持 **H.264 / HEVC**（RKMPP，DRM PRIME 零拷贝）；VP9/AV1 等仍会回退到软解。
- 中文插件库依赖 GitHub raw 的可达性。
- `libmali` 是厂商闭源用户态驱动，随包分发前请阅读 `LICENSE-libmali.txt`。

## 授权

- Kodi 本身是 GPL-2.0；对应源码/构建脚本见本仓库和 Kodi 官方源码。
- `libmali` 驱动来自 Miyoo Flip SDK，遵循其 EULA（包内 `LICENSE-libmali.txt`）。
- 第三方插件（中文库）版权归各自作者，本仓库不内置其 zip。
