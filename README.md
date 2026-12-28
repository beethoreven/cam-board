# cam-board

## 中文

cam-board 把手機當成白板的鏡頭：手機（看板端，app 叫「鄉民看板」）架起來拍手寫的紙，電腦（鄉民端，app 叫「看板的鄉民」）取得畫面後接投影機投出來。兩端只需要在同一個區域網路內（包含手機熱點，熱點不需要有網路），不用伺服器，也不用登入。

這個 repo 是 meta-repo，用 submodule 掛了下面五個子系統，本身不部署。各子系統的設計與細節見它們自己的 README。下載與使用說明在 <https://cam-board.github.io/cam-board-web/>。

### 子系統

| 子系統 | Repo | 部署/產出 |
|---|---|---|
| `cam-board-core` | <https://github.com/beethoreven/cam-board-core> | 兩端共用的純 Dart 套件，不單獨部署 |
| `cam-board-client` | <https://github.com/beethoreven/cam-board-client> | 看板端，Android 安裝檔（APK） |
| `cam-board-host` | <https://github.com/beethoreven/cam-board-host> | 鄉民端，macOS 與 Windows app |
| `cam-board-web` | <https://github.com/cam-board/cam-board-web> | 網站，GitHub Pages |
| `cam-board-playwright` | <https://github.com/beethoreven/cam-board-playwright> | 網站的端對端測試，不部署，只在本機執行 |

### 使用方式

**第一次拿到全部程式碼：**
```bash
git clone --recurse-submodules https://github.com/beethoreven/cam-board.git
```

**已經 clone 過，只是要把子模組抓齊：**
```bash
git submodule update --init --recursive
```

**更新某個子模組到它自己 repo 的最新版本：**
```bash
cd cam-board-core
git pull origin main
cd ..
git add cam-board-core
git commit -m "Update cam-board-core submodule pointer"
```

最後的 `git add` 和 `git commit` 不能省：meta-repo 記的是每個子模組停在哪一個 commit，這個指向沒更新，別人 clone 下來拿到的還是舊版本。

### 上線 SOP

兩個 app 用相對路徑（`../cam-board-core`）引用共用套件，所以**要在這個 meta-repo 裡建置**，單獨 clone 一個 app 的 repo 建不起來。建置的步驟因此放在這裡。

**1. 安裝工具**

