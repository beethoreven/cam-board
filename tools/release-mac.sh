#!/bin/bash
# 鄉民端 Mac 版出版用，在 Mac 上執行：
#
#   tools/release-mac.sh build     建置正式版、包成 dmg 放進 dist/、印出檢查碼
#
# 一個平台一支：Android 版是 tools/release-android.sh，Windows 版是 tools/release-windows.sh；
# tools/release.sh build 會依這台電腦建得出來的平台去呼叫它們。
# 版本號讀 cam-board-host 的 pubspec.yaml。這支腳本不上傳、不推送。
set -u
# macOS 內建的 bash 3.2 在 UTF-8 的終端機下，變數後面直接接中文會出錯，固定用 C。
export LC_ALL=C

root="$(cd "$(dirname "$0")/.." && pwd)"
fvm="${FVM:-$HOME/.pub-cache/bin/fvm}"
[ -x "$fvm" ] || fvm=fvm
host="$root/cam-board-host"

fail() { echo "$1" >&2; exit 1; }
sha() { shasum -a 256 "$1" | awk '{print $1}'; }

# app $1 裡有沒有開發用的權限 get-task-allow：有它的話，同一個使用者執行的其他程式可以附加上來、
# 讀寫它的記憶體。Xcode 平常建置會自動加，正式版不能有。讀不到權限也算有問題。
debuggable() {
  local entitlements
  entitlements="$(codesign -d --entitlements - --xml "$1" 2>/dev/null)" || return 0
  case "$entitlements" in
    *get-task-allow*) return 0 ;;
    *com.apple.security.app-sandbox*) return 1 ;;
    *) return 0 ;;
  esac
}

case "${1:-}" in
build)
  [ "$(uname)" = Darwin ] || fail "Mac 版只能在 Mac 上建"
  version="$(sed -n 's/^version: *\([0-9.]*\).*/\1/p' "$host/pubspec.yaml")"
  [ -n "$version" ] || fail "讀不到鄉民端的版本號"
  dmg="$root/dist/cam-board-host-$version.dmg"
  mkdir -p "$root/dist"
  rm -f "$dmg"

  echo "== 建置鄉民端 Mac 版 $version"
  products="$host/build/macos/Build/Products/Release"
  # 先清掉舊的成品：改過 app 的名字之後，舊名字的那一份會留在同一個資料夾裡。
  rm -rf "$products"/*.app
  (cd "$host" && "$fvm" flutter build macos --release) || fail "建置失敗"
  app="$(ls -d "$products"/*.app 2>/dev/null | head -1)"
  [ -d "$app" ] || fail "找不到建出來的鄉民端"
  # 建置成功不代表成品是對的：確認簽章完整、裡面的版本號就是這一版。
  codesign -v "$app" || fail "鄉民端的簽章驗不過"
  debuggable "$app" && fail "鄉民端帶著開發用的權限 get-task-allow（或讀不到它的權限），不能發布"
  built="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")"
  [ "$built" = "$version" ] || fail "鄉民端成品的版本是 [$built]，不是 [$version]"
  # 包成 dmg：打開後看到 app 和「應用程式」的捷徑，拖過去就裝好了。
  stage="$(mktemp -d)"
  ditto "$app" "$stage/$(basename "$app")" || fail "複製成品失敗"
  ln -s /Applications "$stage/Applications" || fail "建不出「應用程式」的捷徑"
  hdiutil create -quiet -volname "$(basename "$app" .app)" -srcfolder "$stage" -ov -format UDZO "$dmg" || fail "包不出 dmg"
  rm -rf "$stage"
  # 包好不代表打得開：掛起來確認裡面的 app 簽章完整、版本正確，再卸掉。
  mount="$(mktemp -d)"
  hdiutil attach -quiet -nobrowse -readonly -mountpoint "$mount" "$dmg" || fail "dmg 掛不起來"
  inside="$mount/$(basename "$app")"
  ok=1
  codesign -v "$inside" || ok=0
  debuggable "$inside" && ok=0
  [ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$inside/Contents/Info.plist")" = "$version" ] || ok=0
  [ -L "$mount/Applications" ] || ok=0
  hdiutil detach -quiet "$mount"
  rmdir "$mount" 2>/dev/null
  [ "$ok" = 1 ] || fail "dmg 裡的鄉民端不對（簽章、權限、版本或「應用程式」的捷徑）"
  # macOS 會把建出來的 app 登記起來，App 列表上就多一個跟「應用程式」裡那份分不出來的。
  # 取消登記（不刪檔案）。
  lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
  [ -x "$lsregister" ] && "$lsregister" -u "$app" >/dev/null 2>&1

  (cd "$root/dist" && shasum -a 256 "$(basename "$dmg")" > "SHA256SUMS-$version-mac")
  echo
  echo "== 完成，檔案在 $root/dist"
  cat "$root/dist/SHA256SUMS-$version-mac"
  cat <<STEPS

接下來（順序不能換）：
  1. 先把程式推上去（core、host、meta repo）。Release 的標籤會打在當時遠端的 main 上，
     而且 Release 發布後就不能改；程式沒先推，標籤就會指到舊的程式。
  2. 在 cam-board-host 裡建立 Release（標籤 v$version）：
       gh release create v$version "$dmg" --title v$version --notes ""
  3. 把 cam-board-web/js/config.js 改成：
       hostVersion: "$version",
       hostFormat: "dmg",
       hostSha256: "$(sha "$dmg")",
  4. 執行 tools/release.sh check，都通過再推網站（網站最後推）。
STEPS
  ;;
*)
  echo "用法：tools/release-mac.sh build" >&2
  exit 2
  ;;
esac
