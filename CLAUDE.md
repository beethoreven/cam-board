# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## 這個專案是什麼

cam-board 把手機當成白板的鏡頭：手機（**看板端**）拍手寫紙，電腦（**鄉民端**）取得畫面後接投影機投出來。兩端只在同一個區域網路內連線（包含沒有網路的手機熱點），沒有伺服器、沒有登入、不傳聲音。

## Repo 結構

這是 meta repo，三個資料夾各自是獨立的 GitHub repo，以 submodule 掛進來：

- `cam-board-core`：兩端共用的純 Dart 邏輯，Dart 套件名 `cam_board_core`
- `cam-board-client`：看板端，Android（之後 iOS），識別碼 `tw.com.tutorarthur.camboard.client`
- `cam-board-host`：鄉民端，macOS（之後 Windows），識別碼 `tw.com.tutorarthur.camboard.host`

英文的 client 一律指看板端，host 一律指鄉民端。

改動 submodule 裡的檔案時，要先在該 submodule 裡 commit，再回 meta repo commit 更新後的 submodule 指向。兩個 app 用相對路徑 `../cam-board-core` 引用共用邏輯，所以只能在 meta repo 裡建置。

## 指令

所有 `flutter`、`dart` 指令前面都要加 `fvm`，否則會用到系統上沒有鎖版本的 Flutter。這台機器的 `fvm` 在 `~/.pub-cache/bin`，不在 PATH 裡時用完整路徑。

共用邏輯（在 `cam-board-core` 裡執行）：

```bash
fvm dart test                                   # 全部測試
fvm dart test test/session_test.dart            # 單一檔案
fvm dart test --name "不給看了"                  # 名稱包含這段文字的測試
fvm dart analyze
fvm dart format .
```

兩個 app（在 `cam-board-client` 或 `cam-board-host` 裡執行）：

```bash
fvm flutter analyze
fvm flutter test
fvm flutter test test/widget_test.dart          # 單一檔案
```

鄉民端另有一組在真的 macOS 程式裡、用真的區域網路跑的測試。要先在另一個終端機廣播一個假看板，測試才搜尋得到：

```bash
dns-sd -R "整合測試看板" _cam-board._tcp local 47999      # 保持執行，測完再按 Ctrl+C
cd cam-board-host && fvm flutter test integration_test/discovery_test.dart -d macos
cd cam-board-host && fvm flutter test integration_test/window_control_test.dart -d macos   # 會實際移動視窗，不需要 dns-sd
```

整合測試要一個檔案一個檔案跑，一起跑會互相搶同一個視窗。

手機接著、而且已經在看板端按了「註冊」時，可以讓真的鄉民端連過去確認收得到畫面（位址用看板端畫面上顯示的）。改動連線或視訊相關的程式後要跑這個，因為其他測試裡的鏡頭和視訊都是假的：

```bash
cd cam-board-host && fvm flutter test integration_test/watch_real_board_test.dart -d macos --dart-define=BOARD=<看板端畫面上顯示的位址>
cd cam-board-host && fvm flutter test integration_test/record_real_board_test.dart -d macos --dart-define=BOARD=<看板端畫面上顯示的位址>   # 抄錄；印出「請在看板端按拍照」後 60 秒內要在手機上按一次「拍照」
```

驗證「卡住時自己救回來」的實機測試。實機上沒辦法叫網路卡住，所以由測試自己製造故障（讓訊息連線不再讀取、把視訊連線硬關掉）。每次印出「請在看板端按拍照」後 20 秒內要按一次，共三次：

```bash
cd cam-board-host && fvm flutter test integration_test/recovery_real_board_test.dart -d macos --dart-define=BOARD=<看板端畫面上顯示的位址>
```

查「拍照沒反應」這類問題時，另有兩個連續抄錄的測試。它們自己不按拍照，要在抄錄的那段時間內用手或 `adb shell input tap` 按看板端的「拍照」，測試會印出每一張什麼時候收到、存到：

```bash
cd cam-board-host && fvm flutter test integration_test/record_many_real_board_test.dart -d macos --dart-define=BOARD=<看板端畫面上顯示的位址> --dart-define=SECONDS=90   # 只有連線這一層
cd cam-board-host && fvm flutter test integration_test/record_app_real_board_test.dart -d macos --dart-define=BOARD=<看板端畫面上顯示的位址> --dart-define=SECONDS=90    # 整個鄉民端；加 --dart-define=MAXIMIZE=true 先放到最大
```

兩端都會記錄每一張照片的去向：看板端在 logcat（`adb logcat -d | grep "I flutter"`，「照片 N 送給…」「回報收到，花了…毫秒」「已經 5 秒，還沒回報收到」），鄉民端在執行它的終端機（「看板端說要傳照片 N」「收到…bytes 的資料」「等了 5 秒還沒到」）。2026-11-26 發生過照片的資料沒送到鄉民端、整條連線跟著卡住、約一分半後畫面中斷，事後重現不出來、原因不明；這些紀錄就是為了下次發生時分得出是哪一邊。再發生時先不要關掉兩邊的程式。

同一天第二次發生時查到的：出問題前，手機送往電腦的封包就已經收不到回應（STUN 沒有回應、手機的 Wi-Fi 品質分數從 94 掉到 1），拍照只是讓人發現；那一整段抄錄視訊也只有約 0.5 Mbps，因為送出的流量大半是重送。連拍、鄉民端存檔、放到最大、視窗被蓋住，實機都試過，不會造成重送或速率下降，所以是網路本身掉封包，還不知道是哪一段。下次懷疑網路時先跑 `tools/watch-network.sh <手機的 IP>`，它同時量電腦到手機、電腦到基地台、手機到基地台。手機端 WebRTC 的統計在 logcat（`Current BWE`、結束觀看時的 `RetransmittedBitrateSentInBps`）；logcat 預設只留幾分鐘，要查久一點先 `adb logcat -G 64M`。

**兩端的紀錄檔（2026-11-27 加的，為了查「視訊速率掉到下限就回不來、畫面停住」；只留紀錄，不改行為，原因查到之前不要拿掉）。** 兩端所有 `debugPrint` 都另外寫一份到檔案，每一行帶時間，超過 20 MB 會把舊的改名成 `.old`：

```bash
adb shell cat /sdcard/Android/data/tw.com.tutorarthur.camboard.client/files/cam-board-client-debug.log > /tmp/cam-board-client-debug.log   # 看板端（1.3.0 起）；開發版、正式版都讀得到，重裝 app 不會清掉（解除安裝才會）
adb shell "run-as tw.com.tutorarthur.camboard.client cat files/cam-board-client-debug.log" > /tmp/cam-board-client-debug.log   # 1.2.0 以前的位置，只有開發版讀得到
cat ~/Library/Containers/tw.com.tutorarthur.camboard.host/Data/tmp/cam-board-host-debug.log                                          # 鄉民端
```

