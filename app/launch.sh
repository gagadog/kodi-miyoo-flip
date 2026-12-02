#!/bin/sh
# Kodi launcher for Miyoo Flip (GBM + Mali-G52)
# 停原版 UI -> 跑 Kodi -> 退出后恢复 UI
trap '' HUP

DIR=$(cd "$(dirname "$0")" && pwd)
LOG="$DIR/kodi-launch.log"
LOCK=/tmp/miyoo-kodi.lock
log() { echo "[$(date +%H:%M:%S)] $*" >> "$LOG"; }

# 单实例：避免重复启动时 Kodi 和 MainUI 抢 DRM 造成闪屏
if [ -d "$LOCK" ]; then
  if pgrep -x kodi.bin >/dev/null 2>&1; then
    exit 0
  fi
  rmdir "$LOCK" 2>/dev/null
fi
mkdir "$LOCK" 2>/dev/null || exit 0

cleanup() {
  trap - EXIT INT TERM
  [ -n "$INPUT_PID" ] && kill "$INPUT_PID" 2>/dev/null
  # 如果还有 Kodi 在跑（例如被另一个实例拉起），不要恢复 UI
  if pgrep -x kodi.bin >/dev/null 2>&1; then
    log "Kodi 仍在运行，保留当前画面"
  else
    log "恢复原版 UI"
    for p in $(pgrep -f runmiyoo 2>/dev/null); do kill -9 "$p" 2>/dev/null; done
    killall -9 MainUI >/dev/null 2>&1
    sleep 1
    # 注意：必须清掉 Kodi 的 LD_LIBRARY_PATH / PYTHONHOME 等，否则 MainUI 会继承
    env -u KODI_HOME -u KODI_TEMP -u MIYOO_KODI_DETACHED \
        -u LD_LIBRARY_PATH -u PYTHONHOME -u FONTCONFIG_FILE \
        -u XKB_CONFIG_ROOT -u XDG_RUNTIME_DIR \
        HOME=/root setsid /usr/miyoo/bin/runmiyoo.sh >/dev/null 2>&1 </dev/null &
  fi
  rmdir "$LOCK" 2>/dev/null
}

if [ -z "$MIYOO_KODI_DETACHED" ]; then
  MIYOO_KODI_DETACHED=1
  export MIYOO_KODI_DETACHED
  trap cleanup EXIT INT TERM
  exec setsid "$0" "$@"
fi

trap cleanup EXIT INT TERM
export PATH=/usr/local/sbin:/usr/local/bin:/sbin:/bin:/usr/sbin:/usr/bin
log "===== Kodi 启动 ====="

# 1. 停原版 UI（MainUI + runmiyoo 循环）
/etc/init.d/S60mainui stop >/dev/null 2>&1
i=0
while [ $i -lt 50 ]; do
  for p in $(pgrep -f runmiyoo 2>/dev/null); do kill -9 "$p" 2>/dev/null; done
  killall -9 MainUI >/dev/null 2>&1
  if ! pgrep -f runmiyoo >/dev/null 2>&1 && ! pgrep MainUI >/dev/null 2>&1; then
    break
  fi
  sleep 0.2
  i=$((i+1))
done
sleep 1
# 再确认一次，防止旧 launcher 的 cleanup 刚把 runmiyoo 拉起来
for p in $(pgrep -f runmiyoo 2>/dev/null); do kill -9 "$p" 2>/dev/null; done
killall -9 MainUI >/dev/null 2>&1
sleep 1

# 2. 性能模式
for c in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
  echo performance > "$c" 2>/dev/null
done

# 3. 环境
export HOME="$DIR"
export KODI_HOME="$DIR"
export KODI_TEMP="$DIR/portable_data/temp"
export LD_LIBRARY_PATH="$DIR/lib:/usr/lib"
export FONTCONFIG_FILE="$DIR/fonts.conf"
export XKB_CONFIG_ROOT="$DIR/share/X11/xkb"
export XDG_RUNTIME_DIR=/tmp/xdg-kodi
mkdir -p "$XDG_RUNTIME_DIR" "$KODI_TEMP"
chmod 700 "$XDG_RUNTIME_DIR"
export LANG=C.UTF-8
[ -d "$DIR/python/lib/python3.10" ] && export PYTHONHOME="$DIR/python"

# 4. 手柄 -> 键盘（Kodi 的 peripheral.joystick 对 MIYOO Player1 没有可用映射）
if [ ! -e /dev/input/js0 ] && [ -x /usr/miyoo/bin/miyoo_inputd ]; then
  /usr/miyoo/bin/miyoo_inputd >/dev/null 2>&1 &
  sleep 0.5
fi
INPUT_PID=
if [ -x "$DIR/miyoo-kodi-input" ]; then
  killall -9 miyoo-kodi-input >/dev/null 2>&1
  "$DIR/miyoo-kodi-input" >> "$LOG" 2>&1 &
  INPUT_PID=$!
  sleep 0.5
fi

# 6. 跑 Kodi（-p = portable，数据都在 SD 上）
# 从「游戏 / Kodi 视频」分类启动时会带一个视频路径（$1），Kodi 直接播放
cd "$DIR" || exit 1
log "exec kodi.bin $*"
./kodi.bin -p "$@" >> "$LOG" 2>&1
rc=$?
log "Kodi 退出 rc=$rc"
exit $rc
