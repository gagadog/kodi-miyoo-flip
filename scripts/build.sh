#!/bin/bash
# 用法: build.sh defconfig | config | build [目标]
set -e
BR=/home/wang/miyoo-kodi/buildroot
EXT=/home/wang/miyoo-kodi/br2-external
OUT=/home/wang/miyoo-kodi/output
JOBS=${JOBS:-14}
cd "$BR"
cmd="${1:-build}"
case "$cmd" in
  defconfig)
    make BR2_EXTERNAL="$EXT" O="$OUT" miyoo_kodi_defconfig
    ;;
  config)
    make BR2_EXTERNAL="$EXT" O="$OUT" menuconfig
    ;;
  savedefconfig)
    make BR2_EXTERNAL="$EXT" O="$OUT" savedefconfig
    cp "$OUT/defconfig" "$EXT/configs/miyoo_kodi_defconfig"
    ;;
  build)
    shift || true
    make BR2_EXTERNAL="$EXT" O="$OUT" -j"$JOBS" "$@"
    ;;
  *)
    echo "unknown: $cmd"; exit 1;;
esac