裡面除了照片的去向，還有每一條視訊連線的狀態變化（`連線 看板端#1：ICE → …`）和每秒一次的 WebRTC 統計（`統計 看板端#1 outbound-rtp …`、`candidate-pair …`；鄉民端是 `inbound-rtp`）。統計是從連線開始累計的，要看某一段就拿前後兩筆相減。救援的每一步也都在裡面：鄉民端的 `訊息連線：…`（幾秒沒回應、為什麼換連線、有沒有接回）、`視訊：…`（幾秒沒有新畫面、為什麼重建、畫面有沒有回來）、重複的照片被丟掉；看板端的接回、補送第幾次、放棄哪一張、重建視訊、App 進出前景、註冊與撤銷。還沒到要救的程度但已經等了 1.5～2 秒以上也會記（「已經 N 秒沒有…」），用來看出差一點就要觸發的情況。查這個問題時先看：看板端的 `availableOutgoingBitrate`（估計的頻寬）、`retransmittedBytesSent`（重送）、`targetBitrate`；鄉民端的 `packetsReceived`、`packetsLost`、`framesDecoded`、`freezeCount`；兩端 `candidate-pair` 的 `requestsSent`／`responsesReceived`（確認對方還在的封包有沒有回應）。程式在 `lib/services/debug_log.dart`（兩個 app 各一份）。整合測試不經過 `main()`，所以不寫檔，紀錄只在測試的輸出裡。

**2026-11-27 用上面的紀錄查到的（還沒修，原因只查到一半）。** 在使用者家裡的 Wi-Fi上，視訊連線的 UDP 路徑會突然變成「手機往電腦幾乎全掉」：手機無線網卡照常送出（`/proc/net/dev` 的 wlan0 送出數每秒 150～1700），電腦無線網卡沒收到（`netstat -I en0 -b` 的收到數跟視訊連線收到的一致）。同一時間同方向另一條單純的 UDP（`nc -u`，7 Mbps）和 TCP 都正常，所以只有 WebRTC 那一條被影響。WebRTC 另外還有一條 ICE-TCP 的備用路徑是通的，但 UDP 那條每隔約 8 秒漏過一個確認封包就被判定「又通了」而切回去，於是畫面「通幾秒、斷幾秒」，最後停住；頻寬估計掉到下限回不來也是這個造成的，不是 WebRTC 自己卡住。看板端紀錄裡同一秒有兩筆 `candidate-pair`、其中一筆「送很多、收 0」就是這個狀況。改用手機熱點（不經過那台基地台）跑四分鐘沒有發生，只有一般的速率起伏。已經排除的：鄉民端太忙、放到最大、視窗被蓋住、連拍、手機用電池或充電、手機的 ARP 紀錄失效。照片連線偶爾卡住（TCP 只剩涓滴）看起來是同一個環境問題，電腦端的 Recv-Q 一直是 0，不是鄉民端沒讀。

這些 `-d macos` 的測試，測試的視窗要在最前面才會動。使用者自己也開著一個鄉民端時，測試會卡住不動：不要關掉使用者的鄉民端，改用 `osascript -e 'tell application "System Events" to set frontmost of (first process whose unix id is <測試程式的 pid>) to true'` 把測試的視窗叫到最前面。

手機用無線 adb 連著時，傳大檔會卡住，直接 `adb install` 或 `flutter run` 都裝不上去。用 `tools/install-client-wireless.sh`（先 `fvm flutter build apk --debug --target-platform android-arm64`）。

執行與建置：

```bash
cd cam-board-host && fvm flutter run -d macos           # 鄉民端
cd cam-board-host && fvm flutter build macos --debug
cd cam-board-client && fvm flutter run                  # 看板端，需要接上 Android 實機
cd cam-board-client && fvm flutter build apk --debug
```

**鄉民端的 Windows 版（2026-11-29 開始做，2026-11-30 出版 1.4.0）。** 不另開 repo：`cam-board-host` 裡多一個 `windows/`，`lib/` 跟 Mac 共用，裡面沒有任何平台判斷。在 Windows 上建置要 Visual Studio 的「使用 C++ 的桌面開發」，而且要開「開發人員模式」（Flutter 要建符號連結）。指令一樣前面加 `fvm`，在 Git Bash 或 PowerShell 都可以：

```bash
cd cam-board-host && fvm flutter build windows --debug          # 成品在 build/windows/x64/runner/Debug/cam_board_host.exe
cd cam-board-host && fvm flutter test integration_test/window_control_test.dart -d windows   # 會實際移動視窗
```

