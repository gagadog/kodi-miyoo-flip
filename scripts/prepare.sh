#!/bin/bash
# 准备 WSL 侧构建目录：buildroot + br2-external 副本 + libmali 二进制
set -e

REPO="/mnt/d/wendang/默认项目/miyoo-sdk/kodi"
SDK="/mnt/d/wendang/默认项目/miyoo-sdk/sdk/miyoo355_sdk_release/staging"
TOPDIR="/home/wang/miyoo-kodi"
BR="$TOPDIR/buildroot"
DEST="$TOPDIR/br2-external"
BRTAR="/home/wang/dl/buildroot-2022.11.3.tar.gz"

mkdir -p "$TOPDIR" "$DEST" /home/wang/dl

# 1. buildroot
if [ ! -d "$BR" ]; then
  if [ ! -f "$BRTAR" ]; then
    echo "下载 buildroot..."
    curl -L -o "$BRTAR" https://buildroot.org/downloads/buildroot-2022.11.3.tar.gz
  fi
  tar -xzf "$BRTAR" -C "$TOPDIR"
  mv "$TOPDIR/buildroot-2022.11.3" "$BR"
fi

# 2. external tree（去掉二进制，下面单独从 SDK 拷）
rsync -a --delete "$REPO/br2-external/" "$DEST/"

# 3. libmali 文件
F="$DEST/package/libmali/files"
rm -rf "$F"
mkdir -p "$F/include" "$F/lib" "$F/pkgconfig"
cp -a "$SDK/usr/include/GLES2" "$F/include/"
cp -a "$SDK/usr/include/GLES3" "$F/include/"
mkdir -p "$F/include/KHR"
cp -a "$SDK/usr/include/KHR/." "$F/include/KHR/" 2>/dev/null || true
cp -a "$SDK/usr/include/gbm.h" "$F/include/"
cp -a "$SDK/usr/lib/libmali.so.1.9.0" "$F/lib/"
cp -a "$SDK/usr/lib/libmali_hook.so.1.9.0" "$F/lib/"
cp -a "$SDK/usr/lib/libmali_hook_injector.a" "$F/lib/" 2>/dev/null || true
cp -a "$SDK/usr/lib/libEGL.so.1" "$F/lib/"
cp -a "$SDK/usr/lib/libGLESv2.so.2" "$F/lib/"
cp -a "$SDK/usr/lib/libgbm.so.1" "$F/lib/"
cp -a "$SDK/usr/lib/pkgconfig/egl.pc" "$F/pkgconfig/"
cp -a "$SDK/usr/lib/pkgconfig/glesv2.pc" "$F/pkgconfig/"
cp -a "$SDK/usr/lib/pkgconfig/gbm.pc" "$F/pkgconfig/"
cp -a "$SDK/usr/lib/pkgconfig/mali.pc" "$F/pkgconfig/"

echo "OK: $DEST"
du -sh "$DEST/package/libmali/files"
