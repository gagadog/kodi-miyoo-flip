#!/bin/bash
# 把 SDK 工具链解压到无空格路径（Buildroot 的 external toolchain 检测会把
# "Miyoo Flip SDK" 里的空格当成分隔符），并切换 defconfig
set -e
TGZ="/mnt/d/wendang/默认项目/miyoo-sdk/Miyoo Flip SDK/aarch64-rk3566-gcc.tgz"
DST="/home/wang/miyoo-kodi/toolchain"
if [ ! -x "$DST/bin/aarch64-buildroot-linux-gnu-gcc" ]; then
  echo "解压工具链 229MB ..."
  rm -rf "$DST"
  mkdir -p "$DST"
  tar -xzf "$TGZ" -C "$DST" --strip-components=1
fi
ls -l "$DST/bin/aarch64-buildroot-linux-gnu-gcc"
ls -l "$DST/aarch64-buildroot-linux-gnu/sysroot/usr/include/linux/version.h"
"$DST/bin/aarch64-buildroot-linux-gnu-gcc" -dumpversion
"$DST/bin/aarch64-buildroot-linux-gnu-gcc" -print-sysroot

# defconfig 指向副本
DEF="/mnt/d/wendang/默认项目/miyoo-sdk/kodi/br2-external/configs/miyoo_kodi_defconfig"
sed -i 's|^BR2_TOOLCHAIN_EXTERNAL_PATH=.*|BR2_TOOLCHAIN_EXTERNAL_PATH="/home/wang/miyoo-kodi/toolchain"|' "$DEF"
grep TOOLCHAIN_EXTERNAL_PATH "$DEF"
cp "$DEF" /home/wang/miyoo-kodi/br2-external/configs/
bash "/mnt/d/wendang/默认项目/miyoo-sdk/kodi/scripts/build.sh" defconfig >/tmp/def3.log 2>&1
tail -3 /tmp/def3.log
