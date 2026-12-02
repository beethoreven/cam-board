# 看板端 Android 版

1. `cam-board-client/pubspec.yaml` 改成要出版的版本，commit，再回 meta repo commit。
2. 在 `cam-board-core` 裡跑 `fvm dart analyze` 和 `fvm dart test`，在 `cam-board-client` 裡跑 `fvm flutter analyze` 和 `fvm flutter test`。有失敗就停。
3. `tools/release-android.sh build`。它會建置正式版、把 APK 放進 `dist/`、印出檢查碼和接下來的步驟。
4. 手機接著時，把 `dist/` 裡的 APK 裝上去，請使用者在看板端按「註冊」並告訴你畫面上的位址，跑 `recovery_real_board_test`。手機沒接就跳過，並在結束時回報這一項沒做。
5. 推程式：`cam-board-core`、`cam-board-client`、meta repo。
6. 在 `cam-board-client` 裡建立 Release（標籤 `v<版本>`）：
   `gh release create v<版本> <dist 裡的 apk> --title v<版本> --notes ""`
7. 照 `build` 印出的值改 `cam-board-web/js/config.js` 的 `clientVersion`、`clientSha256`。其他欄位不要動。
8. `tools/release.sh check`。
9. 推 `cam-board-web`，再回 meta repo commit 更新後的 submodule 指向並推送。