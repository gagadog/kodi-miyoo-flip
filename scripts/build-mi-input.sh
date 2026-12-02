#!/bin/bash
set -e
TC=/home/wang/miyoo-kodi/toolchain
SYS="$TC/aarch64-buildroot-linux-gnu/sysroot"
SRC="/mnt/d/wendang/默认项目/miyoo-sdk/kodi/tools/miyoo-kodi-input.c"
OUT="/home/wang/miyoo-kodi/package/miyoo-kodi-input"
"$TC/bin/aarch64-buildroot-linux-gnu-gcc" --sysroot="$SYS" -O2 -Wall -o "$OUT" "$SRC"
file "$OUT"
