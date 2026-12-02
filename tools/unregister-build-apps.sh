#!/bin/bash
# 把建置資料夾裡的鄉民端從 macOS 的應用程式登記表取消登記（不刪檔案）。
#
# macOS 會把建出來的 app 登記起來，App 列表上就多出幾個跟「應用程式」裡那一份
# 分不出來的「看板的鄉民」。建置鄉民端、或跑完 `flutter test -d macos` 之後執行一次。
# tools/release-mac.sh build 建完會自己做，不用另外跑。
set -u
export LC_ALL=C
root="$(cd "$(dirname "$0")/.." && pwd)"
lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
[ -x "$lsregister" ] || { echo "找不到 lsregister" >&2; exit 1; }
for app in "$root"/cam-board-host/build/macos/Build/Products/*/*.app; do
  [ -d "$app" ] && "$lsregister" -u "$app" >/dev/null 2>&1
done
exit 0
