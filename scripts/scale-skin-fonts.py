#!/usr/bin/env python3
"""把 Kodi 皮肤 Font.xml 里的字号整体放大（适配 640x480 小屏）。

用法: scale-skin-fonts.py <Font.xml> [倍数]
只改 <size> 里的整数，不碰其他内容。
"""
import re
import sys

path = sys.argv[1]
factor = float(sys.argv[2]) if len(sys.argv) > 2 else 1.2

src = open(path, encoding="utf-8").read()


def bump(m):
    n = int(m.group(1))
    return f"<size>{max(1, int(round(n * factor)))}</size>"


out, count = re.subn(r"<size>(\d+)</size>", bump, src)
open(path, "w", encoding="utf-8").write(out)
print(f"{path}: scaled {count} font sizes by {factor}")
