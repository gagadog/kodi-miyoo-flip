#!/bin/bash
# 生成可分发的 zip（App/Kodi + Emu/KODI 分类 + 说明）
set -e
STAGE=/home/wang/miyoo-kodi/zipstage
OUT=/mnt/d/wendang/默认项目/miyoo-sdk/kodi/out
REPO=/mnt/d/wendang/默认项目/miyoo-sdk/kodi
ZIP="${1:-$OUT/Kodi-Miyoo-Flip-trial.zip}"
rm -rf "$STAGE"
mkdir -p "$STAGE/App" "$STAGE/Emu"
cp -aL /home/wang/miyoo-kodi/package/Kodi "$STAGE/App/Kodi"
cp -a "$REPO/emu-kodi" "$STAGE/Emu/KODI"
chmod 755 "$STAGE/Emu/KODI/launch.sh"
cat > "$STAGE/README.txt" <<'EOF'
Kodi 19.4 for Miyoo Flip (原版系统, RK3566)

安装:
  1. 把 App 和 Emu 两个文件夹复制到 SD 卡根目录（和已有的合并）
  2. 重启设备，或重新进入主界面让 MainUI 扫描
  3. App 列表里点 “Kodi”；或在「游戏」分类里点 “Kodi 视频”

看视频:
  - 把视频/音乐/播放列表放到 SD 卡 /Video 目录（没有就新建）
  - 进入「游戏」→ Kodi 视频，选文件就会用 Kodi 打开
  - 支持 m3u / m3u8 / pls 播放列表（IPTV 之类也行）
  - 列表现成的封面放 /Imgs/Video，文件名和视频同名

操作:
  D-pad  移动    A 确认    B 返回
  X 菜单   Y 信息   L1/R1 翻页   START 播放/暂停
  长按 START+SELECT 1.5 秒 = 强制关闭 Kodi（卡住时用）
  手柄由 miyoo-kodi-input 映射成键盘，不再依赖 Kodi 的 peripheral.joystick
  截图: F12（外接键盘）

说明:
  - 界面: Mali-G52 GLES 硬加速, GBM 直接接管 /dev/dri/card0
  - 皮肤: Kodi 自带 Estuary, 字号已放大 1.3 倍适配 640x480
  - 想换更大/不同风格: 设置 → 界面 → 皮肤 (包里也带 Estouchy)
  - 视频: RKMPP 硬解 H.264/HEVC（DRM PRIME 零拷贝），1080p 流畅
  - 硬解设置已默认开启；如需关掉: 设置 → 播放器 → 视频 → DRM PRIME
  - 界面中文, Arial 字体, Estuary 皮肤（字号 ×1.3）
  - 退出 Kodi 会自动恢复原版 UI
  - 若 Kodi 卡死且手柄无响应: adb shell killall -9 kodi.bin; adb shell /etc/init.d/S60mainui start
  - 如果方向键/按键没反应，把 /mnt/SDCARD/App/Kodi/kodi-launch.log 发我
    （里面有 axis/btn 原始事件，用来校准映射）

不是 Miyoo 官方项目，安装有风险，自行承担。
EOF
cd "$STAGE"
rm -f "$ZIP"
zip -r -1 -q "$ZIP" App Emu README.txt
ls -lh "$ZIP"
