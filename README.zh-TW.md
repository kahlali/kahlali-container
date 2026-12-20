<p align="center"><img src="docs/assets/kahlali-logo.svg" width="120" alt="Kahlali"></p>

# Kahlali

[English](README.md)

Kahlali 基於 Android™ 開放原始碼專案（AOSP），專為單一用途、無人值守的設備設計。應用程式崩潰或卡住時，Kahlali 會自動把它恢復運行；它也內建網頁主控台，並列出這台設備在 AI 上有什麼硬體可用。

> 這是用 Docker 執行的容器試用預覽版，可以免費評估，但不能直接商用；有商用客製需求，請[聯絡我們](docs/details.zh-TW.md#合作)。它在板子上（[RUBIK Pi 3](https://www.rubikpi.ai/) 或 [Raspberry Pi 5](https://www.raspberrypi.com/products/raspberry-pi-5/)）跑，也可以在 x86_64 Linux 電腦或 Mac 上試用。映像不是開源的，也不能接實體螢幕。見[主要限制](#主要限制)。

### 應用程式停了會自動恢復運行

Android 原本是為旁邊有人的設備設計的：你的應用程式崩潰或被系統結束後，不保證會自己再開起來；沒有再開起來的話，要有人手動打開。你也許會自己寫一支看門狗，監看應用程式有沒有在執行，但它也是一般應用程式，一樣可能被 Android 結束；Kahlali 把看門狗做進系統裡，它停了也會由系統重新啟動（[差在哪](docs/details.zh-TW.md#跟自己寫的-device-owner-差在哪)）。

應用程式崩潰或沒有回應（ANR）時，不管設備有沒有鎖定，Kahlali 都會重新啟動它。畫面上（前景）的應用程式被系統結束（例如為了騰出記憶體），或因為其他非預期的原因結束時，預設只有在鎖定時才會重新啟動。沒鎖定時，設備當一般 Android 用，Kahlali 把這類結束當成暫停：不拉回，等應用程式下次被打開再繼續監督。要改成跟鎖定時一樣，見[預設值](docs/defaults.zh-TW.md#解除模式安裝與紀錄)。受管應用程式宣告的 Android 執行期權限，Kahlali 會直接授予，現場不用有人去按「允許」（Device Owner 本來就能這樣做；Device Owner 是 Android 裡能全權管理整台設備的角色）。

你可以管好幾支應用程式，同一時間一支在前景，預設是受管清單（**應用 › 受管應用程式**）上的第一支（[怎麼改](docs/details.zh-TW.md#鎖定模式)）。其他受管應用程式在背景執行，一樣受到監督，規則跟前景那支不同：崩潰、ANR，或為了騰出記憶體被系統結束時，都會重新啟動，有沒有鎖定都一樣，因為背景程式沒有畫面，不會有人去把它打開。背景的應用程式重新啟動時，不會跑到前景。

也可以把設備鎖定在這些應用程式上：鎖定後，現場的人切不到其他應用程式，在受管應用程式之間也切不過去，Android 設定也打不開（只有你的應用程式自己開另一支時才會切過去，按返回就回來），要解除鎖定，必須用本機的 admin 帳號登入。

![左：一般 Android，應用程式崩潰或被系統結束後不一定會回來；沒回來就要有人去點。自己寫的看門狗也可能被結束。右：Kahlali，系統裡的監督程式自動重新啟動應用程式；鎖定時切不到其他應用程式，按 Home 只會打開唯讀主控台。](docs/images/how-it-works.zh.svg)

### 內建網頁主控台

在電腦的瀏覽器打開主控台，就能看設備狀態、管理設備，不用打 adb 指令（adb 是 Android 的命令列工具）。**總覽**一頁看得到網路、記憶體、儲存空間、CPU 和受管應用程式的狀態。在**應用 › 受管應用程式**上傳 APK、選要交給 Kahlali 管理的應用程式，在**應用 › 鎖定與現場存取**鎖定和解除（還沒鎖定時，**應用 › 受管應用程式**頁上也有**切到鎖定**按鈕）。**維運工具 › 殺程序紀錄**記下系統結束的每個應用程式、原因和當時的記憶體狀態；**維運工具 › 操作紀錄**記下誰改了什麼。

![主控台總覽頁：網路、溫度、記憶體、儲存空間、受管應用程式（Kahlali 瀏覽器）、運行時間、CPU、系統負載各一格](docs/images/console-overview.zh.png)

*x86_64 Linux PC 上的試用容器，照[在 PC 上試用](docs/try-on-pc.zh-TW.md)的設定（容器分到 4 顆 CPU、3 GB 記憶體），2026-12-12 公開前的測試版。受管應用程式是預設的 Kahlali 瀏覽器。儲存空間那格算的是主機的磁碟。*

### 邊緣 AI

主控台的 **AI › 平台能力** 顯示這台設備有哪些 AI 硬體：NPU（專門跑 AI 模型的晶片）、GPU、CPU。在社群版裡，它只顯示偵測到什麼。主控台的模型檢查只看模型結構，不實際跑模型。範例程式（映像裡附的，在主控台按一下才會裝上）可以接 USB 相機即時偵測物件。

**在產品裡用 AI 晶片加速跑模型，只在直接裝在設備上的評估映像和整合版提供（和原廠驅動一起整合）；社群版（容器）只檢查模型結構，應用程式的 AI 推論用 CPU。** 板子的 GPU 也不用來推論。範例程式同樣用 CPU：在 Raspberry Pi 5 上、容器分到 2 顆 CPU 時，每張畫面的中位數（p50）約 23 毫秒（EfficientDet-Lite0，uint8 輸入 320×320；USB 相機 640×480；只算模型推論；[怎麼量的](docs/details.zh-TW.md#容器裡實測的速度)）。這是 CPU 的數字，不是加速器的。想詢問評估映像或整合版，見[合作](docs/details.zh-TW.md#合作)。

![Raspberry Pi 5 上的範例程式：USB 相機即時偵測（英文介面），框出 book 0.46，數到 1 本書](docs/images/camera-detect.png)

畫面角落的 FPS 是整個流程每秒顯示幾張畫面，包括等相機、縮放、推論和畫框，所以比只看推論時間換算出來的少很多。

## 鎖定之後的畫面

設定精靈在電腦瀏覽器打開的主控台裡做（[快速開始第 4 步](docs/details.zh-TW.md#快速開始)）。做完，Kahlali 就把設備鎖定在全螢幕網頁上。容器沒有實體螢幕，設備的畫面要在電腦上用 scrcpy（把 Android 畫面顯示在電腦視窗裡的工具）看。內建的 Kahlali 瀏覽器開著映像附的展示頁（就是瀏覽器裡的一頁網頁），不用連網：上面有大字時鐘、一段說明，還有一個計時，算這一頁已經開了多久。設備橫放或直放，頁面都會自己重新排版。螢幕邊上有一顆橘色測試圓鈕，你可以自己讓瀏覽器出狀況，看 Kahlali 把它拉回來。網頁內容本身出錯是另一回事，見[換成自己的網頁](#換成自己的網頁)。

以下錄影是 2026-12-12、12-13 在 x86_64 Linux PC 上的試用容器錄的，用的是 Kahlali 公開前的測試版，設備語言設成繁體中文。畫面是用 Android 內建的螢幕錄影，從容器的虛擬螢幕錄下來的，字幕是我們加的。秒數是一次實測的結果。

**結束程序，網頁會自己回來。** 點橘色圓鈕打開選單，選「結束程序」。畫面會先閃過 Kahlali 的鎖定畫面，約 1.5 秒後網頁回來，計時從 0 開始。連續結束的話，等待會一次比一次長：3 秒、6 秒，[每次加倍](docs/defaults.zh-TW.md#重啟退避與冷卻)，免得一直重啟。網頁正常跑約 1 分鐘後，又回到 1.5 秒。

![鎖定中的展示頁：點橘色測試圓鈕打開選單，選「結束程序」後先出現 Kahlali 的鎖定畫面，約 1.5 秒網頁回來](docs/images/1-end-process-zh.gif)

**讓它卡住，網頁也會回來。** 選「讓它卡住」，整個網頁就停住，影片也一樣。這時再點一下網頁：Android 是靠這一下發現的，點了沒反應，約 5 秒後就判定應用程式沒有回應（ANR）。Kahlali 在那一刻結束它，不跳出 Android 的對話框，也不等 Android 寫完沒有回應的紀錄，再照平常的等待時間（第一次 1.5 秒）把網頁拉回來，回來的就是卡住的那一頁。

花多久：在 RUBIK Pi 3 上，從點畫面到網頁回來約 7.7 秒，大部分是 Android 那約 5 秒的判定。圓鈕上的秒數只算 Kahlali 負責的那一段：從 Android 判定沒有回應，到網頁回到畫面上，等待時間也算在內。我們量到 RUBIK Pi 3 是 1.7 秒，x86_64 PC 是 1.6 秒。主控台**應用 › 受管應用程式 › 最近的自動拉回**記的也是這個數字。

沒人點畫面的話，這個測試 60 秒後會自己解除卡住，網頁繼續跑；這不是 Kahlali 把它救回來的。

![選「讓它卡住」再點一下網頁，Android 判定沒有回應，Kahlali 把網頁拉回來，沒有對話框](docs/images/2-unresponsive-zh.gif)

選單裡還有「鎖定」或「解除鎖定」（依目前狀態顯示其中一個），以及「收起」。按「解除鎖定」要先用本機帳號登入：admin 帳號（快速開始裡登入主控台的那個）可以解除鎖定，其他有權限的帳號只能進入維護模式。維護模式是給現場技師用的暫時狀態：受管應用程式會停下來，設備畫面改成主控台；按頁首的「維護中 · 結束維護」，設備就重新鎖定，網頁也回來（[細節](docs/details.zh-TW.md#鎖定模式)）。這一版預設打開測試圓鈕，admin 可以在主控台的**應用 › 受管應用程式**，把**自癒測試**卡上的**測試圓鈕**開關關掉（自癒指的是應用程式出狀況後，Kahlali 自動把它帶回來）。

**按返回或 Home，都切不到其他應用程式。** 按返回，畫面停在這一頁。按 Home 只會打開唯讀主控台，只能看設備狀態、不能改設定；在那裡再按返回，就回到網頁。鎖定時導覽列沒有「最近使用」鍵。

![鎖定時按返回，畫面停在展示頁；按 Home 打開唯讀主控台，再按返回回到展示頁](docs/images/3-cannot-leave-zh.gif)

### 換成自己的網頁

在主控台到**應用 › 受管應用程式**，在**網頁（全螢幕）**卡的**網址**欄填網址，按**儲存網址**。設備會馬上換成這個網址，一樣是全螢幕、鎖定：沒有網址列、分頁和選單，網頁裡的連結也開不了別的應用程式。崩潰或沒回應被拉回時，瀏覽器會打開當時顯示的那一頁。拉回後不到 1 分鐘又停了，下一次就改開你設的網址，免得一直回到可能就是出問題的那一頁。想每次都開你設的網址，在同一張卡取消勾選「被拉回時回到最後看的那一頁」。Kahlali 盯的是瀏覽器這支應用程式：它崩潰、沒回應或被系統結束，才會拉回。網頁本身出問題，例如伺服器回錯誤、連不上，或頁面裡的程式卡住，Kahlali 看不出來，網頁也不會自己重新載入。只能用 `http://` 或 `https://` 開頭的網址。要換回展示頁，把網址欄清空，再按**儲存網址**。下面錄影用的是我們自己做的簡單測試頁。

![設備從展示頁換成在主控台設定網址的測試頁，全程維持全螢幕](docs/images/4-own-address-zh.gif)

![主控台的「網頁（全螢幕）」卡，顯示的網頁是測試頁的網址](docs/images/web-page-card.zh.png)

*圖上的網址是我們錄影用的測試頁，`127.0.0.1` 指的是設備自己。你填的網址，設備要連得到才會顯示。*

### 改用範例程式或自己的應用程式

- **範例程式。** 同一頁的**範例程式**卡有**改用範例程式（取代網頁）**，按下去再按**確定**。設備維持鎖定，畫面換成範例程式。要換回網頁，在**網頁（全螢幕）**卡按**改用網頁（取代範例程式）**。
- **自己的 APK。** 在**應用 › 受管應用程式**上傳，勾選「裝好後設為受管應用程式並鎖定」，做法見[快速開始第 5 步](docs/details.zh-TW.md#快速開始)。你的應用程式會取代網頁，設備維持鎖定。之後要換回網頁，先在受管清單裡你的應用程式那一列按**移出受管**：它的畫面會關掉（應用程式本身留在設備上），設備維持鎖定，畫面先換成 Kahlali 的歡迎畫面。再按**改用網頁**，網頁就回來。

### 轉螢幕方向

**硬體 › 顯示與輸入**的**顯示**卡有**畫面方向**，可以選 0°、90°、180° 或 270°。容器的螢幕預設是橫的（1280×720），選 90° 或 270° 就變成直向。按了馬上生效，設備重新開機後也會保留，展示頁會跟著換成直向或橫向的版面。按**改回預設**，就取消你在這裡選的方向。

## 什麼情況不適合

- **設備要交給別的 MDM 或 Device Owner 管理。** MDM 是從遠端集中管理設備的服務。Device Owner 是 Android 裡能全權管理整台設備的角色。一台設備只能有一個 Device Owner，在 Kahlali 上這個角色由 Kahlali 自己擔任，所以不能再交給別的 MDM。一定要用的話，請先寫信給我們。
- **應用程式自己寫了看門狗，或會自己重新啟動。** 這會跟 Kahlali 的監督互相干擾，評估前請先關掉。
- **產品需要接在設備上的螢幕。** 這一版不會輸出到實體螢幕；要用在你的板子上，請先寫信給我們。
- **應用程式需要 Google 服務（GMS）。** Kahlali 沒有 GMS，以後也不會加。請改用預載 Google 服務、通過 Google 認證的設備。

每一點的細節見[詳細說明](docs/details.zh-TW.md#什麼情況不適合)。

## 怎麼開始試

可以在板子上試，也可以在電腦上試。手機上只能試範例程式，見[在手機上試](docs/try-on-phone.zh-TW.md)。

| 平台 | 適合 | 我們驗過什麼 | 限制 |
|---|---|---|---|
| RUBIK Pi 3，官方 Ubuntu 24.04 映像 | 在板子上評估 | 從全新安裝走完[快速開始](docs/details.zh-TW.md#快速開始)每一步（公開前的測試版，2026-12-04）。從頭到尾照做的步驟：[在 RUBIK Pi 3 上試用](docs/try-on-rubik.zh-TW.md) | 展示與試用。主機檢查結果 `1`（少部分功能，見下方） |
| Raspberry Pi 5，Raspberry Pi OS（Debian 13） | 在板子上評估 | 走完[在 Raspberry Pi 5 上試用](docs/try-on-pi5.zh-TW.md)每一步，含 USB 相機（公開前的測試版，2026-12-12）。作業系統和 Docker 是本來就裝好的 | 展示與試用。16 KB 記憶體分頁。主機檢查結果 `1`（少部分功能，見下方） |
| x86_64 PC，Ubuntu 24.04 | 在電腦上試用、開發 | 走完[在 PC 上試用](docs/try-on-pc.zh-TW.md)每一步（2026-11-21，更早的測試版） | 只供試用。沒有 ARM 轉譯 |
| Apple silicon 的 Mac，colima | 在電腦上試用、開發 | [在 Mac 上試用](docs/try-on-mac.zh-TW.md)。2026-12-21 從全新的 colima VM 照著做過一次，用的是公開的 1.1.0 版 | 只供試用。不支援 USB 相機 |

這些平台只用來評估和展示，不是給商用產品用的（見[主要限制](#主要限制)）。

你需要：表中任一個平台當主機，裝好 Docker 和 curl；再加一台有 adb、scrcpy（把 Android 畫面顯示在電腦視窗裡的工具）和瀏覽器的電腦，也可以就是主機。每份教學和[快速開始](docs/details.zh-TW.md#需要準備)開頭的「需要準備」，列出這些東西和安裝指令。

先在要跑容器的機器上跑主機檢查：板子，或你拿來試用的 PC。在 Mac 上，照[在 Mac 上試用](docs/try-on-mac.zh-TW.md)在 Linux 虛擬機裡跑。主機檢查只讀不寫，會列出缺什麼、怎麼補：

```sh
curl -fsSLO https://github.com/kahlali/kahlali-container/releases/latest/download/host-preflight.sh
less host-preflight.sh            # 跑之前先看過
sudo sh host-preflight.sh         # 0 = 可以跑，1 = 可以跑但少部分功能，2 = 不能跑
```

在 RUBIK Pi 3 和 Raspberry Pi 5 上，預期結果是 `1`，這不是錯誤。原因是主機少了幾項 Android 專用的 kernel 功能，例如流量計費、ashmem（Android 的一種共用記憶體）。映像會自動改用替代做法。有沒有這些功能，都不影響 AI 在哪裡跑（見[邊緣 AI](#邊緣-ai)）。接著照[快速開始](docs/details.zh-TW.md#快速開始)往下做（Raspberry Pi 5 請看[它的教學](docs/try-on-pi5.zh-TW.md)）：讀映像授權並啟動容器、取得 admin 帳號的第一組密碼、登入主控台並換成新密碼、安裝你的應用程式並鎖定。還沒有自己的應用程式也沒關係：設定做完，設備就已經鎖定在內建的展示頁上，用頁面上的測試圓鈕就能試崩潰和卡住之後的自動重新啟動（見[鎖定之後的畫面](#鎖定之後的畫面)）。

各種試用方式見[入門](docs/get-started.zh-TW.md)。設備商與代理商可以看[短試用](docs/quick-trial.zh-TW.md)。

## 主要限制

- **這是預覽版。** 這是第一個公開版本，供評估使用，還沒有做正式部署需要的安全強化。
- **板子上的 Kahlali 是展示與試用。** 沒有固定的更新時程。產品要用、需要持續維護的話，請寫信到 **contact@kahlali.org** 談合作。
- **不能接螢幕。** 容器的螢幕是虛擬的，要在電腦上用 [scrcpy](https://github.com/Genymobile/scrcpy) 看。
- **不能直接商用。** 預覽映像用 Kahlali 社群金鑰簽章，每一份預覽映像用的都是同一組，所以不能放進產品。有商用客製需求，請寫信到 **contact@kahlali.org**。
- **容器裡沒有 AI 晶片加速。** 應用程式的 AI 推論用 CPU，GPU 和 AI 晶片都不用來推論；主控台的模型檢查只看模型結構。用 AI 晶片加速跑模型，只在直接裝在設備上的評估映像和整合版提供（見[邊緣 AI](#邊緣-ai)）。
- **沒有 Google Play／GMS**，以後也不會加。
- **主控台走明文 HTTP。** 照範例把埠綁在 `127.0.0.1`；漏洞請私下通報，見 [SECURITY.zh-TW.md](SECURITY.zh-TW.md)。

授權：映像用於評估、學習、開發和展示（包括給客戶看）都是免費的；用在你販售、出租或收費的產品和服務上，或現場正式營運（非營利也算），就需要另外簽約。工具、SDK、範例程式和移植包採用開源授權，映像本身不是開源的。全文見 [LICENSE-IMAGE](LICENSE-IMAGE)，摘要見[授權與商標](docs/details.zh-TW.md#授權與商標)。

完整清單見[已知限制](docs/details.zh-TW.md#已知限制)和[容器裡的硬體](docs/details.zh-TW.md#容器裡的硬體)。

## 細節在哪裡

- [Kahlali 詳細說明](docs/details.zh-TW.md)：跟自己寫 Device Owner 的比較、需求與主機檢查、完整的快速開始、更新與退回、鎖定模式、AI、平台、已知限制、安全須知、合作、授權與商標
- [docs/get-started.zh-TW.md](docs/get-started.zh-TW.md)：在電腦（PC、Mac）或板子（[RUBIK Pi 3](docs/try-on-rubik.zh-TW.md)、[Raspberry Pi 5](docs/try-on-pi5.zh-TW.md)）上試用；[在手機上](docs/try-on-phone.zh-TW.md)只能試範例程式
- [docs/quick-trial.zh-TW.md](docs/quick-trial.zh-TW.md)：給設備商與代理商的短試用，包括看什麼、限制、授權、聯絡方式
- [docs/open-and-agreement.zh-TW.md](docs/open-and-agreement.zh-TW.md)：什麼開放、什麼規劃中、什麼另外簽約
- [docs/running.zh-TW.md](docs/running.zh-TW.md)：主機需求、`docker run` 選項、adb 金鑰、密碼重設
- [docs/defaults.zh-TW.md](docs/defaults.zh-TW.md)：監督與鎖定設定的預設值，以及怎麼改
- [docs/building-from-source.zh-TW.md](docs/building-from-source.zh-TW.md)：OS 原始碼釋出後，建置電腦需要什麼（規劃中）
- [移植包](https://github.com/kahlali/kahlali-porting-kit) · [範例程式](https://github.com/kahlali/kahlali-sample) · [SDK](https://github.com/kahlali/kahlali-sdk)
- [本機 REST API](https://github.com/kahlali/kahlali-sdk/blob/main/docs/zh-TW/04-rest.md)：登入、常用操作，以及可以直接跑的 [Python 與 curl 範例](https://github.com/kahlali/kahlali-sdk/tree/main/examples)
- [ROADMAP](ROADMAP.zh-TW.md) · [CONTRIBUTING](CONTRIBUTING.zh-TW.md) · [SUPPORT](SUPPORT.zh-TW.md) · [SECURITY](SECURITY.zh-TW.md) · [CODE_OF_CONDUCT](CODE_OF_CONDUCT.zh-TW.md)

合作或商業部署的授權，請寫信到 **contact@kahlali.org**（見[合作](docs/details.zh-TW.md#合作)）。問題與 bug 請到 [Discussions 與 issue](SUPPORT.zh-TW.md) 公開提問。

## 商標

Android 是 Google LLC 的商標。Raspberry Pi 是 Raspberry Pi Ltd 的商標。RUBIK Pi 是 Thundercomm 的商標。其他名稱僅用於指明所指的軟硬體，不表示任何合作或背書關係。見 [TRADEMARK.zh-TW.md](TRADEMARK.zh-TW.md)。

Raspberry Pi is a trademark of Raspberry Pi Ltd. RUBIK Pi is a trademark of Thundercomm.
