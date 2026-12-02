#!/bin/bash
# 把 Buildroot 产物打包成 SD 卡上的自包含 App/Kodi 目录
# 运行环境：WSL（root 不需要，普通用户即可）
set -e

TOP=/home/wang/miyoo-kodi
TARGET="$TOP/output/target"
SYS="$TOP/output/host/aarch64-buildroot-linux-gnu/sysroot"
REPO="/mnt/d/wendang/默认项目/miyoo-sdk/kodi"
PKG="$TOP/package/Kodi"
READELF=/usr/bin/readelf

[ -x "$TARGET/usr/lib/kodi/kodi.bin" ] || { echo "kodi.bin 不存在，先跑构建"; exit 1; }

rm -rf "$PKG"
mkdir -p "$PKG/lib" "$PKG/userdata" "$PKG/portable_data/userdata" "$PKG/share/X11"

# ---- 1. 主程序 + 数据 ----
cp -a "$TARGET/usr/lib/kodi/kodi.bin" "$PKG/kodi.bin"
cp -a "$TARGET/usr/share/kodi/." "$PKG/"
chmod 755 "$PKG/kodi.bin"

# ---- 2. 运行时库闭包 ----
# 设备自带 glibc 2.38，比 SDK 的 2.36 新，直接用设备的
is_system_lib() {
  case "$1" in
    libc.so.6|libm.so.6|libpthread.so.0|libdl.so.2|librt.so.1|libresolv.so.2|\
    libnsl.so.1|libutil.so.1|libcrypt.so.1|libanl.so.1|libBrokenLocale.so.1|\
    libthread_db.so.1|ld-linux-aarch64.so.1|libnss_*|libmvec.so.1|\
    libmali.so.1|libmali_hook.so.1|libEGL.so.1|libGLESv2.so.2|libgbm.so.1)
      return 0;;
  esac
  return 1
}

declare -A seen
queue=()
queue+=("$PKG/kodi.bin")
while IFS= read -r so; do queue+=("$so"); done < <(find "$PKG/addons" -name '*.so' -type f 2>/dev/null)

copy_dep() {
  local soname="$1"
  local f
  f=$(find "$TARGET/lib" "$TARGET/usr/lib" "$SYS/lib" "$SYS/usr/lib" -maxdepth 1 -name "$soname" \( -type f -o -type l \) 2>/dev/null | head -1)
  if [ -z "$f" ]; then
    echo "  !! 未找到依赖 $soname"
    return 1
  fi
  cp -L "$f" "$PKG/lib/$soname"
  return 0
}

