#!/bin/bash
# 鄉民端 Windows 版出版用，在 Windows 的 Git Bash 裡執行：
#
#   tools/release-windows.sh build     建置正式版、包成安裝檔放進 dist/、印出檢查碼
#
# 需要 Visual Studio 的「使用 C++ 的桌面開發」和 Inno Setup 6
# （winget install --id JRSoftware.InnoSetup）。這支腳本不上傳、不推送。
# 一個平台一支：Android 版是 tools/release-android.sh，Mac 版是 tools/release-mac.sh；
# tools/release.sh build 會依這台電腦建得出來的平台去呼叫它們。
set -u

root="$(cd "$(dirname "$0")/.." && pwd)"
fvm="${FVM:-fvm}"
host="$root/cam-board-host"

fail() { echo "$1" >&2; exit 1; }
# 把 /i/… 這種路徑換成 Windows 的寫法，給不是 Git Bash 的程式用。
win() { cygpath -w "$1"; }

case "${1:-}" in
build)
  version="$(sed -n 's/^version: *\([0-9.]*\).*/\1/p' "$host/pubspec.yaml")"
  [ -n "$version" ] || fail "讀不到鄉民端的版本號"

  iscc=""
  for candidate in "$LOCALAPPDATA/Programs/Inno Setup 6/ISCC.exe" \
    "/c/Program Files (x86)/Inno Setup 6/ISCC.exe" "/c/Program Files/Inno Setup 6/ISCC.exe"; do
    [ -x "$candidate" ] && iscc="$candidate"
  done
  [ -n "$iscc" ] || fail "找不到 Inno Setup 6 的 ISCC.exe（winget install --id JRSoftware.InnoSetup）"

  vswhere="/c/Program Files (x86)/Microsoft Visual Studio/Installer/vswhere.exe"
  [ -x "$vswhere" ] || fail "找不到 Visual Studio Installer"
  vs="$("$vswhere" -products '*' -latest -property installationPath | tr -d '\r')"
  crt="$(ls -d "$(cygpath -u "$vs")"/VC/Redist/MSVC/*/x64/Microsoft.VC*.CRT 2>/dev/null | tail -1)"
  [ -d "$crt" ] || fail "找不到 Visual C++ 的執行階段（VC/Redist）"

  release="$host/build/windows/x64/runner/Release"
  setup="$root/dist/cam-board-host-$version-setup.exe"
  mkdir -p "$root/dist"
  # 先清掉舊的成品和舊的安裝檔：建置失敗時不能拿上一次的來包。
  rm -rf "$release" "$setup"

  echo "== 建置鄉民端 Windows 版 $version"
  (cd "$host" && "$fvm" flutter build windows --release) || fail "建置失敗"
  exe="$release/cam_board_host.exe"
  [ -f "$exe" ] || fail "找不到建出來的鄉民端"
  # 建置成功不代表成品是對的：確認裡面的版本號就是這一版。
  built="$(powershell -NoProfile -Command "(Get-Item '$(win "$exe")').VersionInfo.ProductVersion" | tr -d '\r')"
  case "$built" in
  "$version" | "$version+"*) ;;
  *) fail "鄉民端成品的版本是 [$built]，不是 [$version]" ;;
  esac

  # 要包進安裝檔的東西：建出來的整個資料夾，加上 Visual C++ 的執行階段。
  # 沒裝過 Visual C++ 可轉散發套件的電腦上，少了這三個檔 app 會開不起來。
  stage="$(mktemp -d)"
  cp -R "$release"/. "$stage"/ || fail "複製成品失敗"
  for dll in msvcp140.dll vcruntime140.dll vcruntime140_1.dll; do
    cp "$crt/$dll" "$stage/" || fail "找不到 $dll"
  done

  echo "== 包成安裝檔"
  MSYS2_ARG_CONV_EXCL='*' "$iscc" /Qp "/DMyAppVersion=$version" "/DStageDir=$(win "$stage")" \
    "/DOutputDir=$(win "$root/dist")" "$(win "$host/windows/packaging/installer.iss")" || fail "Inno Setup 打包失敗"
  rm -rf "$stage"
  [ -f "$setup" ] || fail "找不到包出來的安裝檔"

  (cd "$root/dist" && sha256sum "$(basename "$setup")" > "SHA256SUMS-$version-windows")
  echo
  echo "== 完成，檔案在 $root/dist"
  cat "$root/dist/SHA256SUMS-$version-windows"
  cat <<STEPS

接下來（順序不能換）：
  1. 先把程式推上去（core、host、meta repo）。Release 的標籤會打在當時遠端的 main 上，
     而且 Release 發布後就不能改。
  2. 在 cam-board-host 裡建立 Windows 版自己的 Release（標籤 v$version-windows）：
       gh release create v$version-windows "$setup" --title "v$version (Windows)" --notes ""
  3. 把 cam-board-web/js/config.js 改成：
       hostWindowsVersion: "$version",
       hostWindowsSha256: "$(sha256sum "$setup" | awk '{print $1}')",
  4. 執行 tools/release.sh check，都通過再推網站（網站最後推）。
STEPS
  ;;
*)
  echo "用法：tools/release-windows.sh build" >&2
  exit 2
  ;;
esac
