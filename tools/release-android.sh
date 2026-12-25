#!/bin/bash
# 看板端 Android 版出版用：
#
#   tools/release-android.sh build     建置正式版、確認是用正式金鑰簽的、照網站下載連結要的檔名放進
#                                      dist/、印出檢查碼
#   tools/release-android.sh check-signer <apk>   只確認一個安裝檔是不是用正式金鑰簽的
#
# 一個平台一支：Mac 版是 tools/release-mac.sh，Windows 版是 tools/release-windows.sh；
# tools/release.sh build 會依這台電腦建得出來的平台去呼叫它們。
# 版本號讀 cam-board-client 的 pubspec.yaml。這支腳本不上傳、不推送。
set -u
# macOS 內建的 bash 3.2 在 UTF-8 的終端機下，變數後面直接接中文會出錯，固定用 C。
export LC_ALL=C

root="$(cd "$(dirname "$0")/.." && pwd)"
fvm="${FVM:-$HOME/.pub-cache/bin/fvm}"
[ -x "$fvm" ] || fvm=fvm
client="$root/cam-board-client"

# 正式金鑰的憑證（不是金鑰本身，每一個發布過的安裝檔裡都有）。Android 靠它判斷新版能不能
# 更新舊版：不是這一張的話，裝過舊版的人更新不了。
signer=fdbd3255960d487aba947a19c7deeeea0b83fe3d855803b8f01d43d1bceaf50a

fail() { echo "$1" >&2; exit 1; }
sha() { if command -v shasum >/dev/null; then shasum -a 256 "$1"; else sha256sum "$1"; fi | awk '{print $1}'; }

# 確認安裝檔 $1 是用正式金鑰簽的，而且只有這一個簽章。找不到檢查用的工具也算失敗，不能跳過。
check_signer() {
  local sdk tool java_home printed found
  sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Library/Android/sdk}}"
  tool="$(ls -d "$sdk"/build-tools/*/apksigner "$sdk"/build-tools/*/apksigner.bat 2>/dev/null | sort -V | tail -1)"
  [ -n "$tool" ] || fail "找不到 apksigner（在 $sdk/build-tools 裡）。請設定 ANDROID_HOME"
  # apksigner 要 Java。沒有設定時用 Android Studio 內建的。
  java_home="${JAVA_HOME:-}"
  if [ -z "$java_home" ] && [ -d "/Applications/Android Studio.app/Contents/jbr/Contents/Home" ]; then
    java_home="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
  fi
  printed="$(JAVA_HOME="$java_home" "$tool" verify --print-certs "$1" 2>&1)" || fail "安裝檔的簽章驗不過：
$printed"
  found="$(printf '%s\n' "$printed" | sed -n 's/.*certificate SHA-256 digest: *\([0-9a-fA-F]*\).*/\1/p' | sort -u)"
  [ "$found" = "$signer" ] || fail "安裝檔不是用正式金鑰簽的，不能發布。
  應該是：$signer
  實際是：${found:-讀不到}"
}

case "${1:-}" in
check-signer)
  [ -f "${2:-}" ] || fail "用法：tools/release-android.sh check-signer <apk>"
  check_signer "$2"
  echo "是用正式金鑰簽的：$2"
  ;;
build)
  version="$(sed -n 's/^version: *\([0-9.]*\).*/\1/p' "$client/pubspec.yaml")"
  [ -n "$version" ] || fail "讀不到看板端的版本號"
  built="$client/build/app/outputs/flutter-apk/app-release.apk"
  apk="$root/dist/cam-board-client-$version.apk"
  mkdir -p "$root/dist"
  # 先清掉舊的成品：建置失敗時不能拿上一次的來用。
  rm -f "$built" "$apk"

  echo "== 建置看板端 Android 版 $version"
  (cd "$client" && "$fvm" flutter build apk --release --target-platform android-arm64) || fail "建置失敗"
  [ -f "$built" ] || fail "找不到建出來的看板端"
  check_signer "$built"
  cp "$built" "$apk" || fail "複製成品失敗"

  (cd "$root/dist" && echo "$(sha "$(basename "$apk")")  $(basename "$apk")" > "SHA256SUMS-$version-android")
  echo
  echo "== 完成，檔案在 $root/dist"
  cat "$root/dist/SHA256SUMS-$version-android"
  cat <<STEPS

接下來（順序不能換）：
  1. 先把程式推上去（core、client、meta repo）。Release 的標籤會打在當時遠端的 main 上，
     而且 Release 發布後就不能改；程式沒先推，標籤就會指到舊的程式。
  2. 在 cam-board-client 裡建立 Release（標籤 v$version）：
       gh release create v$version "$apk" --title v$version --notes ""
  3. 把 cam-board-web/js/config.js 改成：
       clientVersion: "$version",
       clientSha256: "$(sha "$apk")",
  4. 執行 tools/release.sh check，都通過再推網站（網站最後推）。
STEPS
  ;;
*)
  echo "用法：tools/release-android.sh build | check-signer <apk>" >&2
  exit 2
  ;;
esac