- `windows/CMakeLists.txt` 裡的 `add_compile_options(/utf-8)` 不能拿掉：繁體中文 Windows 的編譯器預設用 Big5 讀原始碼，`flutter_webrtc` 的 C++ 會編不過（C4819 被當成錯誤）。同一個原因，`windows/runner/main.cpp` 裡的視窗標題寫成 `\u` 跳脫。
- 跑過 `-d windows` 的整合測試之後，`build/` 裡的 exe 是測試用的：直接開會沒有視窗、也不寫紀錄檔。要手動開 app 之前先重跑一次 `flutter build windows`。
- 在 Windows 上執行 `flutter create` 或 `pub upgrade` 會把 `pubspec.lock` 裡的 `flutter_webrtc` 升上去；Windows 版要跟已出版的 Mac 版用同一組套件，被改到就 `git checkout pubspec.lock` 再 `pub get`。
- 紀錄檔在 `%TEMP%\cam-board-host-debug.log`。
- 已經確認的：建置得起來、單元測試和 `window_control_test`（沒有邊框、位置大小、比例、放到最大、還原）在 Windows 10 上通過、app 開得起來；手動輸入位址找得到看板（使用者試的）；`watch_real_board_test -d windows` 連續看五次都收得到 1080×1920 的畫面；使用者用桌面上的除錯版實際抄錄，有存到照片；`recovery_real_board_test -d windows` 通過（換訊息連線、重建視訊、之後照片仍收得到）。正式版建得出來、裝得起來、開得起來（見下一條）。**還沒確認的**：正式版連真的看板（看畫面、抄錄）、在沒裝過開發工具的 Windows 上安裝、Windows 11。按拍照的人沒辦法馬上看到提示時，`recovery_real_board_test` 加 `--dart-define=SHOT_WAIT=90` 把每次等拍照的秒數拉長，並請對方每 10 秒按一次。`discovery_test` 用的 `dns-sd` 是 Mac 的指令，Windows 上要另外想辦法廣播假看板。
- **自動搜尋在使用者的 Windows 電腦上找不到看板：原因是那台電腦上的 Avast 防火牆擋掉了群播（2026-11-30 查到；使用者把那個網路在 Avast 裡改成信任之後，清單上就出現看板了）。** 不是 app 的問題，也不是有線網路的問題。證據：(1) 同一個程式用 `bonsoir` 搜尋任何類型的服務（連 `_services._dns-sd._udp` 都試了）15 秒內一個都沒有；(2) 從那台電腦送出的 mDNS 查詢（IPv4、IPv6 群播、直接對手機）和 SSDP 查詢全部收不到任何回應，同一時間對手機的 TCP、ping、WebRTC 都通；(3) IPv6 的鄰居表裡有手機，所以群播在有線和 Wi-Fi 之間其實是通的；(4) 那台電腦登記的防火牆是 Avast（Windows 自己的防火牆規則因此不是實際在擋的那一層），Avast 的設定檔（`C:\ProgramData\Avast Software\Avast\fw\config.xml`）裡，公用網路的 `AllowMulticastTrafficPublic` 和 `AllowIGMPTrafficPublic` 都是 0、私人網路的是 1，而那個網路被歸在「公用」。解法是在 Avast 的防火牆裡把這個網路改成「私人／信任」；這是使用者的安全設定，由使用者自己改。之前懷疑過的 TeamViewer（它也佔著 UDP 5353）不是原因：改 Avast 的時候它還在執行。**對產品的意義**：Windows 使用者在「公用」網路或裝了第三方防火牆時，自動搜尋可能整個失效，而且畫面上看起來跟「還沒有看板註冊」一模一樣；手動輸入位址不受影響。安裝說明要提這一點。`watch_real_board_test` 的第二個測試（自動搜尋）在找不到時不會自己結束，會卡到整個測試逾時；第一個測試的結果要從輸出裡看。
- **Windows 的安裝檔是 Inno Setup 做的 exe（使用者 2026-11-30 定的，做法照 zh-cn-to-tw 的 Windows 版）。** `tools/release-windows.sh build`（在 Git Bash 裡跑）建置正式版、確認成品的版本、把 Visual C++ 執行階段的三個 DLL（`msvcp140.dll`、`vcruntime140.dll`、`vcruntime140_1.dll`）一起放進去、用 `cam-board-host/windows/packaging/installer.iss` 包成 `dist/cam-board-host-<版本>-setup.exe`、印出檢查碼。裝在使用者自己的資料夾（`%LOCALAPPDATA%\Programs\CamBoardHost`），不需要系統管理員權限；開始功能表和解除安裝清單上的名字是「看板的鄉民」，發行者寫「阿舍老師」（跟 zh-cn-to-tw 一樣）。執行檔和安裝檔的檔名維持英文（`cam_board_host.exe`），原因寫在 `installer.iss` 開頭。`installer.iss` 要存成帶 BOM 的 UTF-8；裡面的 `AppId` 出版之後不能改，新版靠它蓋掉舊版。安裝精靈的文字是 Inno Setup 預設的英文。2026-11-30 用 1.4.0 的程式試過：安靜安裝、開得起來、版本正確、解除安裝後不留檔案；使用者也自己點安裝檔裝過一次，回報可以。發行者、英文的安裝精靈、不簽章、解除安裝不刪鄉民名稱，使用者 2026-11-30 都說沒問題，是定案。解除安裝不會刪掉記住的鄉民名稱（`%APPDATA%\tw.com.tutorarthur.camboard\看板的鄉民`）。安裝檔沒有簽章，Windows 的 SmartScreen 第一次執行時會警告，要按「其他資訊」→「仍要執行」。
- **Windows 版有自己的 Release，標籤 `v<版本>-windows`、檔名 `cam-board-host-<版本>-setup.exe`（2026-11-30）。** 原因：安裝檔要在 Windows 上建，跟 Mac 的不是同一台電腦，而 `cam-board-host` 的 Release 發布之後不能再加檔案（v1.4.0 已經鎖住，只有 dmg）。使用者 2026-11-30 決定 Windows 版不是新功能、不另外升版本號，第一版就是 1.4.0。網站用 `js/config.js` 的 `hostWindowsVersion`、`hostWindowsSha256` 顯示「下載 Windows 版」的按鈕（留空就不顯示），`tools/release.sh check` 也會檢查它。出版的順序印在 `tools/release-windows.sh build` 的最後。網站上 Windows 的安裝說明（SmartScreen 的「仍要執行」、清單空著時檢查防火牆或手動輸入位址）是 Claude 擬的，使用者還沒看過。兩個下載按鈕現在叫「下載 Mac 版」「下載 Windows 版」（原本只有一個「下載看板的鄉民」）。出一版要兩台電腦：Android 和 Mac 的在 Mac 上建，Windows 的在 Windows 上建。
- **Windows 版 1.4.0 已出版（2026-11-30，Claude 照 `tools/release-windows.sh` 印出的順序做的）。** Release 在 `beethoreven/cam-board-host` 的 `v1.4.0-windows`（標籤指向建出安裝檔的那個 commit，不標成 Latest），`tools/release.sh check` 三個下載都通過。出版前使用者自己用安裝檔裝起來、連真的看板測過。程式跟 Mac 的 1.4.0 相同，只多了 `windows/`。
- **Windows 版 1.4.0 的問題：看板端按「不給看了」之後，鄉民端停在全黑、沒有邊框的觀看視窗，關不掉（2026-12-01 使用者遇到，1.4.1 已修）。** 原因是 `NativeWindowControl` 每次都用套件的 `getCurrent()` 找自己的視窗，而它在 Windows 上問的是系統「這條執行緒作用中的視窗」（`GetActiveWindow`），有時是空的；空的時候回到清單的那一步（`showList`）丟例外，`ViewerController._finish` 走不到 `notifyListeners`，畫面就留在觀看畫面，狀態卻已經是清單，所以「不看了」也沒反應，無邊框的視窗又沒有關閉鈕。macOS 的 `getCurrent()` 拿不到主視窗時會退回第一個視窗，所以沒有這個問題。修法三件：(1) Windows 上第一次拿到視窗就記住編號，之後用編號找，一開始就拿不到時自己列出最上層視窗找（`lib/services/own_window_windows.dart`，用 `dart:ffi`，所以 `ffi` 變成直接相依）；(2) `_finish` 裡視窗還原失敗也照樣通知畫面；(3) 沒有人接住的錯誤寫進紀錄檔（`debug_log.dart` 的 `_logUncaughtErrors`；之前正式版完全沒有痕跡，這次就是因此只能用猜的）。順便修了另一個：Windows 上視窗縮到最小時被結束，設的大小不會留下來，還原後仍是觀看的大小；現在先把視窗叫回來再還原。這兩處 Windows 專屬的處理都用 `Platform.isWindows` 包著，macOS 的行為沒動（在 Mac 上沒辦法驗）。**沒有證實的部分**：使用者那一次 `getCurrent()` 為什麼是空的。卡住的程式當時還活著，每條執行緒都在閒置（不是當掉），但 Dart 那邊的狀態讀不到。試出來會變空的順序是「無邊框 → 縮到最小 → 還原 → 隱藏」；只退到背景、只縮小、有邊框時隱藏都不會。使用者當時做了什麼沒問到。下次再發生，紀錄檔裡會有 `回到清單時視窗還原失敗` 或 `沒有接住的錯誤`。測試：`fvm flutter test integration_test/window_out_of_sight_test.dart -d windows`（修正前三個都失敗；測試的視窗要在最前面，跑的時候同時在用別的視窗會在前置條件那一步失敗，重跑即可）。**Windows 版 1.4.1 已出版（2026-12-01，只出 Windows，使用者定的版本號）。** Release 是 `v1.4.1-windows`，網站的「下載 Windows 版」指向它；出版前把安裝檔裝在這台電腦上（蓋過 1.4.0）確認開得起來、版本是 1.4.1+6，`tools/release.sh check` 三個下載都通過。沒有用真的看板再走一次「不給看了」。**鄉民端的 `pubspec.yaml` 因此是 `1.4.1+6`，看板端還是 `1.4.0+5`，Mac 版和看板端已出版的仍是 1.4.0**：`tools/release.sh build` 會檢查兩邊版本一樣，下次在 Mac 上出版要先把兩邊改成同一個新版本（`+` 後面的數字要比 6 大）。Mac 版沒有這個問題，但程式是共用的，下次出 Mac 版前要在 Mac 上跑一次 `window_control_test` 和單元測試。

兩端的圖示（看板端是古代的告示牌，鄉民端是一個人站在告示牌前的背影，Q 版，2026-11-28 使用者定的方向）是用 `tools/icons/make.py` 裡的 SVG 畫的。要改圖就改那個檔案再執行一次，它會產生各種尺寸並直接放進兩個 app；不要手動改 app 裡的 PNG。看板端在 Android 8 以上用「前景＋背景」兩層的圖示。

```bash
python3 tools/icons/make.py
```

