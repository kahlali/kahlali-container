# 路線圖

[English](ROADMAP.md)

這份路線圖只表示方向，不承諾日期。優先順序只看一件事：能不能幫設備上的受管應用程式在崩潰或卡住時自動恢復運行。

## 現在：預覽版

- arm64 Linux 板子（[RUBIK Pi 3](https://www.rubikpi.ai/)、[Raspberry Pi 5](https://www.raspberrypi.com/products/raspberry-pi-5/)）的容器版，供展示與試用（見[主要限制](README.zh-TW.md#主要限制)）：唯讀主機檢查、第一組 admin 密碼只印一次；行為跟正式上線的設備一樣的 `-user` 映像。
- 受管應用程式的監督與自癒；可以開關的鎖定模式；從主控台上傳 APK；限制組（鎖定時或一律套用的一組設備限制）。
- 容器映像的手動更新與退回；選配的新版提示。
- 每個映像版本附 SBOM（SPDX 2.3），見 [SECURITY](SECURITY.zh-TW.md#軟體物料清單sbom)。
- 在設備本機檢測 AI 平台能力；容器裡只顯示偵測到哪些 AI 硬體。
- 移植包 Python 線：檢查器、範本、容器化打包、教學。
- 範例程式 Kahlali SDK Samples、SDK stub，以及 REST 用戶端範例。

## 下一步

- **板子上的原生 Android 版**（Kahlali 直接當板子的系統，不在容器裡）：規劃中。沒有日期，不是承諾。想在你自己的板子上用 Kahlali，請寫信到 **contact@kahlali.org**。
- 系統層的 **OS 原始碼**，不需私有檔案即可建置。建置電腦的需求：[從原始碼建置](docs/building-from-source.zh-TW.md)。
- **網頁主控台**獨立 repo，附完全在瀏覽器內執行的 demo。
- 移植包：Qt 與「網頁＋原生 daemon」範本。
- 主控台的受管應用程式時間軸（啟動、崩潰、卡住、被結束、放棄）。
- 板級檢查工具：開工前先告訴你一塊板子需要什麼。

## 之後

- 依 SBOM 追蹤並公布每一版的漏洞狀態。
- 有文件說明的板級包格式，讓其他人能自己移植新板子。

## 合作項目

已部署設備群與特定硬體需要的功能，透過合作提供：寫信到 **contact@kahlali.org**（見[合作](docs/details.zh-TW.md#合作)）。

- **螢幕輸出**：把應用程式的畫面顯示在接到板子的螢幕（HDMI、DisplayPort）上。容器版不支援：容器的螢幕是虛擬的、用軟體算圖，要從電腦用 scrcpy 看（見[已知限制](docs/details.zh-TW.md#已知限制)）。
- **AI 晶片加速**：在產品裡用 AI 晶片加速跑模型，只在直接裝在設備上的評估映像和整合版提供（和原廠驅動一起整合）。容器版不支援：應用程式的 AI 推論用 CPU，模型檢查只看模型結構（見[邊緣 AI](README.zh-TW.md#邊緣-ai)）。

## 不在計畫內

- 任何映像內建 Google Play／GMS。
- 消費性手機功能。
- 代管的管理 SaaS。
