# cam-board

把手機當成白板的鏡頭：手機（**看板端**，app 叫「鄉民看板」）架起來拍手寫紙，電腦（**鄉民端**，app 叫「看板的鄉民」）取得畫面後接投影機投出來。

兩端只需要在同一個區域網路內（包含手機熱點，熱點不需要有網路），不用架伺服器，也不用登入。

下載與使用說明：<https://cam-board.github.io/cam-board-web/>

## 組成

這是 meta repo，下面四個資料夾各自是獨立的 repo：

| 資料夾 | 內容 | 平台 |
| --- | --- | --- |
| `cam-board-core` | 兩端共用的純 Dart 邏輯：通訊協定、狀態規則、視窗大小計算 | 不限 |
| `cam-board-client` | 看板端 | Android |
| `cam-board-host` | 鄉民端 | macOS |
| `cam-board-web` | 網站：介紹、下載、安裝說明 | GitHub Pages |

兩個 app 用相對路徑（`../cam-board-core`）引用共用邏輯，所以要在這個 meta repo 裡建置，單獨 clone 一個 app 的 repo 建不起來。

```bash
git clone --recurse-submodules https://github.com/beethoreven/cam-board.git
```

## 開發環境

需要：[FVM](https://fvm.app)、Xcode（建鄉民端）、Android Studio（建看板端，Java 用它內附的）。

```bash
dart pub global activate fvm
```

```bash
fvm install
```

Flutter 的版本由根目錄的 `.fvmrc` 鎖定，三個資料夾共用。所有 `flutter`、`dart` 指令前面都加 `fvm`。

## 版本限制

Flutter 固定在 3.47.9。開發機是 Intel 晶片的 Mac，Flutter 已預告之後的版本會停止支援在 Intel Mac 上建置，**升版前要先確認新版還支援**。

因此不能用最新版的套件：

| 套件 | 目前版本 | 原因 |
| --- | --- | --- |
| `window_manager` | 0.6.0 | 0.7 以上要求 Flutter 3.50 |
| `nativeapi` | 0.5.10 | `window_manager` 0.6.0 的底層，版本要跟它一致 |

升 Flutter 時，把這張表裡的套件一起升到最新版。

`flutter_webrtc`（1.6.3）是最新版，但升級前要檢查：看板端的鏡頭控制（`cam-board-client/android/.../CameraControl.kt`）用到這個套件和 WebRTC 沒有公開的欄位。升級後要對照新版原始碼確認欄位名稱沒變，把 `cam-board-client/android/app/build.gradle.kts` 裡的 WebRTC SDK 版本改成套件用的那一版，再用實機試一次對焦、縮放、拍照。

## 測試

```bash
cd cam-board-core && fvm dart test
```

```bash
cd cam-board-client && fvm flutter analyze && fvm flutter test
```

```bash
cd cam-board-host && fvm flutter analyze && fvm flutter test
```

鄉民端另有在真的 macOS 程式裡跑的測試，以及連到實機的測試，放在 `cam-board-host/integration_test/`，每個檔案開頭寫了用法。

## 執行

鄉民端：

```bash
cd cam-board-host && fvm flutter run -d macos
```

看板端（Android 實機接上 USB、開啟 USB 偵錯）：

```bash
cd cam-board-client && fvm flutter run
```

## 建置正式版

```bash
tools/release.sh build
```

建置兩端的正式版，放進 `dist/`，並印出檢查碼和出版的步驟。看板端要用自己的金鑰簽章時，照 `cam-board-client/android/key.properties.example` 建立 `key.properties`；沒有的話會用開發用的金鑰。