**網站 `cam-board-web`（2026-11-28 上線，<https://cam-board.github.io/cam-board-web/>）。** 使用者要一個像 all-mo-diary、mama-fufood 那樣的網站。那兩個專案的網站是 GitHub Pages 上的靜態網頁加管理後台；cam-board 沒有伺服器也沒有登入，所以只做靜態的部分：介紹、兩個 App 的下載、安裝說明（含 Mac 第一次打開要「強制打開」）、畫面去了哪裡。下載按鈕連到 `beethoreven/cam-board-client` 與 `beethoreven/cam-board-host` 的 GitHub Releases（標籤 `v<版本>`，檔名 `cam-board-client-<版本>.apk`、`cam-board-host-<版本>.zip`；鄉民端 1.4.0 起是 `.dmg`），版本號在 `cam-board-web/js/config.js`。整理好的安裝檔放在 `dist/`（不進版本控制）。使用者 2026-11-28 決定照那兩個專案的做法，開一個跟專案同名的 GitHub 組織 `cam-board`，repo 是 `cam-board/cam-board-web`，網址會是 `https://cam-board.github.io/cam-board-web/`；已經掛成 submodule。組織、repo、Pages 和兩個 v1.0.0 的 Release 使用者都建好了，回報網站和兩個下載都正常。出新版時要做的事寫在 `cam-board-web/README.md`。網站上的文字是 Claude 擬的，使用者沒有提出修改。

**出版用 `tools/release.sh`（2026-11-28 加的）。** `tools/release.sh build` 建置兩端的正式版、確認兩邊版本號一樣、驗鄉民端的簽章和成品裡的版本、照網站下載連結要的檔名放進 `dist/`、印出檢查碼和接下來的步驟；`tools/release.sh check` 實際下載網站 `js/config.js` 上寫的版本並比對檢查碼。上傳和推送它不做，由使用者自己來。網站上每個下載按鈕下面都有 SHA-256：Mac 版沒有公證，這是使用者唯一能自己驗證檔案的方法，所以每一版都要更新，不能省。

## 架構

**規則放在 core，app 只負責接上真實世界。** `cam-board-core` 不依賴 Flutter，也不碰網路、鏡頭、視窗；它定義的是可以單獨測試的規則。app 那一層在做任何事之前先問 core 的狀態物件（`BoardSession`、`ViewerSession`）這個動作合不合法，再去操作網路或畫面。新增行為時先在 core 加規則和測試，再到 app 接上。

**app 的分層**：每個 app 的 controller 把 core 的規則接上 `lib/services/` 裡的服務。看板端是 `BoardController`；鄉民端是 `BoardListController`（看板清單）和 `ViewerController`（觀看）。服務（區域網路廣播與搜尋、連線、鏡頭、WebRTC、視窗、螢幕恆亮）都先定義介面再實作，測試時換成 `test/fakes.dart` 裡的假服務。真的實作另外測：WebSocket 用真的連線、視窗用真的 macOS 視窗；WebRTC 和鏡頭只能靠實機驗收。

**連線流程**（訊息格式在 core 的 `signal_message.dart`）：

1. 看板端註冊時用 mDNS 廣播 `_cam-board._tcp`，鄉民端搜尋得到看板清單。部分手機熱點會擋 mDNS，所以鄉民端另外支援手動輸入看板端顯示的位址。手動加入的看板不會自己更新，鄉民端每 20 秒重新問一次它的名稱：名稱變了就更新，連不上就在位址後面標「（連不上）」但不移除。
2. 看板端在手機上開 WebSocket 伺服器（預設埠 47800）。鄉民端一連上，看板端先送 `hello` 報上名稱和通訊協定版本；鄉民端手動輸入位址時就是靠它確認對方是看板。鄉民端要看畫面時送 `join`，看板端回 `offer`，鄉民端回 `answer`，雙方互送 `candidate`；看板端的網路路徑全部找完時再送一則 `candidates_done`。
3. 之後畫面走 WebRTC 在兩台裝置之間直接傳，只送畫面、不送聲音。兩端都不設定任何 ICE 伺服器，因為只在區域網路內連線，這也是沒有網路的熱點能用的原因。
4. 任一方送 `bye` 並附上原因就結束。

**卡住時自己救回來**（2026-11-27 加的；規則和數值在 core 的 `recovery.dart`）。網路有時會讓某一條連線幾乎不通、其他連線卻正常，兩端不能默默卡著：

- **訊息連線**：鄉民端每秒送 `ping`，看板端馬上回 `pong`（不排隊）。3 秒沒有任何回應，或看板端說要傳照片後資料 3 秒沒到，鄉民端就開一條新的 WebSocket，送 `resume` 帶上 `join` 時給過的代號（`session`）。看板端把那位鄉民端的狀態搬到新連線（`SignalServer.adopt`），舊連線關掉且不算離開。連續 3 次接不回去才放棄。鄉民端的連線斷掉後，看板端留它 10 秒（`resumeGrace`）等它接回來。這段在鄉民端的 `lib/services/board_signal.dart`，不碰視訊，可以單獨測。
- **視訊連線**：鄉民端從每秒的統計看「解出幾張」，連續 5 秒沒增加就送 `video_restart`，看板端關掉舊的 `ViewerLink`、建新的、重送 `offer`。鏡頭、抄錄狀態、視窗都不動。重建後畫面有回來就算成功、之後再壞再救；連續 3 次都等不到畫面才放棄。掉幾個封包、頓一兩秒不處理，那是 WebRTC 自己的事。第一次連線還沒有過畫面時不重建，仍由 `connectTimeout` 處理。
- 帶了代號的鄉民端，它的視訊連線斷掉時看板端不結束它（等它要求重建）；沒帶代號的（舊版）照舊直接結束。
- 視訊連線斷掉後，看板端等鄉民端要求重建最多 15 秒（`videoRestartGrace`），過了就結束它，鏡頭才關得掉。
- 換訊息連線接回時，`resume` 會帶上鄉民端現在有沒有在抄錄，看板端以它為準：換連線的那一下，`record_start`／`record_stop` 可能沒送到，不這樣做兩端會對不上。
- 一條已經是鄉民端的連線不能再用 `resume` 變成另一位（會留下一筆沒人清的鄉民端，鏡頭關不掉），看板端直接結束它。
- 這是繞過網路的問題，不是修好它；視訊改走 TCP（備用路徑其實是通的）還沒做，是另一個決定。

看板端的伺服器開在區域網路上，誰都連得到，所以 `signal_server.dart` 在進門前先擋：帶 `Origin` 的連線（網頁發出的）、不是從區域網路來的對方（規則在 core 的 `isLanPeer`：對方要是私有網段，而且跟手機自己在 Wi-Fi／熱點上的位址是同一大段——10.x、172.16～31.x、192.168.x 各算一大段。只比大段不比更細，是因為學校的網路常分成好幾個小網段；多擋這一層是因為有些電信業者的行動網路位址也是 10.x。被擋掉的連線只會收到 403，鄉民端那邊看起來是「連不上」，查這類問題時要記得這條規則）、超過連線數上限的；連上之後 10 秒沒送過一則看得懂的訊息、或送來超大訊息或二進位資料的會被關掉。一則訊息超過 256 KB，讀到讓它超過的那個資料框的開頭就斷線，不會先收進記憶體，拆成很多個小資料框送也一樣。1.2.0 只擋得到單一資料框（`WebSocketTransformer.upgrade` 的 `maxPayloadLength`），拆開送的 dart:io 會全部接起來；之後的版本改成自己回覆升級的要求、把底層連線包一層先看每個資料框的開頭（`guarded_socket.dart`，規則在 core 的 `MessageSizeGuard`），也因此不使用壓縮。實機上用正式版跑過 `recovery_real_board_test`（連線、拍照、換訊息連線補送、重建視訊都正常）；升級 Flutter 時要確認 `WebSocket.fromUpgradedSocket` 還在。同一個位址同時最多 4 條連線（`maxPerAddress`），名額從決定收它算到連線真的關掉，換連線接回時舊的那條立刻還名額。伺服器仍然開在手機的所有網路介面上、靠檢查對方的位址來擋：評估過只綁區域網路的位址，但位址一變就得重綁、正在看的鄉民端會全部斷線，同時有 Wi-Fi 和熱點時還要開兩個，換來的保護跟現在的位址檢查差不多，所以不改。鄉民端送了 `join` 之後超過 core 的 `answerTimeout`（10 秒）沒回 `answer`，看板端就結束它，鏡頭不會為了它一直開著。這些只擋掉不照規矩的連線，不是驗證身分：同一個區域網路上任何人都還是連得進來、看得到畫面（除非看板端開了配對碼）。

