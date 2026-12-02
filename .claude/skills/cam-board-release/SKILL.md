---
name: cam-board-release
description: 出版 cam-board 的新版本：建置兩端的安裝檔、建立 GitHub Release、更新網站。
argument-hint: [版本號] [android|mac|windows…] [演練]
disable-model-invocation: true
allowed-tools: Bash(tools/release.sh *) Bash(tools/release-android.sh *) Bash(tools/release-mac.sh *) Bash(tools/release-windows.sh *)
---

要出版的版本：$0
其餘參數（要出的平台、是否演練）：$ARGUMENTS

目前程式裡的版本：

!`grep -H '^version' "${CLAUDE_PROJECT_DIR}/cam-board-client/pubspec.yaml" "${CLAUDE_PROJECT_DIR}/cam-board-host/pubspec.yaml"`

網站上提供下載的版本：

!`grep -E '^ *[a-zA-Z]+(Version|Format):' "${CLAUDE_PROJECT_DIR}/cam-board-web/js/config.js"`

## 開始之前

所有指令都在專案根目錄（`${CLAUDE_PROJECT_DIR}`）執行，而且照這裡寫的樣子下（例如 `tools/release.sh check`）。先確認目前的工作目錄，不是就切過去。

1. 「要出版的版本」是空的、或是一個錢字號接 0（佔位符沒被換掉，代表沒有給參數），就停下來問使用者。版本號由使用者決定，不要自己選。
2. 參數裡有「演練」時：照下面的流程說明每一步會做什麼、會動到哪些檔案，但只可以執行 `tools/release.sh check`，其他指令都不執行，也不改任何檔案。
3. 不是演練時，先向使用者確認兩件事，都確認了才繼續：
   - 這一版已經在實機上驗過。
   - 使用者自己開著的鄉民端已經關掉（建置會刪掉舊的成品）。

## 不能違反的規則

- 順序不能換：先推程式 → 建立 Release 並上傳 → 改網站的 `js/config.js` → `tools/release.sh check` 通過 → 網站最後推。Release 的標籤打在當時遠端的 main 上，程式沒先推，標籤會指到舊的程式。
- Release 發布之後不能改，也不能再加檔案。上傳前確認檔案是這一次建置放進 `dist/` 的那一份。傳錯了只能出下一版。
- `+` 後面的數字每出一版加一，而且要比兩個 app 現有的都大。android 和 mac 一起出時兩個 app 的版本要一樣。
- 被權限規則擋下來的指令不要換寫法繞過，停下來告訴使用者。
- 不讀、不顯示簽章金鑰的設定檔，也不問金鑰的密碼。
- 改 submodule 裡的檔案，先在 submodule 裡 commit，再回 meta repo commit。

## 要出哪些平台

參數裡有指定平台就照指定的。沒指定時：在 macOS 上是 android 和 mac，在 Windows 上是 windows。

每個平台讀它自己的那一份，沒有要出的不要讀：

| 平台 | 讀 | 版本號寫在 | 能在哪裡建 |
|---|---|---|---|
| android | `${CLAUDE_SKILL_DIR}/android.md` | `cam-board-client/pubspec.yaml` | Mac 或 Windows |
| mac | `${CLAUDE_SKILL_DIR}/mac.md` | `cam-board-host/pubspec.yaml` | Mac |
| windows | `${CLAUDE_SKILL_DIR}/windows.md` | `cam-board-host/pubspec.yaml` | Windows |

指定的平台在這台電腦上建不出來，就停下來告訴使用者。

一次出好幾個平台時，共同的步驟只做一次：程式一起推、`js/config.js` 一起改、`tools/release.sh check` 跑一次、網站推一次。android 和 mac 一起出時，建置用 `tools/release.sh build`（它會檢查兩邊版本一樣）。

做完之後，告訴使用者這一版還有哪些平台沒出。

## 結束時

回報：建出來的檔案與檢查碼、Release 的網址、`tools/release.sh check` 的結果，以及沒做或沒驗到的部分。