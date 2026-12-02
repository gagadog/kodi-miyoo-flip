#!/bin/bash
# 启动 Buildroot 构建（日志写到 /home/wang/miyoo-kodi/build.log）
set -e
# WSL 默认会把 Windows PATH 带进来（含空格），Buildroot 直接拒绝
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
BR=/home/wang/miyoo-kodi/buildroot
EXT=/home/wang/miyoo-kodi/br2-external
OUT=/home/wang/miyoo-kodi/output
LOG=/home/wang/miyoo-kodi/build.log
cd "$BR"
echo "=== start $(date -Is) ===" > "$LOG"
make BR2_EXTERNAL="$EXT" O="$OUT" -j"${JOBS:-14}" "${@:-kodi}" >> "$LOG" 2>&1
rc=$?
echo "=== done rc=$rc $(date -Is) ===" >> "$LOG"
exit $rc
