# Kahlali 入門

Kahlali 基於 Android™ 開放原始碼專案（AOSP），專為單一用途、無人值守的設備設計。它監督你的應用程式：崩潰或卡住時自動重新啟動，也可以把設備鎖定在這支應用程式上。

試用有兩種方式：在自己的電腦上，或在板子上。可以只選一種。兩種都是評估用。要用在產品上，最後要在板子上評估。這是預覽版，還沒有做正式部署需要的安全強化（[安全須知](details.zh-TW.md#安全須知)）。

不管哪一種，都是在電腦上用 scrcpy 看設備的畫面。scrcpy 是把 Android 畫面顯示在電腦視窗裡的工具。接在主機上的螢幕（HDMI、DisplayPort）不會有畫面。主機就是跑容器的那台機器。

在主控台做完設定精靈，設備就會顯示全螢幕的展示頁，上面有一顆橘色測試圓鈕，馬上可以看 Kahlali 把網頁拉回來。之後再換成你自己的網頁或應用程式（[鎖定之後的畫面](../README.zh-TW.md#鎖定之後的畫面)）。

## 在電腦上試用

在電腦上得到的是**試用和開發環境**。你可以看主控台、裝你的應用程式，試試監督和鎖定模式。電腦不是我們支援的設備平台，x86 板子也不是。

| 你的電腦 | 教學 |
|---|---|
| x86_64 PC，Ubuntu 24.04 | [在 PC 上試用 Kahlali](try-on-pc.zh-TW.md) |
| Apple silicon 的 Mac，用 colima | [在 Mac 上試用 Kahlali](try-on-mac.zh-TW.md) |

Windows 和其他 Linux 發行版我們沒測過，Intel Mac 不支援。各教學開頭的「需要準備」列出要裝的東西和安裝指令。

## 在板子上跑

在板子上，是用實際做設備的那類硬體來評估 Kahlali。我們驗證過的板子是 [RUBIK Pi 3](https://www.rubikpi.ai/) 和 [Raspberry Pi 5](https://www.raspberrypi.com/products/raspberry-pi-5/)。板子上的 Kahlali 是展示與試用（見[主要限制](../README.zh-TW.md#主要限制)）。哪些驗過，見[平台](details.zh-TW.md#平台)。要用在產品上，或在現場正式營運，請先寫信給我們：[合作](details.zh-TW.md#合作)。

| 板子 | 教學 |
|---|---|
| RUBIK Pi 3，官方 Ubuntu 24.04 映像（arm64） | [在 RUBIK Pi 3 上試用 Kahlali](try-on-rubik.zh-TW.md)（內容同[快速開始](details.zh-TW.md#快速開始)） |
| Raspberry Pi 5，Raspberry Pi OS（arm64，16 KB 頁） | [在 Raspberry Pi 5 上試用 Kahlali](try-on-pi5.zh-TW.md) |
| 其他有 Docker 的 arm64 Linux 板子（沒有驗證過） | 一樣照[快速開始](details.zh-TW.md#快速開始)。可能不同的地方見[其他 arm64 Linux 主機](running.zh-TW.md#其他-arm64-linux-主機) |

## 在手機上

Kahlali 本身不在手機上跑。在一般 Android 手機上可以試範例程式。手機上沒有 Kahlali 平台，範例程式會改用模擬資料：[在手機上試](try-on-phone.zh-TW.md)。

## 其他

你在替設備商或代理商評估 Kahlali 嗎？[短試用](quick-trial.zh-TW.md)說明要看什麼、寫信給誰。

所有 `docker run` 選項、adb 金鑰和密碼重設，見 [docs/running.zh-TW.md](running.zh-TW.md)。