i=0
while [ $i -lt ${#queue[@]} ]; do
  f="${queue[$i]}"; i=$((i+1))
  while IFS= read -r soname; do
    [ -z "$soname" ] && continue
    is_system_lib "$soname" && continue
    [ -n "${seen[$soname]:-}" ] && continue
    seen[$soname]=1
    if copy_dep "$soname"; then
      queue+=("$PKG/lib/$soname")
    fi
  done < <("$READELF" -d "$f" 2>/dev/null | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p')
done

# GPU/EGL/GLES/GBM 用设备原版 /usr/lib（厂商闭源库不随包发布）
for so in libdrm.so.2; do
  if [ ! -e "$PKG/lib/$so" ]; then
    f=$(find "$TARGET/lib" "$TARGET/usr/lib" -maxdepth 1 -name "$so" \( -type f -o -type l \) 2>/dev/null | head -1)
    [ -n "$f" ] && cp -L "$f" "$PKG/lib/$so" || true
  fi
done

# ---- 2b. 硬件解码：换成带 RKMPP 的 FFmpeg 4.4（ABI 58，和 Kodi 19.4 匹配）----
# jjm2473/ffmpeg-rk 的 4.4 分支把 rkmpp 解码器接进 libavcodec，
# Kodi 的 DRM PRIME 解码器会自动挑 h264_rkmpp / hevc_rkmpp 做零拷贝输出。
FFRK=/home/wang/ffmpeg-rk-build/out/lib
if [ -d "$FFRK" ]; then
  for so in libavcodec.so.58 libavformat.so.58 libavutil.so.56 libavfilter.so.7 \
            libavdevice.so.58 libswscale.so.5 libswresample.so.3 libpostproc.so.55; do
    [ -e "$FFRK/$so" ] && cp -L "$FFRK/$so" "$PKG/lib/"
  done
  echo "  ++ bundled rkmpp ffmpeg: $(ls "$FFRK" | grep -c '\.so\.')"
fi

# 设备原版 libmali（18.9MB 版）不支持 Kodi 的 GBM 显示，会黑屏；
# 必须随包带 SDK 里这份 g13p0 驱动（EULA 见 LICENSE-libmali.txt）
LIBMALI_SO="/mnt/d/wendang/默认项目/miyoo-sdk/sdk/miyoo355_sdk_release/staging/usr/lib/libmali.so.1.9.0"
if [ -f "$LIBMALI_SO" ]; then
  install -D -m 0755 "$LIBMALI_SO" "$PKG/lib/libmali.so.1"
  if [ -f "$REPO/assets/libmali-EULA.txt" ]; then
    install -D -m 0644 "$REPO/assets/libmali-EULA.txt" "$PKG/LICENSE-libmali.txt"
  fi
else
  echo "!! 找不到 SDK 的 libmali: $LIBMALI_SO" >&2
  exit 1
fi

# ---- 3. xkb（libinput 用）+ fontconfig ----
if [ -d "$REPO/assets/xkb" ]; then
  mkdir -p "$PKG/share/X11"
  cp -a "$REPO/assets/xkb" "$PKG/share/X11/xkb"
elif [ -d "$TARGET/usr/share/X11/xkb" ]; then
  mkdir -p "$PKG/share/X11"
  cp -a "$TARGET/usr/share/X11/xkb" "$PKG/share/X11/"
elif [ -f /mnt/d/wendang/默认项目/miyoo-sdk/dist/xkbmini.tar ]; then
  rm -rf /tmp/xkbmini-kodi
  mkdir -p /tmp/xkbmini-kodi
  tar -xf /mnt/d/wendang/默认项目/miyoo-sdk/dist/xkbmini.tar -C /tmp/xkbmini-kodi
  mkdir -p "$PKG/share/X11"
  cp -a /tmp/xkbmini-kodi/xkbmini "$PKG/share/X11/xkb"
fi

mkdir -p "$PKG/fonts"
cat > "$PKG/fonts.conf" <<'EOF'
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <dir>/usr/share/fonts</dir>
  <dir>/mnt/SDCARD/App/Kodi/fonts</dir>
  <cachedir>/tmp/fc-cache-kodi</cachedir>
</fontconfig>
EOF

# ---- 4. 配置 / 启动脚本 / 图标 ----
cp -a "$REPO/app/." "$PKG/"
# app/ 里这些是源模板，实际位置在 portable_data / addons 下
rm -f "$PKG/guisettings.xml"
rm -rf "$PKG/maps" "$PKG/addon_data"
# Estouchy 已够用；Confluence 在 19.4 上加载失败会弹「禁用插件」提示，去掉
rm -rf "$PKG/addons/skin.confluence"

# 二进制插件（peripheral.joystick 等）在 /usr/lib/kodi/addons，不在 share 下
if [ -d "$TARGET/usr/lib/kodi/addons" ]; then
  cp -a "$TARGET/usr/lib/kodi/addons/." "$PKG/addons/"
fi
if [ -d "$TARGET/usr/lib/kodi/system" ]; then
  cp -a "$TARGET/usr/lib/kodi/system/." "$PKG/system/"
fi

# Estouchy 皮肤的对话框导航有 bug：onup/ondown 指向不存在的控件 id（50/49），
# grouplist 的 onleft/onright 又指回自己，导致手柄/键盘在「添加视频源」
# 「插件信息」「文件浏览」里动不了。用修好的 XML 覆盖。
if [ -d "$REPO/assets/skin-fixes" ]; then
  cp -a "$REPO/assets/skin-fixes/." "$PKG/addons/skin.estouchy/xml/"
fi

# 640×480 小屏：Estuary 是按 1080p 设计的，字号缩到 1/3 后太小，
# 整体放大 1.3 倍（只改 Font.xml 的 <size>，不动布局）
if [ -f "$PKG/addons/skin.estuary/xml/Font.xml" ]; then
  python3 "$REPO/scripts/scale-skin-fonts.py" "$PKG/addons/skin.estuary/xml/Font.xml" 1.3
fi

# 用首次运行生成并改好默认值的 guisettings 模板（必须带 <resolutions/>）
mkdir -p "$PKG/portable_data/userdata"
if [ -f "$REPO/app/guisettings.xml" ]; then
  cp -a "$REPO/app/guisettings.xml" "$PKG/portable_data/userdata/guisettings.xml"
fi
# 允许从 zip 安装插件（未知来源）
sed -i 's#<setting id="addons.unknownsources" default="true">false</setting>#<setting id="addons.unknownsources">true</setting>#' \
  "$PKG/portable_data/userdata/guisettings.xml" 2>/dev/null || true

# ---- 插件源 / 证书 ----
# Kodi 自带的 cacert.pem 太旧，HTTPS 会报 Error(60)；换成设备系统的最新 CA
install -D -m 0644 "$REPO/assets/cacert.pem" "$PKG/system/certs/cacert.pem"

# 官方源：索引/插件 zip 走清华镜像（mirrors.kodi.tv 的下载 302 在 Kodi 里会失败），
# 但 checksum 必须保留——Kodi 19 只更新带 <checksum> 的目录，缺了插件库就显示「无法连接」。
# checksum 文件很小，用 mirrors.kodi.tv 的 md5（内容是清华 addons.xml 的 md5，两者同步）。
REPO_XML="$PKG/addons/repository.xbmc.org/addon.xml"
if [ -f "$REPO_XML" ]; then
  sed -i 's#https\?://mirrors.kodi.tv/addons/matrix#http://mirrors.tuna.tsinghua.edu.cn/kodi/addons/matrix#g' "$REPO_XML"
  sed -i 's#<info[^>]*>[^<]*</info>#<info compressed="false">http://mirrors.tuna.tsinghua.edu.cn/kodi/addons/matrix/addons.xml</info>#' "$REPO_XML"
  sed -i '/<checksum /d' "$REPO_XML"
  sed -i 's#\(<datadir\)#<checksum verify="md5">http://mirrors.kodi.tv/addons/matrix/addons.xml.md5</checksum>\n        \1#' "$REPO_XML"
  # 清华镜像没有每个 zip 的 .sha256，保留 <hashes>sha256</hashes> 会导致安装全部失败
  sed -i '/<hashes>/d' "$REPO_XML"
  sed -i 's#version="3\.2\.[0-9]*"#version="3.2.8"#' "$REPO_XML"
fi

# 中文插件库（taxigps/xbmc-addons-chinese, matrix 分支，走 GitHub raw）
if [ -d "$REPO/assets/cn-addons" ]; then
  cp -a "$REPO/assets/cn-addons/." "$PKG/addons/"
fi
# manifest 预启用中文库（不发布 Addons33.db）
MANIFEST="$PKG/system/addon-manifest.xml"
if [ -f "$MANIFEST" ]; then
  grep -q 'repository.xbmc-addons-chinese' "$MANIFEST" || \
    sed -i 's#</addons>#    <addon>repository.xbmc-addons-chinese</addon>\n</addons>#' "$MANIFEST"
fi
if [ -d "$REPO/app/addon_data" ]; then
  mkdir -p "$PKG/portable_data/userdata/addon_data"
  cp -a "$REPO/app/addon_data/." "$PKG/portable_data/userdata/addon_data/"
fi
# 手柄输入：Kodi 的 peripheral.joystick 对 MIYOO Player1 支持不好，
# 改用 miyoo-kodi-input 把 js0 映射成键盘
install -m 0755 /home/wang/miyoo-kodi/package/miyoo-kodi-input "$PKG/miyoo-kodi-input"
rm -rf "$PKG/addons/peripheral.joystick"
sed -i '/peripheral\.joystick/d' "$PKG/system/addon-manifest.xml" 2>/dev/null || true

# 中文语言包（很小的 po，没有就不影响英文界面）
ZH=/home/wang/miyoo-kodi/dl/resource.language.zh_cn-9.0.39.zip
if [ -f "$ZH" ]; then
  unzip -q -o "$ZH" -d "$PKG/addons/"
fi

# Python 运行时（Kodi 的脚本插件用；核心播放不依赖）
if [ -d "$TARGET/usr/lib/python3.10" ]; then
  mkdir -p "$PKG/python/lib"
  cp -a "$TARGET/usr/lib/python3.10" "$PKG/python/lib/"
fi

# F12 截图（不依赖 web server，方便 adb 注入按键测试）
mkdir -p "$PKG/portable_data/userdata/keymaps" "$PKG/screenshots"
cat > "$PKG/portable_data/userdata/keymaps/keyboard.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<keymap>
  <global>
    <keyboard>
      <f12>TakeScreenshot(/mnt/SDCARD/App/Kodi/shot.png,true)</f12>
    </keyboard>
  </global>
</keymap>
EOF

# 关闭 dirty region solver（Mali EGL 不保证 EGL_SWAP_BEHAVIOR_PRESERVED）
cat > "$PKG/portable_data/userdata/advancedsettings.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<advancedsettings>
    <gui>
        <algorithmdirtyregions>0</algorithmdirtyregions>
    </gui>
</advancedsettings>
EOF

chmod 755 "$PKG/launch.sh"
echo "OK: $PKG"
du -sh "$PKG"
