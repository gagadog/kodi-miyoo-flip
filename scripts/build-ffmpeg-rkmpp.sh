#!/bin/bash
# 交叉编译 jjm2473/ffmpeg-rk 4.4（FFmpeg 4.4 ABI 58 + RKMPP 硬解）
# 产物: /home/wang/ffmpeg-rk-build/out/lib/libav*.so.*
set -e
TOP=/home/wang/ffmpeg-rk-build
TC=/home/wang/miyoo-kodi/toolchain
SYS=$TC/aarch64-buildroot-linux-gnu/sysroot
SRC=$TOP/src
PREFIX=$TOP/out
TGZ=/home/wang/ffmpeg-rk-4.4.tar.gz

mkdir -p "$TOP"
if [ ! -d "$SRC" ]; then
  [ -f "$TGZ" ] || { echo "缺少 $TGZ"; exit 1; }
  mkdir -p "$SRC"
  tar -xzf "$TGZ" -C "$SRC" --strip-components=1
fi

cd "$SRC"
make distclean >/dev/null 2>&1 || true

# 交叉 pkg-config：Buildroot 产出的 wrapper（需要它自带的 libpkgconf）
export LD_LIBRARY_PATH="$TC/lib:$LD_LIBRARY_PATH"
export PKG_CONFIG="$TC/bin/pkg-config"
export PKG_CONFIG_LIBDIR="$SYS/usr/lib/pkgconfig"
export PKG_CONFIG_SYSROOT_DIR="$SYS"

./configure \
  --pkg-config="$PKG_CONFIG" \
  --prefix="$PREFIX" \
  --enable-cross-compile --arch=aarch64 --target-os=linux \
  --cross-prefix="$TC/bin/aarch64-buildroot-linux-gnu-" \
  --sysroot="$SYS" \
  --enable-shared --disable-static \
  --enable-rkmpp --enable-libdrm \
  --enable-gpl --enable-version3 \
  --disable-doc --disable-debug --disable-stripping \
  --extra-cflags="-I$SYS/usr/include" \
  --extra-ldflags="-L$SYS/usr/lib" \
  --pkg-config-flags="--static"

make -j"$(nproc)"
make install

echo "== decoders =="
"$PREFIX"/bin/ffmpeg -hide_banner -decoders 2>/dev/null | grep rkmpp | head
echo "== libs =="
ls "$PREFIX/lib" | grep -E 'libav(codec|format|util|filter|device|swscale|swresample)'