**加密（通訊協定 7，2026-11-29）。** 視訊走 WebRTC，本來就有加密（DTLS-SRTP；實機的統計裡看得到 `dtlsState=connected` 和 `srtpCipher`）。訊息連線從協定 7 起也加密：看板端每次註冊用 `tls_identity.dart` 產生一把臨時金鑰和一張自簽憑證，伺服器用 `HttpServer.bindSecure`；鄉民端用 `wss` 連線、不檢查憑證（`board_socket.dart`）。所以同網路上只是監聽的人，看不到鄉民名稱、配對碼、觀看代號和抄錄的照片。**擋不住的**：有人主動假裝成看板端，或站在中間轉送（使用者決定不做看板身分驗證）。選 TLS 而不是自己在訊息層加密，是因為用系統的實作、照片不用在 Dart 裡逐張加密、訊息格式和救援流程都不用動。舊版（協定 6 以前）和新版互連：清單上搜尋到的看板會在連線前就顯示版本不同；手動輸入位址的只會看到連不上，因為一邊加密一邊沒有，連版本都問不到。

看板端處理鄉民端的訊息、斷線、「不給看了」、撤銷註冊，是排隊一件做完才做下一件（`BoardController._serial`）。處理 `join` 要開鏡頭、建連線，中間會等好幾次；不排隊的話，空檔裡另一個鄉民端加入會讓鏡頭開兩次，同一個鄉民端這時斷線則會留下一條沒人的連線、鏡頭關不掉。新增會動到這些狀態的流程時要走同一個排隊。

網路路徑（`candidate`）常常比連線資訊還早到，兩端都用 core 的 `CandidateGate` 先留著，等連線資訊處理完再交給 WebRTC；鄉民端另外把收到的訊息排隊，一則處理完才處理下一則。少了這兩件事，連線會時好時壞。

鄉民端從點了看板起算，超過 core 的 `connectTimeout`（5 秒）畫面還沒出來就放棄並回到清單。原因由 core 的 `ConnectProgress` 依連線進行到哪一步判斷：連不到看板端、看板端沒回應、交換到一半中斷、或看板端的路徑都送完了（收到 `candidates_done`）卻沒有一條連得通。最後一種代表兩台裝置之間的網路不通，重試沒有用。`candidates_done` 只用來判斷原因，不交給 WebRTC。計時在 `ViewerController`。

**抄錄**：鄉民端連上後可以按「我要抄錄」，選一個位置，在裡面建立 `{看板名稱}抄錄紀錄_26-11-25-14-30-05` 這種名稱的資料夾，並送 `record_start` 告訴看板端。看板端按「拍照」時，擷取鏡頭現在的畫面（還沒經過視訊壓縮，也不轉成圖檔，格式見 core 的 `raw_frame.dart`），只對抄錄中的鄉民端送 `shot`（帶寬、高、要轉幾度才是正的），後面緊接著一筆 WebSocket 的二進位訊息就是那張畫面；沒有人在抄錄時什麼都不做。鄉民端確認收完整就回 `shot_received`，看板端這時就顯示『{鄉民的名稱}抄錄了這個內容』；之後鄉民端才把畫面換成紅綠藍、轉正、套用自己當下的旋轉與左右反轉，壓成 PNG 存成 `2026_11_27_11_31_10_001.png`、`2026_11_27_11_31_10_002.png`……（前面是這次抄錄開始的時間，跟資料夾名稱裡的是同一個時間；規則在 core 的 `shotFileName`）。轉成 PNG 不要搬回手機做，也不要讓看板端等存檔：手機轉一張要 1.2～1.7 秒（2026-11-25 實測），所以才改成這樣；代價是存不進去時只有鄉民端自己知道。鄉民的名稱在 `join` 裡帶過去，沒填時用「路邊的不知名看板」（core 的 `defaultViewerName`，使用者 2026-11-29 定的；之前用電腦的名稱，那通常帶著擁有者的名字）。看板端只在「真的傳過這一張給這個鄉民端、而且它還沒回報過」時才顯示提示（core 的 `BoardRecorders.shotConfirmed`）。照片送出後，看板端把畫面留在記憶體裡等回報（`BoardRecorders`，上限 20 MB；滿了就丟掉最舊的那一張並提示誰沒收到，新的照樣拍，不能擋著不給拍）；鄉民端換連線接回來時照編號補送，一張最多補 3 次、最久等 10 秒，之後放棄並提示誰沒收到。補送的可能是其實已經收過的那一張，所以鄉民端用編號去重（`ViewerRecording.firstTime`）：再回報一次，但只存一次。同一秒內抄錄第二次時，資料夾名稱用下一秒，不跟上一次共用。照片先寫到暫時檔（`….png.<數字>.part`）再改名；存到一半程式被關掉會留下暫時檔，那一張補不回來（畫面只在記憶體裡，看板端也早就收到回報）。鄉民端在同一個位置開始新的抄錄時、以及每次存下一張之前，把沒存完的暫時檔刪掉，並在觀看畫面上方跳出提示說是哪個資料夾的第幾張，10 秒後消失（使用者 2026-11-29 要求：可以刪，但刪的時候要說）。只進名稱符合抄錄資料夾格式的資料夾、只刪符合暫時檔格式的檔。鄉民端按「抄錄完了」時，看板端把它還沒回報的照片一起清掉（留著的話，它下一次抄錄接回連線時會被補送進新的資料夾）。已經放棄的照片之後才被回報收到，照樣顯示『…抄錄了這個內容』一次：看板端說過它沒收到，但它其實存下來了。鄉民名稱跟別人一樣時，看板端在後面加編號（「阿明（2）」）。存檔等超過 30 秒就不等了，那個檔名跳過不再用，所以流水號偶爾會跳號。按「抄錄完了」送 `record_stop`；觀看結束時抄錄也跟著結束。規則在 core 的 `recording.dart`。

**看板端的鏡頭控制**：縮放、對焦、擷取畫面走自己寫的 Android 程式（`cam-board-client/android/.../CameraControl.kt`），不用 flutter_webrtc 的 `Helper`。原因是套件設定縮放或對焦時會把鏡頭的設定整個換掉、互相蓋掉，也沒有真的觸發對焦，擷取功能存的又是 JPEG。所以 `CameraSource.apply` 每次都同時帶縮放和對焦，不要拆開。這段 Kotlin 用反射取得 flutter_webrtc 1.6.3 沒有公開的欄位，升級套件前要檢查：對照新版原始碼確認用到的欄位名稱沒變，把 `cam-board-client/android/app/build.gradle.kts` 裡的 WebRTC SDK 版本改成套件用的那一版，再用實機試一次對焦、縮放、拍照。「自動對焦」開關的規則（開著時點擊對焦維持 5 秒、關著時一直鎖住、鏡頭重開時套回去）在 core 的 `focus_control.dart`。鎖住對焦一律是「對好焦之後把鏡頭固定在回報的距離」（對焦模式關閉＋指定距離），不能只靠「不觸發就不對焦」的模式：實機在那個模式下，畫面內容一變相機還是會自己重新對焦。鏡頭實際的對焦狀態與位置一有變化會寫進 logcat（標籤 `CamBoardCamera`，`lens` 開頭），查對焦問題時看這個；不要用 `adb shell dumpsys media.camera`，它在這支手機上會讓相機服務當掉。

