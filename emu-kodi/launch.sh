#!/bin/sh
# 「游戏」列表里的 Kodi 视频分类：
#   - 选中视频/音频时，MainUI 会把文件路径作为 $1 传进来，这里转成绝对路径
#   - 直接调 App/Kodi 的启动器（负责停 UI、单实例、退出后恢复 MainUI）
DIR=$(cd "$(dirname "$0")" && pwd)
APP=/mnt/SDCARD/App/Kodi

if [ ! -x "$APP/launch.sh" ]; then
  echo "Kodi 未安装: $APP/launch.sh" >&2
  exit 1
fi

resolve() {
  p=$1
  case "$p" in
    /*) printf '%s\n' "$p"; return ;;
  esac
  for base in "$DIR" /mnt/SDCARD; do
    if [ -e "$base/$p" ]; then
      (cd "$base" && printf '%s\n' "$(pwd)/$p")
      return
    fi
  done
  printf '%s\n' "$p"
}

if [ -n "$1" ]; then
  FILE=$(resolve "$1")
  exec "$APP/launch.sh" "$FILE"
fi

exec "$APP/launch.sh"
