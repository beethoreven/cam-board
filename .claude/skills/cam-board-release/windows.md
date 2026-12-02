# 鄉民端 Windows 版

只能在 Windows 上建。在 Git Bash 裡執行。需要 Visual Studio 的「使用 C++ 的桌面開發」和 Inno Setup 6。

1. 確認 `cam-board-host/pubspec.yaml` 是要出版的版本；不是就改，commit，再回 meta repo commit。
2. `pubspec.lock` 被改到的話（在 Windows 上跑 `pub upgrade` 會這樣），先 `git checkout pubspec.lock` 再 `fvm flutter pub get`。Windows 版要跟 Mac 版用同一組套件。
3. 在 `cam-board-host` 裡跑 `fvm flutter analyze` 和 `fvm flutter test`。有失敗就停。
4. `tools/release-windows.sh build`。它會建置正式版、放進 Visual C++ 的執行階段、包成安裝檔放進 `dist/`、印出檢查碼和接下來的步驟。
5. 推程式：`cam-board-core`、`cam-board-host`、meta repo。
6. 在 `cam-board-host` 裡建立 Windows 版自己的 Release（標籤 `v<版本>-windows`，不要跟 Mac 版共用一個 Release）：
   `gh release create v<版本>-windows <dist 裡的 setup.exe> --title "v<版本> (Windows)" --notes ""`
7. 照 `build` 印出的值改 `cam-board-web/js/config.js` 的 `hostWindowsVersion`、`hostWindowsSha256`。其他欄位不要動。
8. `tools/release.sh check`。
9. 推 `cam-board-web`，再回 meta repo commit 更新後的 submodule 指向並推送。

安裝檔沒有簽章，第一次執行時 Windows 的 SmartScreen 會警告，這是已知的。