看板端第一個鄉民端加入時才開鏡頭，最後一個離開時關掉；重建視訊連線、換訊息連線接回來都不會動到鏡頭（那位鄉民端一直都在）。**不要改成註冊就開鏡頭**：2026-11-27 試過一天，加入的時間沒有變快（改前改後都是 4～5 秒，時間花在建立連線不是開鏡頭），手機接著電腦的 USB 放七小時電量卻從 81% 掉到 47%，而且等候時畫面上根本沒有顯示鏡頭，所以改回來了。真的要在等候時就開鏡頭，應該是為了「在手機上先看到畫面、擺好位置」，那要連預覽一起做。註冊期間每 10 秒重找一次手機的位址（只是列出網路介面），所以開著畫面時換 Wi-Fi 或開關熱點，畫面上的位址會跟著變。App 回到前景時，有人在看的話會確認鏡頭還拿得到畫面，拿不到就重開（`BoardController.ensureCameraAlive`）；重開後原本的視訊連線拿的還是舊畫面，由鄉民端發現停住後要求重建。每個鄉民端各一條連線（`ViewerLink`），共用同一個鏡頭畫面，所以一個看板可以同時給多個鄉民端看；一個鄉民端一次只看一個看板。`hello` 和 `join` 都帶有通訊協定版本，兩端版本不同時在這一步就拒絕。改動訊息格式時要遞增 `protocolVersion`（目前是 6；已出版的 1.0.0 是 5，所以 1.0.0 和 1.1.0 互相連不上，會提示兩邊都更新）。

**「不用留黑」**：鄉民端的視窗永遠等於畫面的大小和比例，不留黑邊。「放到最大」是在螢幕內維持比例放大並置中，不使用 macOS 原生全螢幕（原生全螢幕會把空白處塗黑）。計算在 core 的 `view_geometry.dart`，`ViewerController` 每次畫面大小、旋轉角度或放大狀態改變時重算並套用到視窗。視窗控制用 `window_manager` 0.6.0 底層的 `nativeapi`（見 `window_control.dart` 開頭的說明）。

## 已定案的規格

畫面上的用詞是固定的，不要改寫：

- 看板端：「註冊」「撤銷註冊」，觀看中退出叫「**不給看了**」，「自動對焦」（開關）、「拍照」
- 鄉民端：退出叫「**不看了**」，「我要抄錄」「抄錄完了」，名稱欄位叫「名稱」，配對碼的輸入框叫「配對碼」，旁邊是「送出」「取消」
- 看板端的開關：「需要配對碼」
- 鄉民端顯示的配對碼相關原因：「這個看板需要配對碼」「配對碼不對」「配對碼錯太多次，請過 30 秒再試」（2026-11-29 使用者確認，連同「看板端的鏡頭開不了」和手動輸入位址的那一句，都是定案）
- 看板端的提示：『{鄉民的名稱}抄錄了這個內容』、『{鄉民的名稱}沒收到這張，請再拍一次』（補送到最後還是沒送到）
- 鄉民端顯示的結束原因多一個：「看板端的鏡頭開不了」（2026-11-28 加的，註冊後相機權限被收回時用；之前會說成「看板端不給看了」）
- 鄉民端刪掉沒存完的暫時檔時的提示：『有 {幾} 張照片沒存完，暫存檔已刪掉：{資料夾名稱} 第 003 張、…』（2026-11-29 使用者確認，是定案）
- 鄉民端手動輸入的位址不是區域網路的：「請輸入看板端畫面上顯示的位址，例如 192.168.43.1」
- 抄錄的資料夾：`{看板名稱}抄錄紀錄_26-11-25-14-30-05`（年月日時分秒各兩位，用 `-` 連接）
- 抄錄的檔名：`2026_11_27_11_31_10_001.png`（這次抄錄開始的時間，年四位、其餘各兩位，用 `_` 連接，後面接三位流水號）。注意資料夾和檔名的時間格式不一樣，這是使用者指定的，不要統一
- App 顯示名稱（2026-11-28 使用者改的）：看板端的 app 叫「鄉民看板」，鄉民端的 app 叫「看板的鄉民」。這是 app 的名字（手機桌面、Dock、Finder、視窗與畫面上方的標題）；畫面裡提到對方時仍然說「看板端」「鄉民端」，文件和程式裡的角色名稱也不變。鄉民端的 `PRODUCT_NAME` 也是「看板的鄉民」，所以建出來的檔案是 `看板的鄉民.app`、執行檔也叫這個名字；識別碼和紀錄檔的路徑不變

行為：

- 註冊本身就代表同意被看，鄉民端點了看板就直接連，不再詢問看板端。
- 例外是看板端打開了「需要配對碼」（2026-11-28 加的，使用者決定做成開關、預設關）：畫面上顯示一組六位數字，鄉民端加入時要帶對才給看，沒帶或帶錯都不開鏡頭。鄉民端第一次點看板不知道要配對碼，會先被拒絕（`pairing_required`），清單上跳出輸入框，輸入後再連一次。連續錯 10 次就 30 秒內不收任何配對碼。每次打開開關都換一組；打開時已經在看的鄉民端不受影響，換連線接回也不用再帶（接回靠的是觀看代號）。開關的狀態只記在記憶體裡：App 每次開啟都是關的，註冊、撤銷註冊不會動到它。規則在 core 的 `pairing.dart`。**它擋的是隨手點進來看。** 協定 7 之後訊息連線有加密，只是監聽的人看不到配對碼和觀看代號了；但有人主動假裝成看板端的話還是騙得到配對碼。
- 「不給看了」結束所有鄉民端的觀看，但看板仍留在清單上；要從清單消失得按「撤銷註冊」。
- 旋轉（90／180／270 度）和左右反轉只影響鄉民端自己的顯示。
- 畫質優先：網路變差時降低每秒張數，不降解析度。視訊速率另有 1 Mbps 的下限（`viewer_link.dart` 的 `_minBitrate`），不要拿掉：沒有下限時，WebRTC 估計的頻寬掉到最低就爬不回來，畫面會停住到重新連線為止（2026-11-25 實機上鏡頭被遮住再放開後發生）。
- 看板端的鏡頭控制：縮放、點擊對焦、切換前後鏡頭。

