# 在手機上試

[English](try-on-phone.md)

Kahlali 本身不在手機上跑。在一般 Android 手機上能試的，是 **Kahlali SDK Samples** 這支應用程式，也就是 Kahlali 映像裡內建的那支。它在手機上會用**模擬模式**執行。手上還沒有板子時，你可以先用這種方式寫、試自己的應用程式，之後再把同一支 APK 裝到 Kahlali 上。

目前沒有提供把整套 Kahlali 系統裝到手機上。

## 需要準備

每一項都附安裝指令。已經裝好的工具，可以跳過那一行。「版本」欄寫「實測」的，是我們用的版本，不是最低要求。

### 手機要有

- Android 13（API 33）以上，或 Android 模擬器。
- 實體手機：在開發人員選項裡打開 USB 偵錯，adb 才能安裝應用程式（[做法](https://developer.android.com/studio/debug/dev-options)）。

### 你的電腦要有（開發用的電腦）

| 軟體 | 怎麼裝 | 版本 |
|---|---|---|
| git | Ubuntu：`sudo apt install git`。macOS：`xcode-select --install` | — |
| JDK | Android Studio 內附一份。沒裝 Android Studio 的話：Ubuntu `sudo apt install openjdk-17-jdk`，macOS `brew install openjdk@17` | 17 以上。我們用 JDK 25 建置 |
| Android SDK 元件 | Android Studio 的 SDK Manager，或 `sdkmanager` 指令（在下面） | Platform 36、NDK 28.2.13676358（建置指定要這一版）、CMake 3.22.1（我們用這一版建置）、build-tools、Platform-Tools。裝好約 3.4 GB |
| 告訴 Gradle SDK 在哪 | macOS 用 `export ANDROID_HOME=$HOME/Library/Android/sdk`，Linux 用 `export ANDROID_HOME=$HOME/Android/Sdk`（Android Studio 預設的資料夾）；或在 `local.properties` 寫 `sdk.dir=…` | — |
| adb | 在上面的 Platform-Tools 裡。確認：`adb version` | 實測：37.0.0 |

不用 Android Studio 的話，到 [Android Studio 下載頁](https://developer.android.com/studio#command-line-tools-only)下載你系統的「Command line tools only」，放到 SDK 要放的地方，再裝這些元件：

```sh
export ANDROID_HOME=$HOME/Library/Android/sdk    # Linux: $HOME/Android/Sdk
mkdir -p "$ANDROID_HOME/cmdline-tools"
unzip commandlinetools-*.zip -d "$ANDROID_HOME/cmdline-tools"
mv "$ANDROID_HOME/cmdline-tools/cmdline-tools" "$ANDROID_HOME/cmdline-tools/latest"
"$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$ANDROID_HOME" \
  "platforms;android-36" "build-tools;36.0.0" "ndk;28.2.13676358" "cmake;3.22.1" "platform-tools"
```

執行前，請先讀 [Android SDK 條款](https://developer.android.com/studio/terms)。現行的命令列工具（2026 年 12 月確認，24.0 版）裡，`sdkmanager` 會把工作交給較新的 [Android CLI](https://d.android.com/tools/agents/android-cli)。它會印出條款的連結，然後直接安裝，不會要你按同意，所以不用再跑 `sdkmanager --licenses`。它也會在 `~/.android` 底下多放約 260 MB，而且預設會收集使用資料。要關掉的話，執行前在 `~/.androidrc` 放一行 `--no-metrics`（我們用 24.0 版確認過；細節見 Android CLI 的頁面）：`echo --no-metrics >> ~/.androidrc`

第一次建置也要能連網：Gradle、Google Maven、Maven Central 和模型。完整清單和磁碟、記憶體需求，見範例程式的[開發機](https://github.com/kahlali/kahlali-sample/blob/main/docs/details.zh-TW.md#開發機)。

這一頁我們是在 Android 模擬器（Android 17）上確認的，日期是 2026-12-12。這一版沒有在實體手機上重做一次。

## 建置與安裝

先取得原始碼：

```sh
git clone https://github.com/kahlali/kahlali-sample.git
cd kahlali-sample
```

再照 kahlali-sample README 的[建置與安裝](https://github.com/kahlali/kahlali-sample/blob/main/README.zh-TW.md#建置與安裝)建置應用程式並裝到手機上：在這個資料夾裡跑 `./gradlew :app:assembleDebug`，再用 `adb install` 安裝 APK。第一次建置會下載模型，大約 4.4 MB。

這支應用程式在手機上叫 **Kahlali SDK Samples**，套件名稱是 `com.coreedgelab.cel.sample.dev`。

## 會看到什麼

最上面會顯示 **Kahlali platform: simulated**（Kahlali 平台：模擬）。首頁每一列都有一個燈號：**實機**表示在這支手機上真的在跑，**模擬**表示用同一個介面給的假資料，**不支援**表示手機沒有它需要的東西。自我修復那一列顯示**一般 Android**：頁面可以用，但它要示範的事需要 Kahlali，所以在手機上看到的是標準 Android 的行為。

主要的幾列：

| 列 | 在手機上 | 原因 |
|---|---|---|
| 自我修復 | 列上和卡片上都顯示**一般 Android**（Stock Android）；按鈕可以按 | 手機上沒有東西在監看你的應用程式。這頁的結束紀錄來自標準 Android API，所以是真的。 |
| 相機＋AI 偵測 | 有相機就是**實機**；沒有相機就是**不支援** | Camera2 和 LiteRT 都是標準 Android。挑到的後端（GPU 或 CPU）可能跟 Kahlali 上不同。 |
| AI 加速器選擇 | **實機** | 它在這支手機上實際量各個後端。 |
| 網路狀態與事件 | **模擬** | 數值是假的，IP 位址來自文件保留的網段。 |
| 定位 | **模擬** | 一樣是假的數值。 |
| 應用程式結束原因 | **實機** | 標準 Android API。Kahlali 把應用程式帶回來時附上的重啟原因，在手機上不會出現。 |
| 版本與能力檢查 | **模擬** | 沒有 Kahlali 的介面可以檢查。 |

模擬的數值是假的，不要拿來判斷 Kahlali 的行為。

**按「故意崩潰」之後會怎樣。** 在手機上，應用程式沒有人監督。我們在模擬器上試的時候，在自我修復頁按「故意崩潰」之後，Android 把應用程式重新打開，回到它的首頁：崩潰的是從首頁打開的那一頁，Android 退回前一頁。Android 有時會自己重新打開應用程式，但沒有保證。這不是監督。應用程式用別的方式結束時，Android 不保證會把它帶回來。應用程式沒有回應（ANR）時，Android 會跳出自己的對話框，等人來處理（[Android 對 ANR 的說明](https://developer.android.com/topic/performance/vitals/anr)，英文）。

## 手機上沒有的

這些是 Kahlali 系統帶來的，不在應用程式裡：

- **監督。** 在 Kahlali 上，受管應用程式崩潰或 ANR 之後會被重新啟動，不跳對話框。鎖定時，它因為其他非預期的原因結束，也會被重新啟動。
- **一個開關的鎖定模式。** lock task 和設備限制是標準 Android 本來就有的，但要用你自己的 Device Owner 應用程式才能用。Kahlali 已經把它們一起設好，鎖定時主畫面換成唯讀主控台。
- **網頁主控台和本機 REST API**，以及殺程序紀錄和操作紀錄。
- 網路和定位那兩列背後的**平台介面**（`ICelNetwork`、`ICelLocation`），例如連線自癒的狀態。

## 接下來

- 要看這些功能實際的樣子，請在電腦或板子上跑 Kahlali：[入門](get-started.zh-TW.md)。
- 板子上的原生 Android 版規劃中，沒有日期。想在你自己的板子上用 Kahlali，請寫信到 **contact@kahlali.org**。
- 程式怎麼分辨真實還是模擬、降級怎麼寫：[在一般 Android 手機上開發](https://github.com/kahlali/kahlali-sample/blob/main/docs/details.zh-TW.md#在一般-android-手機上開發)。

Android 是 Google LLC 的商標。見 [TRADEMARK.zh-TW.md](../TRADEMARK.zh-TW.md)。
