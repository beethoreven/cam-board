#!/bin/bash
# 出版用：把兩端的正式版建出來、照網站下載連結要的檔名放進 dist/、算出檢查碼。
#
#   tools/release.sh build      建置兩端，整理到 dist/，印出檢查碼和接下來要做的事
#   tools/release.sh check      確認網站上寫的版本真的下載得到，而且檢查碼對得上
#
# 版本號讀兩個 app 的 pubspec.yaml，兩邊要一樣。這支腳本不上傳、不推送；
# build 最後會把接下來的步驟照順序列出來。
set -u
# macOS 內建的 bash 3.2 在 UTF-8 的終端機下，變數後面直接接中文會出錯，固定用 C。
export LC_ALL=C

root="$(cd "$(dirname "$0")/.." && pwd)"
fvm="${FVM:-$HOME/.pub-cache/bin/fvm}"
config="$root/cam-board-web/js/config.js"

version_of() { sed -n 's/^version: *\([0-9.]*\).*/\1/p' "$root/$1/pubspec.yaml"; }
sha() { shasum -a 256 "$1" | awk '{print $1}'; }
field() { sed -n "s/^ *$1: *\"\\([^\"]*\\)\".*/\\1/p" "$config"; }

case "${1:-}" in
build)
  client="$(version_of cam-board-client)"
  host="$(version_of cam-board-host)"
  if [ -z "$client" ] || [ "$client" != "$host" ]; then
    echo "兩個 app 的版本號不一樣：看板端 [$client]、鄉民端 [$host]" >&2
    exit 1
  fi
  version="$client"
  apk="$root/dist/cam-board-client-$version.apk"
  dmg="$root/dist/cam-board-host-$version.dmg"
  mkdir -p "$root/dist"
  rm -f "$apk" "$dmg"

  echo "== 建置看板端 $version"
  (cd "$root/cam-board-client" && "$fvm" flutter build apk --release --target-platform android-arm64) || exit 1
  cp "$root/cam-board-client/build/app/outputs/flutter-apk/app-release.apk" "$apk" || exit 1

  echo "== 建置鄉民端 $version"
  products="$root/cam-board-host/build/macos/Build/Products/Release"
  # 先清掉舊的成品：改過 app 的名字之後，舊名字的那一份會留在同一個資料夾裡。
  rm -rf "$products"/*.app
  (cd "$root/cam-board-host" && "$fvm" flutter build macos --release) || exit 1
  app="$(ls -d "$products"/*.app 2>/dev/null | head -1)"
  [ -d "$app" ] || { echo "找不到建出來的鄉民端" >&2; exit 1; }
  # 建置成功不代表成品是對的：確認簽章完整、裡面的版本號就是這一版。
  codesign -v "$app" || { echo "鄉民端的簽章驗不過" >&2; exit 1; }
  built="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")"
  [ "$built" = "$version" ] || { echo "鄉民端成品的版本是 [$built]，不是 [$version]" >&2; exit 1; }
  # 包成 dmg：打開後看到 app 和「應用程式」的捷徑，拖過去就裝好了。
  stage="$(mktemp -d)"
  ditto "$app" "$stage/$(basename "$app")" || exit 1
  ln -s /Applications "$stage/Applications" || exit 1
  hdiutil create -quiet -volname "$(basename "$app" .app)" -srcfolder "$stage" -ov -format UDZO "$dmg" || exit 1
  rm -rf "$stage"
  # 包好不代表打得開：掛起來確認裡面的 app 簽章完整、版本正確，再卸掉。
  mount="$(mktemp -d)"
  hdiutil attach -quiet -nobrowse -readonly -mountpoint "$mount" "$dmg" || { echo "dmg 掛不起來" >&2; exit 1; }
  inside="$mount/$(basename "$app")"
  ok=1
  codesign -v "$inside" || ok=0
  [ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$inside/Contents/Info.plist")" = "$version" ] || ok=0
  [ -L "$mount/Applications" ] || ok=0
  hdiutil detach -quiet "$mount"
  rmdir "$mount" 2>/dev/null
  [ "$ok" = 1 ] || { echo "dmg 裡的鄉民端不對（簽章、版本或「應用程式」的捷徑）" >&2; exit 1; }
  # macOS 會把建出來的 app 登記起來，App 列表上就多一個跟「應用程式」裡那份分不出來的。
  # 取消登記（不刪檔案）。
  lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
  [ -x "$lsregister" ] && "$lsregister" -u "$app" >/dev/null 2>&1

  (cd "$root/dist" && shasum -a 256 "$(basename "$apk")" "$(basename "$dmg")" > "SHA256SUMS-$version")
  echo
  echo "== 完成，檔案在 $root/dist"
  cat "$root/dist/SHA256SUMS-$version"
  cat <<STEPS

接下來（順序不能換）：
  1. 先把程式推上去（core、client、host、meta repo）。Release 的標籤會打在當時遠端的
     main 上，而且 Release 發布後就不能改；程式沒先推，標籤就會指到舊的程式。
  2. 建立 GitHub Releases 並上傳，標籤都是 v$version：
       https://github.com/beethoreven/cam-board-client/releases/new   放 $(basename "$apk")
       https://github.com/beethoreven/cam-board-host/releases/new     放 $(basename "$dmg")
     或用指令（在各自的 repo 裡）：
       gh release create v$version "$apk" --title v$version --notes ""
       gh release create v$version "$dmg" --title v$version --notes ""
  3. 把 cam-board-web/js/config.js 改成：
       clientVersion: "$version",
       clientSha256: "$(sha "$apk")",
       hostVersion: "$version",
       hostFormat: "dmg",
       hostSha256: "$(sha "$dmg")",
  4. 執行 tools/release.sh check，都通過再推網站（網站最後推）。

鄉民端的 Windows 版要在 Windows 上另外建：tools/release-windows.sh build。
STEPS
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