**背景執行（1.2.0）。** 註冊成功時看板端啟動一個前景服務（`cam-board-client/android/.../BoardService.kt`，類型 camera；Dart 那邊是 `lib/services/background_keeper.dart`），撤銷註冊時結束。它自己不做事，伺服器、鏡頭、視訊都還是 Flutter 那邊在跑；它讓系統不會在 App 退到背景或螢幕關掉後把程式停掉、把鏡頭收走，另外拿著處理器和 Wi-Fi 的鎖。Android 14 起背景中用鏡頭只能靠 camera 類型的前景服務，而且要在 App 還在前景時啟動，所以一定要在註冊那一刻啟動，不能等到有人加入才啟動。啟動失敗不算註冊失敗（留在前景照樣能用）。App 從最近使用被滑掉時 Flutter 那邊就沒了，服務會自己結束（`onTaskRemoved`、`MainActivity.onDestroy`），不留一則背後沒有東西的通知。第一次註冊時會問通知權限，不同意也有效，只是通知列看不到那一則。通知的文字（頻道「註冊中」、標題「鄉民看板」、內容「註冊中，同一個網路上的鄉民端可以看到畫面」）使用者 2026-11-29 確認，是定案；鄉民端清單上的「（連不上）」和網站上說明加密的那一句也是。實機驗過：觀看途中退到桌面再關螢幕，畫面沒停、沒有觸發重建；背景中螢幕關著時鄉民端才加入，鏡頭開得起來，自動搜尋也找得到。註冊期間螢幕照樣保持恆亮（使用者 2026-11-29 決定留著）。


使用者體驗的調整（提示文字、過渡畫面、按鈕樣式等）刻意留到全部功能完成之後再一起處理，開發途中不要做。

尚未實作、之後可能加入：看板端單獨踢出其中一個鄉民端。

**正式版：鄉民端 2026-11-28 第一次建置，看板端還沒有。** 鄉民端用 `cd cam-board-host && fvm flutter build macos --release` 建置，成品在 `build/macos/Build/Products/Release/看板的鄉民.app`，可以直接開啟或複製到「應用程式」，不用每次等 `flutter run` 重新建置。改了鄉民端的程式之後要重新建置一次才會反映到這個 app。做打包時要先處理這幾件事，而且要實機驗證過才算數：

- 看板端的 `android/app/src/main/AndroidManifest.xml` 已補上 `android.permission.INTERNET`（2026-11-28；開發版是 Flutter 自動加的，正式版要自己寫，沒有它手機上開不了給鄉民端連的伺服器）。正式版建得出來（`fvm flutter build apk --release --target-platform android-arm64`，成品在 `build/app/outputs/flutter-apk/app-release.apk`），2026-11-28 裝到手機上（用使用者自己的金鑰簽章）跑過 `recovery_real_board_test`：註冊開得了伺服器、有畫面、拍照、換訊息連線補送、重建視訊都正常，鏡頭控制（靠反射的那一段）也正常，鄉民端離開後鏡頭有關。1.2.0 的正式版讀不到手機上的紀錄檔（`run-as` 只能用在開發版）；1.3.0 起紀錄檔改放到外部儲存空間裡 App 自己的資料夾，adb 直接讀得到，其他 App 讀不到（`debug_log.dart` 的 `logFolders`；那個資料夾拿不到時退回原本的位置）。實機上用正式版確認過讀得到。開發版和正式版簽章不同，互換要先移除，手機上的名字和紀錄檔會清掉。正式版會縮減程式碼，`CameraControl.kt` 用反射讀的那些欄位靠 flutter_webrtc 自帶的保留規則（`-keep class com.cloudwebrtc.webrtc.**`、`org.webrtc.**`）才不會被改名，升級套件時要確認規則還在。
- 鄉民端的 `macos/Runner/Release.entitlements` 已補上 `com.apple.security.network.server`（2026-11-28）。正式版建得出來、能啟動、會寫紀錄檔；2026-11-28 使用者用正式版鄉民端連正式版看板端實際用過一輪（看畫面、抄錄、拍照），回報正常。建出來的 app 只有本機簽章（adhoc），在這台電腦上可以用，要給別人得用 Developer ID 簽章並公證。
- 看板端正式版目前用開發用的金鑰簽章（`build.gradle.kts`）。Android 的簽章不用付費，自己產生一把金鑰就好；不換也裝得起來，但那把開發用金鑰只存在這台電腦上，電腦重灌或換電腦就沒了，之後出的新版會因為簽章不同而裝不上去，使用者得先移除舊版。使用者 2026-11-28 決定換成自己的金鑰：`android/app/build.gradle.kts` 會讀 `android/key.properties`（不進版本控制，格式見 `key.properties.example`），有的話用裡面指定的金鑰簽正式版，沒有就退回開發用的金鑰。金鑰檔放在專案資料夾以外。金鑰的密碼只有使用者知道，不要問、不要代為產生、不要寫進任何會被 commit 的檔案。
- 使用者沒有 Apple 的付費開發者帳號，也不打算買：鄉民端只能是本機簽章，拿到別台 Mac 第一次開會被系統擋，要到「系統設定 → 隱私權與安全性」按「強制打開」。這是定案，發佈時附上說明就好，不要再提公證。
- 兩個 app 的版本號：已出版的是 `1.4.0+5`（2026-11-29；跟 1.3.0 相比程式只差版本號，改的是鄉民端的安裝檔從 zip 變成 dmg。出版前把要上傳的 APK 裝到使用者的手機上跑過 `recovery_real_board_test`，通過；dmg 由 `build` 掛起來檢查過）。再上一版 `1.3.0+4`（2026-11-29，Claude 照 `tools/release.sh` 的順序出版，`check` 通過）。1.3.0 裡有：一則訊息的大小上限（拆成小資料框的也擋）、同一個位址的連線數上限、刪掉沒存完的暫時檔並提示、看板端紀錄檔改放 adb 讀得到的位置、兩端記下視訊實際走哪條路徑、`VIDEO_PATH` 對照用的開關。通訊協定沒變（7），所以 1.2.0 和 1.3.0 可以互連。出版前 Claude 把要上傳的那份 APK 裝到使用者的手機上跑過 `recovery_real_board_test`（通過），鄉民端正式版只確認開得起來、版本正確；刪暫時檔的提示沒有在實機上看過。上一版 `1.2.0+3`（2026-11-29，出版前使用者在實機上用兩端的正式版驗過）。1.2.0 裡有：訊息連線加密（協定 7）、看板端背景執行、重建視訊時檢查鏡頭、鄉民端預設名稱「路邊的不知名看板」、資料框大小上限、註冊期間更新畫面上的位址、手動加入的看板重新確認。1.1.0 以前的版本和 1.2.0 互相連不上。之後只有 Windows 版出了 1.4.1（見 Windows 那一段）。下一版的版本號還沒定。
- **1.4.0 做的事（使用者 2026-11-29 定的，做法要跟 zh-cn-to-tw 的 Mac 版一致）：**
  1. **已做完：鄉民端正式發布的檔案從 zip 改成 dmg**（打開後把 app 拖進旁邊的「應用程式」）。zip 是 1.0.0 時 Claude 自己選的，沒有先問；已出版的 1.0.0～1.3.0 換不掉。`tools/release.sh build` 會包 dmg、掛起來確認裡面的 app 簽章和版本都對、再卸掉。網站用 `js/config.js` 的 `hostFormat`（`zip` 或 `dmg`）決定下載的檔名和安裝說明顯示哪一種步驟；1.4.0 起是 `dmg`。dmg 的安裝步驟那一句使用者 2026-11-29 確認，是定案。
  2. **建置資料夾維持 Flutter 預設的 `build`，不改成 `.build`（使用者 2026-11-29 決定）。** 本來想跟 zh-cn-to-tw 一樣放隱藏資料夾，讓建置出來的 app 不出現在 macOS 的 App 列表上。不改的原因：Flutter 的建置資料夾不是專案的設定，是這台電腦上整個使用者的設定（`flutter config --build-dir`），沒辦法寫進 repo；一改，這台電腦上所有 Flutter 專案都會換位置，而每個專案的 `android/build.gradle.kts` 裡寫死了 `../../build`，沒跟著改的會建置失敗。改用「建完取消登記」達到同樣的結果：`tools/release.sh build` 建完會自己做；**跑完任何 `-d macos` 的測試、或用 `flutter build macos`／`flutter run -d macos` 建置之後，要執行一次 `tools/unregister-build-apps.sh`**（不刪檔案），否則 App 列表會多出一個跟「應用程式」裡那一份分不出來的「看板的鄉民」。「應用程式」裡的那一份是從 Release 複製過去的，重新建置後要再複製一次。出版由 Claude 做（見「權限與 hook」），但出版前使用者要先在實機上驗過。1.1.0 的兩個 Release 2026-11-29 由使用者發布（`check` 通過：下載得到、檢查碼相符，標籤指向建出安裝檔的那個 commit）。1.1.0 的正式版 2026-11-28 用 `tools/release.sh build` 建過，2026-11-29 修了鄉民端的一個問題（看板端說完結束原因就關連線時，原因被丟掉、鄉民端一直重連）後重建（成品在 `dist/`），看板端裝到手機上跑過 `recovery_real_board_test`（通過），配對碼也從電腦實際連過去試過沒帶、帶錯、帶對三種（結果都對）；鄉民端正式版的畫面（配對碼輸入框）還沒有人實際操作過。之後程式再改，`dist/` 裡的就是舊的，出版前要重跑 `build`。`+` 後面的數字每出一版都要加一，Android 靠它判斷新舊，不加的話新版蓋不過舊版（1.0.0 當時沒動）；`cam-board-core` 是內部套件，仍是 `0.1.0`。版本號由使用者決定，不要自己改。
