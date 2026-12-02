#!/bin/bash
Z="/mnt/d/wendang/默认项目/miyoo-sdk/kodi/out/Kodi-Miyoo-Flip-1.0.zip"
ls -lh "$Z"
echo "== ffmpeg libs in zip =="
unzip -l "$Z" | grep -E 'App/Kodi/lib/lib(avcodec|avformat|avutil|avfilter|swscale|swresample|postproc)\.so'
echo "== prime settings =="
unzip -p "$Z" App/Kodi/portable_data/userdata/guisettings.xml | grep -E 'useprimedecoder|useprimerenderer'
echo "== skin =="
unzip -p "$Z" App/Kodi/portable_data/userdata/guisettings.xml | grep 'lookandfeel.skin"'
unzip -p "$Z" App/Kodi/addons/skin.estuary/xml/Font.xml | grep -m2 '<size>'
echo "== emu =="
unzip -l "$Z" | grep -E 'Emu/KODI/icon.png|miyoo-kodi-input'
