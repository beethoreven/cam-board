# 鄉民端 Mac 版

只能在 Mac 上建。

1. `cam-board-host/pubspec.yaml` 改成要出版的版本，commit，再回 meta repo commit。
2. 在 `cam-board-core` 裡跑 `fvm dart analyze` 和 `fvm dart test`，在 `cam-board-host` 裡跑 `fvm flutter analyze` 和 `fvm flutter test`。有失敗就停。
3. `tools/release-mac.sh build`。它會建置正式版、驗簽章和版本、包成 dmg 並掛起來檢查、把檔案放進 `dist/`、印出檢查碼和接下來的步驟。
4. 推程式：`cam-board-core`、`cam-board-host`、meta repo。
5. 在 `cam-board-host` 裡建立 Release（標籤 `v<版本>`）：
   `gh release create v<版本> <dist 裡的 dmg> --title v<版本> --notes ""`
6. 照 `build` 印出的值改 `cam-board-web/js/config.js` 的 `hostVersion`、`hostFormat`、`hostSha256`。其他欄位不要動。
7. `tools/release.sh check`。
8. 推 `cam-board-web`，再回 meta repo commit 更新後的 submodule 指向並推送。