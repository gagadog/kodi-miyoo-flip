#!/bin/bash
P=/home/wang/miyoo-kodi/package/Kodi
echo "== skin =="
grep 'lookandfeel.skin' "$P/portable_data/userdata/guisettings.xml"
echo "== font sizes =="
grep -m3 '<size>' "$P/addons/skin.estuary/xml/Font.xml"
echo "count: $(grep -c '<size>' "$P/addons/skin.estuary/xml/Font.xml")"
echo "== estouchy fixes present =="
grep -c 'onup>12<' "$P/addons/skin.estouchy/xml/DialogMediaSource.xml"
grep -c 'ondown>9000<' "$P/addons/skin.estouchy/xml/FileBrowser.xml"
echo "== inputs =="
ls -l "$P/miyoo-kodi-input"