- 看板端檢查鏡頭還有沒有畫面的時機有兩個：回到前景而且有人在看時、鄉民端要求重建視訊時（`BoardController._reviveCamera`）。拿不到畫面就關掉重開並把對焦套回去，所以相機服務出錯時，鄉民端發現畫面停住要求重建，鏡頭也會跟著重開。重建視訊時鏡頭重開不起來就結束那位鄉民端。這一段只有假鏡頭的測試，實機上沒辦法叫相機服務出錯，沒驗過。
- 視訊改走 TCP 的評估（2026-11-29 上午只評估；同一天下午使用者要求開分支實測，結果見下一條）。做得到，而且只要改鄉民端、不用改通訊協定：鄉民端在某一次重建視訊時，把自己的 UDP 路徑不送出去、看板端送來的 UDP 路徑不交給 WebRTC（`board_link.dart` 處理 `candidate` 的兩個地方），兩邊就只剩 TCP 的路徑可以配對。建議的規則是「60 秒內第二次要重建，就從那一次起這一次觀看都只走 TCP」：不能用「連續幾次重建失敗」當條件，因為那個問題的樣子是重建後通幾秒又斷，每次都算成功。代價是掉封包時 TCP 會整個頓住而不是花一下，而且這個做法只有在出問題的那個網路上才驗得了。
- **只走 TCP 實機比過，沒有比較穩，所以沒有改預設（2026-11-29，1.3.0）。** 鄉民端建置時可以用 `--dart-define=VIDEO_PATH=any|tcp|udp` 決定視訊留哪一種網路路徑，預設 `any`（兩種都留、WebRTC 優先走 UDP，跟以前一樣）；`tcp`、`udp` 只是查問題時做對照用的，不是給使用者的設定。規則在 core 的 `video_path.dart`，過濾在鄉民端 `board_link.dart`。在會出問題的那個 Wi-Fi 上、同一段時間交替各跑 120 秒：只走 TCP 三輪重建 4、0、1 次，原本的行為三輪 0、1、0 次，只走 UDP 一輪 1 次。停住的那幾秒三種模式長得一樣：手機照常送出（送出數一直增加、重送暴增），兩端確認對方還在的封包都收不到回應，幾秒後自己恢復或被重建救回來。所以那個網路是整段路徑暫時不通，不分 UDP 或 TCP；之前看到的「UDP 和 TCP 之間來回切」只是其中一種表現，換成 TCP 躲不掉。真的要改善得從網路本身下手，或接受現在「停住 5 秒就重建」的救法。只留一種路徑時還有兩件事要知道（都已處理，`any` 不受影響）：看板端給的 TCP 路徑只有本機迴路位址（127.0.0.1、::1），實際連上的是看板端主動連到鄉民端的那一條，所以本機迴路的路徑要濾掉，否則鄉民端一試就全部失敗；而且 WebRTC 會先宣告「失敗」再變成「連上」，還沒有過畫面時不能一看到失敗就結束。新增的紀錄以 `路徑` 開頭：每一條路徑是誰的、哪一種、留不留，以及 `路徑 …：現在走 自己 … ↔ 對方 …`（實際選用的那一條，換了才記），兩端都有。

## 版本

Flutter 固定在 3.47.9，由根目錄的 `.fvmrc` 鎖定。開發機是 Intel Mac，Flutter 已預告未來停止支援在 Intel Mac 上建置，所以升版前必須先確認新版仍然支援。因為這個限制而不能用最新版的套件，連同原因列在 `README.md`，新增這類套件時要更新那張表。

五個 `README.md` 照 zh-en-readme 的格式（中文在上、英文完整鏡射；meta 用骨架 A，其餘用骨架 B），只放專案報告和架設 SOP（使用者 2026-11-29 定的）。出新版、裝到手機這類日常操作不放 README，寫在這份檔案。開發機本身的資訊（是哪一種電腦、哪一支手機）不是「建置需要的工具」，不要寫。開發進度、查問題的經過、量到的數字、修正的步驟都不要寫進去；給之後的 session 看的寫在這份 CLAUDE.md。區域網路位址、裝置型號、序號這類只屬於這台開發機的資訊，兩個檔都不要寫（repo 是公開的），記在本機的記憶裡。

## 權限與 hook

權限規則在 `.claude/settings.json`。測試、靜態檢查、格式化不用詢問。推送和出版的規則見下面（2026-11-29 改過）。

Claude 每次用 Edit 或 Write 改完 `.dart` 檔，hook 會自動執行 `.claude/hooks/format-dart.sh`，用固定版本的 Dart 排版該檔案，所以不需要另外手動跑 `dart format`。用 Bash 指令改的檔案不會觸發這個 hook。

**2026-11-29 使用者決定：出版（推送、建立 Release、上傳安裝檔）之後由 Claude 來做，跟他其他專案一樣；1.1.0 這一次他自己做。** 所以 deny 裡拿掉了 `git push ...`、`git -C <資料夾> push ...`、`gh release upload`、`gh release create`。目前還擋著的：`gh release` 的刪除與修改、`gh repo` 的刪除與修改、`gh api` 帶 `-X`、`--method`、`-f`、`-F` 的寫法（會改東西的）、讀 `cam-board-client/android/key.properties`（簽章金鑰的密碼）。擋著的不要找別的寫法繞過。唯讀的 `gh api` 查詢可以用。可以推不代表隨時推：只在使用者說要出版、或明確要求推送時才做，而且出版照 `tools/release.sh build` 印出的順序：先推程式（Release 的標籤打在當時遠端的 main 上，發布後不能改，程式沒先推標籤會指到舊程式）→ 建立 Release 並上傳 → 改網站的 `config.js` → `check` 通過 → 網站最後推。GitHub 那邊的保護：`cam-board/cam-board-web` 的 main 有規則擋刪除和強制推送；`cam-board-client`、`cam-board-host` 的 Release 是不可變更的，發布之後檔案換不掉，傳錯了只能出下一版，所以上傳前要確認是 `dist/` 裡剛建好、驗過的那一份。
