#!/bin/bash
# 出版用的總入口。一個平台一支腳本，這支只負責依這台電腦建得出來的平台去呼叫它們：
#
#   tools/release.sh build      Mac 上：Android 版和 Mac 版；Windows 上：Windows 版
#   tools/release.sh check      確認網站上寫的版本真的下載得到，而且檢查碼對得上
#
# 只出其中一個平台時，直接跑那一支：tools/release-android.sh、tools/release-mac.sh、
# tools/release-windows.sh（都是接 build）。這些腳本都不上傳、不推送；
# 每一支建完會把接下來的步驟照順序列出來。
set -u
# macOS 內建的 bash 3.2 在 UTF-8 的終端機下，變數後面直接接中文會出錯，固定用 C。
export LC_ALL=C

root="$(cd "$(dirname "$0")/.." && pwd)"
tools="$root/tools"
config="$root/cam-board-web/js/config.js"

version_of() { sed -n 's/^version: *\([0-9.]*\).*/\1/p' "$root/$1/pubspec.yaml"; }
sha() { if command -v shasum >/dev/null; then shasum -a 256 "$1"; else sha256sum "$1"; fi | awk '{print $1}'; }
field() { sed -n "s/^ *$1: *\"\\([^\"]*\\)\".*/\\1/p" "$config"; }

case "${1:-}" in
build)
  case "$(uname)" in
  Darwin)
    # 一次出兩個平台時兩邊的版本號要一樣；只出一個平台就直接跑那一支，不經過這裡。
    client="$(version_of cam-board-client)"
    host="$(version_of cam-board-host)"
    if [ -z "$client" ] || [ "$client" != "$host" ]; then
      echo "兩個 app 的版本號不一樣：看板端 [$client]、鄉民端 [$host]" >&2
      echo "只出其中一個平台的話，直接跑 tools/release-android.sh build 或 tools/release-mac.sh build" >&2
      exit 1
    fi
    "$tools/release-android.sh" build || exit 1
    "$tools/release-mac.sh" build || exit 1
    echo
    echo "鄉民端的 Windows 版要在 Windows 上另外建：tools/release-windows.sh build。"
    ;;
  MINGW* | MSYS* | CYGWIN*)
    "$tools/release-windows.sh" build || exit 1
    echo
    echo "看板端和鄉民端的 Mac 版要在 Mac 上另外建：tools/release.sh build。"
    ;;
  *)
    echo "這台電腦建不出任何一個平台的安裝檔" >&2
    exit 1
    ;;
  esac
  ;;
check)
  failed=0
  for part in client host; do
    version="$(field "${part}Version")"
    expected="$(field "${part}Sha256")"
    [ -n "$version" ] || { echo "$part：網站沒有設定版本，跳過"; continue; }
    # 鄉民端 1.3.0 以前是 zip，之後是 dmg；網站的設定裡寫了現在提供的是哪一種。
    ext=apk
    if [ "$part" = host ]; then ext="$(field hostFormat)"; [ -n "$ext" ] || ext=zip; fi
    url="https://github.com/beethoreven/cam-board-$part/releases/download/v$version/cam-board-$part-$version.$ext"
    tmp="$(mktemp)"
    if ! curl -sfL -o "$tmp" "$url"; then
      echo "$part $version：下載不到 $url"; failed=1
    elif [ "$(sha "$tmp")" != "$expected" ]; then
      echo "$part $version：下載到的檔案和網站上寫的檢查碼不一樣"; failed=1
    else
      echo "$part $version：下載得到，檢查碼相符"
    fi
    rm -f "$tmp"
  done
  # 鄉民端的 Windows 版在它自己的 Release 上（標籤 v<版本>-windows）。
  version="$(field hostWindowsVersion)"
  if [ -z "$version" ]; then
    echo "host windows：網站沒有設定版本，跳過"
  else
    url="https://github.com/beethoreven/cam-board-host/releases/download/v$version-windows/cam-board-host-$version-setup.exe"
    tmp="$(mktemp)"
    if ! curl -sfL -o "$tmp" "$url"; then
      echo "host windows $version：下載不到 $url"; failed=1
    elif [ "$(sha "$tmp")" != "$(field hostWindowsSha256)" ]; then
      echo "host windows $version：下載到的檔案和網站上寫的檢查碼不一樣"; failed=1
    else
      echo "host windows $version：下載得到，檢查碼相符"
    fi
    rm -f "$tmp"
  fi
  exit $failed
  ;;
*)
  sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'
  exit 2
  ;;
esac