- [FVM](https://fvm.app)：管理 Flutter 版本的工具，讓每個人用到同一版。
- Xcode：建置鄉民端的 Mac 版。
- Visual Studio 的「使用 C++ 的桌面開發」和 [Inno Setup](https://jrsoftware.org/isinfo.php) 6：在 Windows 上建置鄉民端的 Windows 版和它的安裝檔。Windows 要先開啟「開發人員模式」。
- Android Studio：建置看板端，Java 用它內附的。

```bash
dart pub global activate fvm
```

**2. 安裝專案固定的 Flutter 版本**

版本寫在根目錄的 `.fvmrc`，三個 Dart／Flutter 子系統共用。

```bash
fvm install
```

之後所有 `flutter`、`dart` 指令前面都加 `fvm`。

**3. 跑測試**

```bash
cd cam-board-core && fvm dart test
```

```bash
cd cam-board-client && fvm flutter analyze && fvm flutter test
```

```bash
cd cam-board-host && fvm flutter analyze && fvm flutter test
```

**4. 建置正式版**

一個平台一支腳本，成品都放在 `dist/`，同時印出檔案的 SHA-256：

| 平台 | 指令 | 在哪裡跑 | 成品 |
|---|---|---|---|
| 看板端 Android | `tools/release-android.sh build` | Mac 或 Windows | APK |
| 鄉民端 Mac | `tools/release-mac.sh build` | Mac | dmg |
| 鄉民端 Windows | `tools/release-windows.sh build` | Windows（Git Bash） | 安裝檔 |

`tools/release.sh build` 會把這台電腦建得出來的平台一次建完：在 Mac 上是 Android 和 Mac（兩個 app 的版本號要一樣），在 Windows 上是 Windows。

```bash
tools/release.sh build
```

看板端要用自己的金鑰簽章時，先照 `cam-board-client/android/key.properties.example` 建立 `key.properties`；沒有這個檔時正式版會建置失敗；只是要在自己的手機上試，加上 `-P allowDebugSigning=true` 改用開發用的金鑰，不能拿去發佈。

**5. 版本限制**

Flutter 固定在 3.47.9。這個專案要能在 Intel 晶片的 Mac 上建置，而 Flutter 已預告之後的版本會停止支援，升版前要先確認新版還支援。因此下面的套件不是最新版，升 Flutter 時要一起升：

| 套件 | 目前版本 | 原因 |
|---|---|---|
| `window_manager` | 0.6.0 | 0.7 以上要求 Flutter 3.50 |
| `nativeapi` | 0.5.10 | `window_manager` 0.6.0 的底層，版本要跟它一致 |

---

## English

cam-board turns a phone into a whiteboard camera: the phone (the board side, app name "鄉民看板") is propped up to film handwritten paper, and a computer (the viewer side, app name "看板的鄉民") receives the picture and projects it. The two only need to be on the same local network (a phone hotspot works, and it does not need internet access). There is no server and no sign-in.

This is a meta-repo that mounts the five subsystems below as submodules and is not deployed itself. For design and details see each subsystem's own README. Downloads and user instructions are at <https://cam-board.github.io/cam-board-web/>.

### Subsystems

| Subsystem | Repo | Deployment/Output |
|---|---|---|
| `cam-board-core` | <https://github.com/beethoreven/cam-board-core> | Pure Dart package shared by both sides; not deployed on its own |
| `cam-board-client` | <https://github.com/beethoreven/cam-board-client> | Board side, Android installer (APK) |
| `cam-board-host` | <https://github.com/beethoreven/cam-board-host> | Viewer side, macOS and Windows app |
| `cam-board-web` | <https://github.com/cam-board/cam-board-web> | Website, GitHub Pages |
| `cam-board-playwright` | <https://github.com/beethoreven/cam-board-playwright> | End-to-end tests for the website; not deployed, run locally only |

### Usage

**Getting all the code for the first time:**
```bash
git clone --recurse-submodules https://github.com/beethoreven/cam-board.git
```

**Already cloned and only need the submodules:**
```bash
git submodule update --init --recursive
```

**Updating one submodule to the latest version of its own repo:**
```bash
cd cam-board-core
git pull origin main
cd ..
git add cam-board-core
git commit -m "Update cam-board-core submodule pointer"
```

The final `git add` and `git commit` cannot be skipped: the meta-repo records which commit each submodule is at, and if that pointer is not updated, anyone who clones still gets the old version.

### Setup Guide

Both apps reference the shared package by a relative path (`../cam-board-core`), so they **must be built inside this meta-repo**; cloning one app's repo alone will not build. That is why the build steps live here.

**1. Install the tools**

- [FVM](https://fvm.app): a Flutter version manager, so everyone uses the same version.
- Xcode: builds the macOS version of the viewer side.
- Visual Studio's "Desktop development with C++" and [Inno Setup](https://jrsoftware.org/isinfo.php) 6: build the Windows version of the viewer side and its installer, on Windows. Turn on Windows "Developer Mode" first.
- Android Studio: builds the board side; use the Java bundled with it.

```bash
dart pub global activate fvm
```

**2. Install the Flutter version the project pins**

The version is in `.fvmrc` at the root and is shared by the three Dart/Flutter subsystems.

```bash
fvm install
```

From then on, prefix every `flutter` and `dart` command with `fvm`.

**3. Run the tests**

```bash
cd cam-board-core && fvm dart test
```

```bash
cd cam-board-client && fvm flutter analyze && fvm flutter test
```

```bash
cd cam-board-host && fvm flutter analyze && fvm flutter test
```

**4. Build the release versions**

There is one script per platform; every output goes to `dist/`, and the file's SHA-256 is printed:

| Platform | Command | Where to run it | Output |
|---|---|---|---|
| Board side, Android | `tools/release-android.sh build` | Mac or Windows | APK |
| Viewer side, Mac | `tools/release-mac.sh build` | Mac | dmg |
| Viewer side, Windows | `tools/release-windows.sh build` | Windows (Git Bash) | installer |

`tools/release.sh build` builds every platform this computer can build in one go: Android and Mac on a Mac (the two apps must have the same version), Windows on Windows.

```bash
tools/release.sh build
```

 To sign the board side with your own key, first create `key.properties` following `cam-board-client/android/key.properties.example`; without that file a release build fails. To try a release build on your own phone only, add `-P allowDebugSigning=true` to sign with the debug key instead; do not publish such a build.

**5. Version constraints**

Flutter is pinned to 3.47.9. The project must stay buildable on Intel Macs, and Flutter has announced that later versions will drop that support, so check before upgrading. For that reason the packages below are not the latest, and should be upgraded together with Flutter:

| Package | Current version | Reason |
|---|---|---|
| `window_manager` | 0.6.0 | 0.7 and later require Flutter 3.50 |
| `nativeapi` | 0.5.10 | Underlying layer of `window_manager` 0.6.0; the versions must match |
