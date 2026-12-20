# Kahlali 詳細說明

[English](details.md) · [回到 README](../README.zh-TW.md)

這份文件是 [README](../README.zh-TW.md) 的完整版，寫的是試用和評估 Kahlali 時會用到的細節。

## 關於這一版

這是評估版，讓你試試 Kahlali 怎麼監督和鎖定應用程式。Kahlali 官網把它叫做「社群版」。它不能接實體螢幕，也不能直接商用。有商用客製需求，請寫信到 **contact@kahlali.org**（見[合作](#合作)）。

這是第一個公開發布的版本，仍是預覽版，供評估使用。內容有兩部分：Kahlali 社群版（容器）的**免費映像**（供評估使用），以及採用開源授權的**工具、SDK、範例程式和移植包**。映像本身不是開源的（見[授權](#授權與商標)）。OS 原始碼不在這一版裡（見 [ROADMAP](../ROADMAP.zh-TW.md)）。預覽版還沒做正式部署需要的安全強化（見[安全須知](#安全須知)）。

畫面不會出現在主機接的螢幕上。容器的螢幕是虛擬的，畫面由軟體繪製。你要在電腦上用 [scrcpy](https://github.com/Genymobile/scrcpy) 看，接在主機上的 HDMI 或 DisplayPort 螢幕不會有畫面。這一版適合用來評估 Kahlali，也適合設備上不需要螢幕的應用程式。產品如果需要本機螢幕，這一版就不適合。

版號各自獨立。每個 repo 都有自己的版號，映像授權也有（0.3 版）。映像版號 1.1.0 只是這個預覽映像的發布編號，不代表可以正式部署。

## 什麼情況不適合

- **設備要交給別的 MDM 或 Device Owner 管理。** MDM 是從遠端集中管理大量設備的服務。Device Owner 是 Android 內建的設備管理角色，拿到這個角色的管理程式可以全權管理整台設備。一台設備只能有一個 Device Owner，而 Kahlali 已經是了，所以裝不上另一個。遇到這種情況，請先寫信給我們（見[合作](#合作)）。
- **應用程式自己寫了看門狗，或會自己重新啟動。** 這會跟 Kahlali 的監督互相干擾。鎖定時，Kahlali 看到應用程式的程序每結束一次，就算一次失敗；應用程式更新和刻意停止不算。失敗反覆發生，就會進入退避與冷卻：每次重啟前等得越來越久，連續失敗太多次就先暫停一段時間。評估前請先關掉自己的看門狗。應用程式需要重新啟動時怎麼做，見[受管應用程式的說明](https://github.com/kahlali/kahlali-sdk/blob/main/docs/zh-TW/01-concepts.md#受管應用程式)。
- **產品需要接在設備上的螢幕。** 這一版不會輸出到實體螢幕（見上方說明）。要用在你的板子上，請先寫信給我們。
- **應用程式需要 Google 服務（GMS）。** 這一版沒有，以後也不會加。需要的話，請使用通過 Google 認證的硬體（見[已知限制](#已知限制)）。

## 為什麼有 Kahlali

Android 的預設行為是假設螢幕前有人。Kahlali 是為旁邊沒有人看著螢幕的現場設備做的。你交給 Kahlali 管理的應用程式，我們稱為受管應用程式。它要一直留在前景，出了狀況要重新啟動，除非有人下命令要它停止。

Android 標準的 kiosk 工具是 Device Owner 加上 lock task，可以把應用程式固定在畫面上。但應用程式崩潰或 ANR（Android 判定應用程式沒有回應）之後怎麼處理，得靠你自己寫的管理應用程式。我們讀 Android 原始碼得知，把應用程式設成 Home 時，它崩潰後系統會再把它打開；這點我們沒有實測。不過卡住或連續崩潰要怎麼處理，還是要自己寫。Kahlali 把這件事做在系統層，你的應用程式不必自己處理：

- **受管應用程式由系統監督。** 鎖定時，應用程式崩潰、卡住（ANR）或被殺，都會被重新啟動。這一版在設定精靈做完時就會鎖定，鎖在全螢幕網頁上（[畫面長怎樣](../README.zh-TW.md#鎖定之後的畫面)）。解除鎖定時，只在崩潰或 ANR 之後重新啟動，被訊號結束也算崩潰。如果是有人關掉、強制停止它，或系統為了騰出記憶體結束它，就不會重新啟動。兩種模式都不會跳出崩潰或 ANR 對話框。重啟有退避與冷卻，不會陷入不停重啟的迴圈。有人刻意下命令停止它，Kahlali 會照做，不會再把它叫回來。所以不要讓應用程式自己重新啟動自己（[原因](#什麼情況不適合)）。
- **鎖定模式就是 Android 的 lock task，Kahlali 已經預先設定好。** 在網頁主控台上傳 APK，按下鎖定。一個開關就會連同限制組（一組裝置限制）一起套用，設備上只顯示那支應用程式。解除鎖定後，就是有桌面的一般 Android。
- **監督和鎖定的行為都是參數。** 重啟的退避、冷卻、ANR 的處理方式、鎖定時的限制，都是設定值，不用改程式。預設值和修改方式見[預設值](defaults.zh-TW.md)。

### 跟自己寫的 Device Owner 差在哪

Kahlali 的 Device Owner 內建在系統映像裡，不是每台設備另外安裝、再逐台佈建的應用程式。它做的事，大部分你自己寫 Device Owner 也做得到。

**有三件事要系統權限，Kahlali 已經先做好。** 這裡比較的對象，是用一般方式安裝的 Device Owner 應用程式：系統映像沒有改過，也沒有逐台用 adb 授權。如果你自己做系統映像，這三件事一樣做得到。比較的依據是 Android 文件和原始碼。第二項特殊權限另外實測過：我們在 [RUBIK Pi 3](https://www.rubikpi.ai/) 上，用這一版發布前的 `-user` 映像測試，這種建置的行為跟正式上線的設備一樣。測試用的應用程式宣告了這些權限，設成受管應用程式時，權限就已經打開。每一項都能關掉再打開。鎖定、解除鎖定、重新啟動容器之後，設定都還在。另外兩項還沒有在這一版的發行映像上逐項驗證。

- **監督程式本身也由系統看著。** 監督程式是系統應用程式 **Kahlali Guard**，主控台和殺程序紀錄裡看到的就是這個名字。它是常駐的系統程序（`android:persistent`），這個屬性只有系統應用程式能用。另外還有一個由 `init` 啟動的服務看守它。你自己寫的看門狗是一般應用程式的程序，本身也可能被結束；用前景服務或 `setUserControlDisabledPackages` 可以降低機率。你的應用程式本身沒有這層保護。它在畫面最上層時，優先順序跟標準 Android 一樣，照樣可能被殺。
- **特殊權限預先授予。** 包括懸浮視窗、忽略電池最佳化、所有檔案存取。Kahlali 只會打開應用程式在 manifest 裡宣告的項目，忽略電池最佳化則不用宣告。Device Owner 的公開方法 `setPermissionGrantState` 只管執行期權限，管不到這類特殊權限；沒有 Kahlali 的話，要有人到設定裡手動打開，或逐台用 adb 授權。
- **每個應用程式結束都有紀錄。** 紀錄寫明是哪一支、為什麼結束，合併了多個系統來源，重新開機後還在（**維運工具 › 殺程序紀錄**）。Device Owner 讀得到自己套件的結束原因。要看別的套件，需要 `DUMP` 或 `READ_LOGS` 權限，一般應用程式只能逐台用 adb 取得；這是依權限等級推得的，沒有實測。`-user` 映像讀不到核心紀錄，所以核心因記憶體不足而結束的程序，改從結束紀錄得知。

**其餘的事，自己寫 Device Owner 也做得到，Kahlali 已經組好。**

| | 自己寫 | 用 Kahlali |
|---|---|---|
| 崩潰或 ANR 後重新啟動應用程式，有退避與冷卻，還是不行就重新啟動設備 | 設成 Home 或自己寫看門狗（依 Android 原始碼，Device Owner 可以從背景開啟畫面）、`DISALLOW_SYSTEM_ERROR_DIALOGS`、`reboot`；退避與冷卻要自己寫 | 已經組好，做成[參數](defaults.zh-TW.md)；不是你寫的應用程式也適用 |
| 每台設備的 Device Owner | 逐台佈建，重設後再做一次；或自己做系統映像 | 在映像裡；重設後會自己設回來 |
| 鎖定模式與限制 | `setLockTaskPackages`、`addUserRestriction` 一項一項設 | 一個開關一起套用 |
| 執行期權限 | `setPermissionPolicy`、`setPermissionGrantState` | 設為受管應用程式時就授予 |
| 網頁主控台、本機 REST API、操作紀錄 | 在自己的管理應用程式裡做伺服器和紀錄 | 在映像裡 |
| Wi-Fi 熱點；已連線但不通的 Wi-Fi 重新連線 | 熱點：依 Android 原始碼，API 36 起可以（未實測）。重新連線：`NetworkCallback` 加 `setWifiEnabled` | **這一版沒有**，網路由主機管理 |

有一件事寫在你自己的應用程式裡比較好：系統沒有判定成 ANR 的卡住。Kahlali 在應用程式裡沒有心跳，看不到這種卡住。另外，Kahlali 本身就是 Device Owner，所以要當 Device Owner 的 MDM 目前裝不上（見[已知限制](#已知限制)）。

## 這一版包含什麼

| 項目 | 內容 | 授權 |
|---|---|---|
| **容器映像** | 以 Android 16 開放原始碼（AOSP）為基礎，加上 Kahlali 系統層，給 arm64 Linux 板子（RUBIK Pi 3、[Raspberry Pi 5](https://www.raspberrypi.com/products/raspberry-pi-5/)）用的容器映像。x86_64 Linux 和 macOS 可以在電腦上試用。 | 預覽版二進位；見[授權](#授權與商標) |
| **網頁主控台**（在映像內） | 受管應用程式、鎖定模式與上傳 APK、限制組、殺程序紀錄、操作紀錄、帳號、AI 平台能力檢測 | 映像的一部分 |
| **本 repo**（`kahlali-container`） | 主機檢查、容器使用說明、kernel 設定片段、密碼重設工具 | Apache-2.0 |
| **[Kahlali 移植包](https://github.com/kahlali/kahlali-porting-kit)** | 把 Linux 上的 Python 應用程式變成受管 APK：移植檢查器、專案範本、容器化打包、教學 | Apache-2.0 |
| **[Kahlali SDK Samples](https://github.com/kahlali/kahlali-sample)** | 一支小型應用程式，從應用程式的角度展示平台（相機＋本機偵測、網路狀態、自癒示範），另有可嵌入的診斷頁 | Apache-2.0 OR MIT |
| **[Kahlali SDK](https://github.com/kahlali/kahlali-sdk)** | 給應用程式用的 API stub（網路狀態、定位能力）、本機 REST client 範例 | Apache-2.0 OR MIT |

## 需求

跑容器預覽版需要下面這些。表裡的數字分兩種：*實測* 是我們自己跑出來的，*建議* 是我們的建議，會附上理由。還沒量過的，表裡會直接寫。

| | 需求 | 備註 |
|---|---|---|
| **板子** | RUBIK Pi 3，8 GB RAM／128 GB 儲存的型號 | 快速開始是照這個型號寫的；從頭到尾照做的版本見[在 RUBIK Pi 3 上試用](try-on-rubik.zh-TW.md)。Raspberry Pi 5 請改看[在 Raspberry Pi 5 上試用](try-on-pi5.zh-TW.md)。 |
| **主機 OS** | RUBIK Pi 3 官方 Ubuntu 24.04 映像，kernel 維持原樣 | 不用重編 kernel。應用程式用 CPU 做 AI 推論，板子的 GPU 和 AI 晶片都不用來推論（見[這台裝置上的 AI](#這台裝置上的-ai)）。除了另有教學的 Raspberry Pi 5，其他 arm64 Linux 主機沒有驗證過；在那些主機上哪幾步可能不同，見[其他 arm64 Linux 主機](running.zh-TW.md#其他-arm64-linux-主機)。 |
| **容器 runtime** | Ubuntu 套件的 Docker Engine：`sudo apt update && sudo apt install docker.io` | 你的使用者要能不加 sudo 執行 `docker`（見 [post-install](https://docs.docker.com/engine/install/linux-postinstall/)）。 |
| **儲存空間** | 映像在磁碟上約 2.0 GB。如果 Docker 用 containerd 映像儲存，約 2.9 GB，因為下載的內容也會留著（*實測*；[細節](running.zh-TW.md#主機需求)）。Docker 資料目錄至少要有 **4 GB 可用空間**，主機檢查會擋。*建議：*打算更新的話，留 8 GB。 | 4 GB 是主機檢查的門檻，包含映像和 `/data` 的空間。8 GB 是兩個版本的映像（4 到 6 GB，因為更新時會保留前一版映像，方便退回），再加上資料 volume 的備份。`/data` 在 RUBIK 上長多快要看你的應用程式，我們還沒量過。 |
| **記憶體** | 8 GB 的板子。主機檢查以 2 GB 為通過門檻，4 GB 以上就不再另外提示。這只是檢查用的門檻，不是量出來的用量。 | 閒置的容器在 RUBIK Ubuntu 上實際用掉 8 GB 中的多少，**我們還沒量**。 |
| **CPU 與電源** | 電源請符合板子廠商的建議。快速開始的指令已經加上 `--cpus 4`；板子有主動散熱的話可以拿掉。 | 第一次開機時，Android 會用全部 8 核編譯應用程式。在我們自己的 RUBIK 環境上，這曾讓溫度從 65 °C 跳到 80 °C，板子因此重置；限制成 4 核之後就好了。我們自己的板子也用同樣的限制，但還沒在官方 Ubuntu 映像上用 Docker 量過。 |
| **網路** | 需要上網一次，用來跑 `apt` 和下載映像（壓縮後約 0.9 GB）。用 Ubuntu 已經在用的乙太網路或 Wi-Fi 就可以。 | 容器從 Docker 讀取主機的位址、路由和 DNS，不會去改它們。快速開始把主控台和 adb 綁在 `127.0.0.1`。 |
| **開機時間** | 在 RUBIK Pi 3 上用 Docker 實測過一次（2026-12-04，公開前的測試版）。新 volume 的第一次開機約 17 秒內完成，從 `docker run` 算到 `sys.boot_completed` 變成 `1`、主控台有回應為止。之後的開機：2026-12-16 在 RUBIK Pi 3 上 `docker stop` 再 `docker start`，約 26 秒主控台有回應。 | 新 volume 的第一次開機比之後慢，因為 Android 會先編譯一次應用程式。第一次請多等一下，等到 `boot_completed`（`adb shell getprop sys.boot_completed` 印出 `1`）再判斷結果。 |
| **螢幕** | 板子上沒有螢幕輸出，接上的螢幕（HDMI、DisplayPort）不會有畫面 | 螢幕是虛擬的（預設 1280×720），畫面由軟體繪製。要看畫面，用 scrcpy 透過 adb 連線。設備如果要在自己的螢幕上顯示應用程式，這一版做不到。 |
| **你連線用的電腦** | 任何有 `adb` 和瀏覽器的作業系統；看畫面要用 scrcpy | 見[需要準備](#需要準備)。 |

### 主機檢查看什麼

`host-preflight.sh` 會讀取執行中的系統，印出缺什麼、怎麼補。它只讀不寫。

- **必要項目**（缺了就不能跑）：arm64（4 KB 或 16 KB 頁；試用也可以用 4 KB 頁的 x86_64）、Linux kernel 5.4 以上、binder 與 binderfs、沒有已知有問題的 binder（部分 Ubuntu 6.8、6.11 kernel 的 bug，見 [docs/running.zh-TW.md](running.zh-TW.md#主機需求)）、cgroup v2 含 memory controller、memfd、DMA-BUF system heap、namespaces、eBPF（含 cgroup 程式）、IPv4 與 IPv6 的 policy routing、netlink XFRM 與 NETFILTER、容器 runtime、4 GB 可用磁碟。RUBIK Pi 3 官方 Ubuntu 24.04 映像的 6.8 kernel 有這些選項。那個 binder bug 在 RUBIK Pi 3 官方 Ubuntu 映像的 kernel 上不會發作，檢查會回報 `ok`：這個 kernel 編譯時用了 `CONFIG_INIT_STACK_ALL_ZERO=y`，這個設定讓 bug 不會出現。自己編的 kernel 不一定有這些選項，檢查會印出要加的 `CONFIG_` 行。
- **建議項目**（缺了會少功能）：2 GB 以上 RAM、`/proc/config.gz` 的 kernel config（主機沒有的話由映像補一份）、PSI、legacy iptables 含 `xt_quota2` 與 `xt_bpf`、ashmem、FUSE、主機啟用 SELinux（沒有的話，映像會讓 Android 在沒有 SELinux 沙箱的情況下執行，主機不需要改），以及個別功能要的 kernel 選項（網路斷掉時關閉 TCP 連線、tc eBPF、tc actions、IPsec、網路用量統計、BPF JIT、seccomp、容器資源上限、Docker bridge 網路、overlayfs）。
- **選配項目**（偵測到才列出）：GPU render node、板子的 GPU 裝置（`/dev/kgsl*`；只列出，這個映像不使用）、FastRPC、UVC 相機、`/dev/net/tun`、`/dev/uinput` 與 `/dev/uhid`（只列出，容器不支援）、`/dev/udmabuf`、user namespaces。

報告的每一行開頭都有一個標籤：

| 標籤 | 意思 |
|---|---|
| `ok` | 這一項有。 |
| `LOSS` | 缺一個建議項目。下一行 `loses:` 寫的是你會少掉的功能。 |
| `MISSING` | 缺一個必要項目，Kahlali 不能跑。 |
| `NOTICE` | 提醒，不影響判定。例如主機是 16 KB 頁，所以每個應用程式的原生函式庫都要 16 KB 對齊。 |
| `UNVERIFIED` | 檢查在這台主機上判斷不出來，例如讀不到 kernel config。不影響判定。 |
| `yes`／`no` | 選配裝置：有／沒有。 |

項目下面的 `fix:` 行寫的是怎麼補。最後一行 `Verdict:` 是結果，也對應結束碼。結束碼是 `1` 時，後面還有一行 `features lost:`，把所有 `LOSS` 列在一起。

| 結束碼 | `Verdict:` 那一行 | 意思 | 怎麼辦 |
|---|---|---|---|
| `0` | `READY` | 可以跑 | 直接跑容器。 |
| `1` | `READY, REDUCED FEATURES` | 可以跑，但少部分功能 | 可以跑。必要項目都有，只缺了一些建議項目。報告會列出各自少什麼功能，例如 tethering NAT、流量計費、NNAPI shared memory、網路斷掉時關閉 TCP 連線、開發人員選項的下載速率限制。缺這些，Android 照樣開機。其中三項映像有替代做法，而且已經開好：netd 不用 iptables、用 memfd 代替 ashmem、binder 不帶 SELinux 標籤。其他項目就是少了那個功能。**RUBIK Pi 3 加 Ubuntu 24.04 預期是 `1`**，這不是錯誤。 |
| `2` | `NOT READY: fix the MISSING items` | 不能跑 | 缺必要項目。報告會說缺哪一項、怎麼補，例如 binder 模組不在時，執行 `sudo apt update && sudo apt install linux-modules-extra-$(uname -r)`。補完再檢查一次。 |
| `64` | （沒有，改印出用法） | 用法錯誤 | 選項寫錯了。 |

`sudo sh host-preflight.sh --json` 會把同一份結果輸出成 JSON，回報問題時請附上。`-h` 印出用法，結束碼是 `0`。每一項的完整清單和理由見 [docs/running.zh-TW.md](running.zh-TW.md#主機需求)。

### Socket destroy 與 tc actions

有兩個建議項目，只看主機 kernel 編譯時有沒有開。沒有的話，Android 照樣開機，只會記一筆失敗的 log，然後繼續。

| 報告裡的項目 | kernel 選項 | 沒有的話 |
|---|---|---|
| `socket diagnostics and destroy` | `CONFIG_INET_DIAG`、`CONFIG_INET_TCP_DIAG`、`CONFIG_INET_DIAG_DESTROY` | 網路斷掉或應用程式失去網路存取時，已開著的 TCP 連線不會被關閉，會一直卡到逾時。 |
| `tc actions (act_bpf, police, matchall)` | `CONFIG_NET_ACT_BPF`、`CONFIG_NET_ACT_POLICE`、`CONFIG_NET_CLS_MATCHALL` | 開發人員選項裡的網路下載速率限制（預設關閉）不會生效。 |

看你的主機有沒有：

```sh
sudo sh host-preflight.sh | grep -A1 -E 'socket diagnostics|tc actions'
```

- `ok ... available`：kernel 有。
- `LOSS ... not in this kernel: CONFIG_...`：kernel 編譯時沒開。用不到這個功能的話，什麼都不用做，直接跑容器。需要的話，主機 kernel 得用該項 `fix:` 行列出的選項重新編譯。`fix:` 行要跑完整的檢查、不接 `grep` 才看得到。Kahlali 要的所有選項列在 [`kernel/kahlali-container.cfg`](../kernel/kahlali-container.cfg)。
- `LOSS ... built as a module, but the file is not installed`：安裝 `fix:` 行指名的模組套件，再檢查一次。Ubuntu 上是 `sudo apt update && sudo apt install linux-modules-extra-$(uname -r)`。

我們實測的結果：

| 主機 | `Verdict:` | `LOSS` 項目 | 這兩項 |
|---|---|---|---|
| RUBIK Pi 3，官方 Ubuntu 24.04 映像，kernel 6.8.0-1064-qcom（2026-11-27）與 6.8.0-1089-qcom（2026-12-04） | `READY, REDUCED FEATURES`（結束碼 1） | netd 用的 iptables（沒有 `xt_quota2`）、ashmem、SELinux | `ok`（模組隨 kernel 裝好了，第一次用到時載入） |
| Raspberry Pi 5，以 Debian 13 為基礎的 Raspberry Pi OS，kernel 是它附的 6.18，16 KB 頁（2026-11-28 與 2026-12-12） | `READY, REDUCED FEATURES`（結束碼 1），另有一則 16 KB 頁的 `NOTICE` | netd 用的 iptables（沒有 legacy `ip_tables`、沒有 `xt_quota2`）、ashmem、SELinux、socket diagnostics and destroy、tc actions | `LOSS`：not in this kernel |

我們沒有替 Raspberry Pi 5 編過、也沒有測過開了這些選項的 kernel。

## 快速開始

### 需要準備

會用到兩台機器，也可以是同一台：跑容器的**主機**（RUBIK Pi 3），以及**你的電腦**，也就是連線用、跑 adb、scrcpy 和瀏覽器的那台。每一項都附安裝指令。已經裝好的工具，可以跳過那一行。如果主機上還跑著其他服務，要注意：有新版時，`apt install` 會順便升級套件。「版本」欄寫「實測」的，是我們用的版本，不是最低要求。硬體、磁碟和網路的需求見[需求](#需求)。

**主機要有（RUBIK Pi 3）。** 照板子廠商的說明裝好官方 Ubuntu 24.04 映像。你的帳號要能用 `sudo`。

| 軟體 | 怎麼裝 | 版本 |
|---|---|---|
| Docker Engine | `sudo apt update && sudo apt install docker.io`。這一項是例外：已經裝了 Docker（`docker --version` 印得出版本）就不要再裝。這時跑 `docker version`，在版本後面看到 `permission denied` 是正常的：你的帳號還沒加進 `docker` 群組，下一步會處理。已經有 docker.com 的 Docker Engine 時，再裝 `docker.io` 會因為套件衝突裝不起來。剛裝好的映像如果只跑 `apt install`，可能因為套件清單過期出現 404，所以要先更新清單。接著讓你的帳號不用 `sudo` 就能執行 docker：`sudo usermod -aG docker $USER`，然後登出再登入（Docker 的說明見 [post-install](https://docs.docker.com/engine/install/linux-postinstall/)）。檢查：`docker run --rm hello-world`（會從 Docker Hub 下載一個小的測試映像） | 要 cgroup v2。實測：29.1.3 |
| curl | `sudo apt update && sudo apt install curl` | Ubuntu 24.04 的套件 |
| SSH 伺服器，只有 adb 在另一台電腦時才要 | `sudo apt update && sudo apt install openssh-server` | Ubuntu 24.04 的套件 |
| binder 模組，只有主機檢查說缺少時才要 | `sudo apt update && sudo apt install linux-modules-extra-$(uname -r)` | 要跟執行中的 kernel 一致，指令會自己選 |

之後要更新，主機上還要再多幾樣工具，見[更新與退回](#更新與退回)。

**你的電腦要有（連線用的電腦，可以就是主機）。**

| 軟體 | 怎麼裝 | 版本 |
|---|---|---|
| adb（Android SDK Platform-Tools） | 到[下載頁](https://developer.android.com/tools/releases/platform-tools)下載你的系統用的 Platform-Tools，並在那裡同意它的條款；Linux 要解壓並加進 `PATH`，做法見[在 PC 上試用](try-on-pc.zh-TW.md#需要準備)。macOS：`brew install --cask android-platform-tools`。確認：`adb version` | 實測：37.0.0 |
| scrcpy，這一版只能用它看畫面 | Linux：照 [scrcpy 的 Linux 說明](https://github.com/Genymobile/scrcpy/blob/master/doc/linux.md)裝靜態版；那份說明把 `apt install scrcpy` 標為過時版本。macOS：`brew install scrcpy`。Windows：[scrcpy 的 Windows 說明](https://github.com/Genymobile/scrcpy/blob/master/doc/windows.md) | 實測：4.0 |
| 瀏覽器，開主控台用 | 任何新版瀏覽器 | — |
| ssh 與 scp，只有 adb 不在主機上時才要 | Linux：`sudo apt install openssh-client`。macOS：系統內附，用 `ssh -V` 確認。Windows：照 [Microsoft 的說明](https://learn.microsoft.com/windows-server/administration/openssh/openssh_install_firstuse)裝 OpenSSH Client（Windows 我們沒測過） | — |

[移植包](#移植-linux-應用程式)要在開發電腦上裝 Docker、git 和 Python 3.8 以上，開發電腦可以是 x86_64 Linux、macOS，或 Windows 加 WSL2。它不能在板子上打包。安裝指令見它的 [README](https://github.com/kahlali/kahlali-porting-kit)。

快速開始把 adb 和主控台綁在主機的 `127.0.0.1`。如果你從別台電腦連線，可以直接在主機上做 adb 和瀏覽器的步驟，或用 SSH 轉埠（`ssh -L 5555:127.0.0.1:5555 -L 8080:127.0.0.1:8080 <主機>`）。不管用哪一種，交給容器的都必須是**實際執行 adb 那台電腦**的公鑰。如果那台不是主機，先把公鑰複製到主機一次。主機不用裝 adb，也沒有 `~/.android`。在有 adb 的那台電腦上執行：

```sh
adb start-server                                         # 沒有 ~/.android/adbkey.pub 時會產生
scp ~/.android/adbkey.pub <使用者>@<主機>:kahlali-adbkey.pub  # 放到主機上你的家目錄
```

然後在第 2 步，用 `-e CEL_ADB_KEYS="$(cat ~/kahlali-adbkey.pub)"` 取代 `~/.android/adbkey.pub` 那一行。

**1. 檢查主機。** 在主機上下載並執行主機檢查，指令在 [README 的「怎麼開始試」](../README.zh-TW.md#怎麼開始試)。檢查只讀不寫：不載入模組、不寫檔、不改設定。

它會列出缺什麼、怎麼補。加上 `--json` 會輸出同樣的結果，回報問題時請附上。在 RUBIK Pi 3（Ubuntu 24.04）上，預期結果是 `1`（`Verdict: READY, REDUCED FEATURES`）。原因是有些功能需要 Android 專用的 kernel 選項：流量計費要 `xt_quota2`，NNAPI shared memory 要 ashmem。主機也沒有執行 SELinux，所以 Android 的 SELinux 沙箱會關掉。映像會自動改用替代做法。報告怎麼看，見[主機檢查看什麼](#主機檢查看什麼)。如果回報缺 binder 模組，用 `sudo apt update && sudo apt install linux-modules-extra-$(uname -r)` 安裝。

**2. 先讀映像授權，再執行 Kahlali。** 映像用於評估、學習、開發和展示都是免費的。如果要用在你販售、出租或收費的產品和服務上，或現場正式營運（非營利也算），就需要另外簽約。摘要見下方[授權與商標](#授權與商標)，全文見 [LICENSE-IMAGE](../LICENSE-IMAGE)。

指令裡的 `-e CEL_ACCEPT_LICENSE=0.3` 表示你同意第 0.3 版授權。沒帶這個變數，Android 不會啟動。容器會印出授權摘要後結束；因為設了 `--restart unless-stopped`，Docker 會一再重新啟動它，每次都再印一次摘要。要修正，先執行 `docker rm -f kahlali`，再帶上這個變數重跑一次指令。寫 `CEL_ACCEPT_LICENSE=yes` 也可以，代表同意映像附的那一版。但我們建議寫明版本，這樣條款改版時，映像才會提醒你。同意紀錄只存在這個資料 volume 裡，不會傳到任何地方。

adb 只接受你交給容器的公鑰。如果這台機器沒用過 adb，先執行一次 `adb start-server`，它會產生 `~/.android/adbkey.pub`。

```sh
sudo install -d -o root -g root -m 0700 /var/lib/kahlali/kahlali/bootstrap   # an empty folder for a password reset (only root can read it)
docker run -d --name kahlali --hostname kahlali --privileged --ulimit nofile=32768:32768 --restart unless-stopped --cpus 4 \
  -p 127.0.0.1:5555:5555 -p 127.0.0.1:8080:8080 \
  -v kahlali-data:/data -v /lib/modules:/cel/host-modules:ro \
  --mount type=bind,src=/var/lib/kahlali/kahlali/bootstrap,dst=/cel/bootstrap \
  -e CEL_ADB_KEYS="$(cat ~/.android/adbkey.pub)" \
  -e TZ="$(timedatectl show -p Timezone --value)" \
  -e CEL_ACCEPT_LICENSE=0.3 \
  ghcr.io/kahlali/kahlali-container:1.1.0-a16-user
docker logs kahlali 2>&1 | grep "Kahlali adb"   # Kahlali adb: 1 key(s) authorized.
```

如果最後一行印出的是 `WARNING`，adb 會拒絕你的電腦。先檢查 `$(cat …)` 裡的路徑：路徑寫錯時，金鑰清單會是空的。改好路徑後，先 `docker rm -f kahlali`，再跑一次上面的指令。`kahlali-data` volume 裡的資料會保留。

指令裡幾個選項的用途：

- `-v /lib/modules:/cel/host-modules:ro` 讓容器載入主機自己的 binder 模組。
- `--mount …,dst=/cel/bootstrap` 把 `sudo install` 那行建的空資料夾交給容器，只有 root 讀得到。忘了 admin 密碼，或在主控台按了「重設 Kahlali 設定」之後，要靠它重新登入（見[密碼重設](running.zh-TW.md#密碼重設)）。在那之前它都是空的。
- `-e TZ=…` 讓 Android 使用主機的時區。
- `--ulimit nofile=32768:32768` 讓你用 `docker exec` 執行的 Android 工具（例如 `screencap`）有合理的開檔數上限。
- `-e CEL_ACCEPT_LICENSE=…` 是你對映像授權的同意。
- `--hostname kahlali` 是這台裝置的名稱。Android 的裝置名稱、主控台頁首和首次設定精靈都會顯示它。要另外取名，用 `-e CEL_DEVICE_NAME=<名稱>`；同一台主機上的每個容器請取不同的名稱。只設 `--name` 不會改到裝置名稱，因為 Docker 預設的 hostname 是容器 ID。

主控台的登入頁顯示的則是裝置序號，在容器裡就是它的[安裝 ID](running.zh-TW.md#安裝-id)。所有掛載和選項見 [docs/running.zh-TW.md](running.zh-TW.md)。

**3. 取得第一組 admin 密碼。** 新 volume 第一次啟動時，容器會印出一組一次性的 admin 密碼，而且只印這一次：

```sh
docker logs kahlali 2>&1 | grep "initial admin password"
```

這組密碼不會寫進 logcat、檔案或系統屬性，系統只保留它的雜湊值。如果想自己指定密碼，可以給容器一個檔案，內容是一行 8～128 個可列印 ASCII 字元，再把 `CEL_ADMIN_PASSWORD_FILE` 設成這個檔案在容器裡的路徑。`docker run` 的選項和完整的 Compose 檔見 [docs/running.zh-TW.md](running.zh-TW.md#第一組-admin-密碼)。我們刻意不提供用明文環境變數設密碼的方式。

只有新 volume 才會印密碼。如果你之前試過，`kahlali-data` 已經存在，就不會再印，admin 密碼沿用上次那一組。想從頭開始，請在第 2 步之前先刪容器、再刪 volume：先 `docker rm -f kahlali`，再 `docker volume rm kahlali-data`。刪掉 volume 會刪除裡面所有資料，要保留的請先複製出來。

**4. 打開主控台。** 打開 `http://127.0.0.1:8080`，用 `admin` 和這組密碼登入。接著設定新密碼（一定要設），再完成首次設定精靈。精靈的「授權條款」步驟會顯示你已經用 `CEL_ACCEPT_LICENSE` 同意過，按一下就能看全文。之後的映像如果帶了新版授權條款，主控台頂端會出現提示列，附上變更摘要。設備會照常運作，只有 admin 能同意新版。之後如果忘了密碼，或在主控台按了「重設 Kahlali 設定」，見[密碼重設](running.zh-TW.md#密碼重設)。需要的資料夾在第 2 步已經掛好了。

**5. 安裝你的應用程式並[鎖定](#鎖定模式)。** 設定精靈做完，設備就已經鎖定了，畫面是全螢幕網頁和內建的展示頁（[畫面長怎樣](../README.zh-TW.md#鎖定之後的畫面)）。橘色測試圓鈕在左上角。你的應用程式會取代這一頁。可以在主控台上傳 APK：到 **應用 › 受管應用程式**，在「已安裝的應用程式」卡片按「上傳 APK 安裝或更新」，並勾選「裝好後設為受管應用程式並鎖定」。設備會維持鎖定，畫面換成你的應用程式。也可以用 adb：

```sh
adb connect 127.0.0.1:5555
adb -s 127.0.0.1:5555 install your-app.apk
```

用 adb 安裝的話，到主控台 **應用 › 鎖定與現場存取**，在**鎖定時的前景應用程式**選它，按**換成這支並保持鎖定**，再按**確定**。如果你先前解除了鎖定，就改到 **應用 › 受管應用程式** 把它設為受管應用程式，按**切到鎖定**，再按**確定**。

還沒有自己的應用程式？展示頁上本來就有測試圓鈕，可以試崩潰和卡住（[畫面長怎樣](../README.zh-TW.md#鎖定之後的畫面)）。映像裡也內建範例程式：在主控台 **應用 › 受管應用程式** 的**範例程式**卡按**改用範例程式（取代網頁）**，一步就把範例程式設成受管應用程式，設備維持鎖定。也可以走 REST，用 `admin` 帳號送 `POST /api/v1/apps/sample`，主體是 `{"action": "install", "confirm": true}`。如果設備已經解除鎖定，按**切到鎖定**、**確定**把它鎖定。接著在範例程式首頁打開「自我修復」，按「故意崩潰」，再按「執行」確認，就能看到 Kahlali 把它重新啟動。要試卡住（ANR），在同一頁按「故意卡住（ANR）」，按「執行」確認，然後在 20 秒內點一下畫面。點畫面是為了讓 Android 發現：你點了，它卻沒反應，Android 才會判定它卡住。如果你從主控台或 `/api/v1/managed/stop` 停止它，這是刻意的停止，Kahlali 不會把它叫回來。想自己 build 範例程式也可以，見 [Sample 應用程式 README](https://github.com/kahlali/kahlali-sample/blob/main/README.zh-TW.md)。

容器的螢幕是虛擬的，不會輸出到接上的螢幕。要看畫面，用 [scrcpy](https://github.com/Genymobile/scrcpy) 透過同一條 adb 連線：

```sh
scrcpy -s 127.0.0.1:5555
```

電腦上連著不只一台 adb 裝置時（例如還接著手機），`-s` 指定的就是這個容器。

所有 `docker run` 選項、螢幕大小、更換 adb 金鑰和重設密碼，見 [docs/running.zh-TW.md](running.zh-TW.md)。

### 停止與移除

```sh
docker stop kahlali                  # stop (apps and settings stay in the kahlali-data volume)
docker start kahlali                 # start again
docker rm -f kahlali                 # remove the container (the volume stays)
docker volume rm kahlali-data        # delete apps, settings and the admin account too: cannot be undone
sudo rm -r /var/lib/kahlali/kahlali     # delete the password-reset folder from step 2 too
sudo rmdir /var/lib/kahlali             # and its empty parent folder (skip if other containers on this host use it)
docker image rm ghcr.io/kahlali/kahlali-container:1.1.0-a16-user   # delete the image too (docker pull brings it back)
```

在 RUBIK Pi 3 上，`docker stop` 再 `docker start` 之後，回來的是同一支應用程式，而且仍然鎖定；`docker start` 之後約 26 秒主控台有回應。

### 用 scrcpy 打字

在 Mac 上，要在 scrcpy 視窗裡打字之前，先把輸入法切到英文，例如 ABC。開著中文輸入法時，送出的字傳不到裝置，scrcpy 會印出 `Could not inject char`。這是 scrcpy 預設鍵盤模式的行為，切到英文輸入法就能打字。scrcpy 的 `--keyboard=uhid` 和 `--mouse=uhid` 模式在容器裡不能用。

## 更新與退回

社群版沒有自動更新，發版也沒有固定時程（見[主要限制](../README.zh-TW.md#主要限制)）。每一版都是固定版號和 digest 的容器映像。版本說明會列出 Android 安全修補等級、修掉的問題（CVE）、AI 平台資料的版本、映像 digest 和對應的原始碼。每一版都附有簽過章的版本清單（manifest）；簽章驗不過，`kahlali-update.sh` 就不會更新。

**需要準備。** `kahlali-update.sh` 要在跑容器的那台 Linux 主機上執行。在 Mac 上，這台主機是 colima 的 VM：先用 `colima ssh --profile kahlali` 進去，再 `cd ~` 到 VM 的家目錄（[在 Mac 上試用](try-on-mac.zh-TW.md)第 4 步放 `host-preflight.sh` 的地方），這一節的指令都在 VM 裡跑。在 Mac 終端機跑會失敗，因為資料 volume 在 VM 裡，腳本也用到 GNU 工具。主機上要有：

| 軟體 | 怎麼裝（Ubuntu、Debian、Raspberry Pi OS） | 版本 |
|---|---|---|
| bash、GNU tar、GNU coreutils（`du`、`df`、`stat`、`sha256sum`） | `sudo apt update && sudo apt install bash tar coreutils` | 發行版的套件 |
| python3 | `sudo apt install python3` | 只用標準庫 |
| curl | `sudo apt install curl` | 發行版的套件 |
| `ssh-keygen`，驗簽章用 | `sudo apt install openssh-client` | OpenSSH 8.1 以上（`ssh -V` 會顯示版本） |
| root 權限 | 用 `sudo` 執行更新 | — |
| 磁碟 | `/var/lib/kahlali-update` 要放得下一份資料 volume 的備份（見下面） | — |

第一次先在主機上取得更新腳本和它的金鑰檔，放在 `host-preflight.sh` 旁邊。這只要做一次：

```sh
curl -fsSLO https://github.com/kahlali/kahlali-container/releases/latest/download/kahlali-update.sh
curl -fsSLO https://github.com/kahlali/kahlali-container/releases/latest/download/kahlali-release-keys.txt
chmod +x kahlali-update.sh
ssh-keygen -lf kahlali-release-keys.txt   # 先跟 SECURITY.md 的指紋比對，再信任它
```

之後每次要更新：

```sh
./kahlali-update.sh --check           # 有沒有新版？（只讀 GitHub Releases；結束碼 10＝有）
./kahlali-update.sh --dry-run         # 驗最新一版並列出每一步，不做任何變更
sudo ./kahlali-update.sh              # 驗簽章、拉新映像、停容器、備份資料 volume、用同一個 volume 重建容器、健康檢查
sudo ./kahlali-update.sh --rollback   # 退回：舊映像連同更新前的資料備份
```

- 快速開始裡的容器叫 `kahlali`。你的容器名稱不同的話，加上 `--name <容器名稱>`。原本的設定（埠、volume、環境變數、`--cpus`、重啟政策）會帶到新容器。
- 更新時要在 `/var/lib/kahlali-update` 放一份資料 volume 的備份。腳本會先檢查空間，不夠就不停容器。舊容器會停著保留，名稱是 `kahlali-pre-<版號>-…`。舊映像也會留著，所以 `--rollback` 不用重新下載。
- 新版如果在 10 分鐘內沒開完機，或主控台沒回應，腳本會自己退回，結束碼是 `4`。
- `sudo ./kahlali-update.sh --list` 列出這台主機記錄過的更新。
- 其他選項（`--to <版號>`、`--health-timeout <秒>`、`--no-auto-rollback`、`--pre`、`--keys <檔案>`）見 `./kahlali-update.sh -h`。
- 之後要清理的話，`docker ps -a` 會列出停著的 `kahlali-pre-…` 容器，`docker images` 會列出舊映像。確定不再需要 `--rollback` 後，用 `docker rm`、`docker image rm` 刪掉。資料備份在 `/var/lib/kahlali-update`，不再需要退回時用 `sudo rm -r` 刪除。

退回時，舊映像和更新前的資料備份**一起**還原。Android 不支援舊版跑在新版寫過的資料上，所以兩者一定一起退。更新之後才寫進 `/data` 的東西，退回時會不見。

### 新版提示（選配）

裝置可以每天匿名查一次 GitHub Releases。有新版時，主控台總覽頁會顯示提示，Android 也會發一則通知。新映像和新的 AI 平台資料會分開提示，並附上版本說明連結和 `kahlali-update.sh` 指令。它只負責提示，不會下載或安裝，也不會傳送任何裝置資料。離線時什麼都不顯示。它不會打斷你的應用程式，不會發出聲音，也不會跳出視窗。首次設定精靈會問你要不要開啟；你沒同意，它就是關的。之後可以在 **系統 › 更新** 更改。

## 鎖定模式

鎖定模式決定 Kahlali 要做多少事，讓你的應用程式一直跑。解除鎖定時，Kahlali 只在崩潰或 ANR 之後重新啟動受管應用程式。有人關掉它，或系統為了騰出記憶體結束它，它就會一直關著。鎖定時，這些情況 Kahlali 也會重新啟動它，而且讓它固定在前景。細節見下表。設備剛啟動時沒有鎖定；這一版做完設定精靈就會鎖定，鎖在全螢幕網頁、也就是內建的展示頁上，之後可以改網址，或換成你自己的應用程式（[畫面長怎樣](../README.zh-TW.md#鎖定之後的畫面)）。

| | 解除 | 鎖定（這一版設定精靈做完就是這個狀態） |
|---|---|---|
| 畫面 | 有桌面的一般 Android | 只顯示受管應用程式（kiosk），狀態列關閉。裝置上裝的其他應用程式不會顯示，但受管應用程式或 adb 仍然可以開啟它們，例如受管應用程式的附屬應用程式。其中一支停在前景時，受管應用程式不會自己回來。按主畫面鍵會進入唯讀的主控台，可以看設備狀態。在那裡按返回，或放著約 75 秒不操作，就會回到受管應用程式 |
| 監督 | 每次啟動時開一次。崩潰（被訊號結束也算）或 ANR 後重新啟動。有人關掉、強制停止，或系統為了騰出記憶體結束它時，不重新啟動。使用者離開它時，不會被搶回前景 | 完整監督：固定在前景，但開著唯讀主控台、或受管應用程式開的其他應用程式在前景時除外。崩潰、ANR 或被殺都會重新啟動，有退避與冷卻 |
| 需要 Google Play 服務的應用程式 | 確定它是因為需要 Google Play 服務才崩潰時（這一版沒有內建），就不再重新啟動。如果只從安裝檔看出它用到 Google Play 服務，而且一啟動就連續崩潰，也會停，但主控台只說「可能需要」。主控台會寫出原因和下一步 | 一樣不再重新啟動。設備維持鎖定，裝置上顯示受管應用程式停止的畫面，主控台會寫出原因和下一步|
| Android 設定 | 開發者模式開著時才打得開 | 不能用，開發者模式開著也一樣：打開 Android 設定會進入唯讀主控台。要用的話，在裝置上進入維護模式（見下面），之後照解除時的規則 |
| 限制組 | 關閉，設成「一律」的項目除外。預設一律套用的是禁止回復原廠設定、禁止安全模式開機、禁止新增使用者。這一版另外不論怎麼設都會套用：禁止改日期時間、網路分享、螢幕逾時、系統語系、定位，以及禁止在 Android 設定重設網路。見[預設值](defaults.zh-TW.md#限制組) | 套用 |

**唯讀主控台、本機帳號與維護模式。** 唯讀主控台就是你在瀏覽器打開的那個 Kahlali 主控台，只是顯示在裝置畫面上。設備鎖定時，它只能看設備狀態，任何修改都要登入。本機帳號是主控台自己的帳號，存在設備上。帳號由 admin 在主控台建立（**系統 › 帳號與登入**）。`admin` 帳號什麼都能做，包括解除鎖定。`engineer` 帳號用來做維護和診斷。所有角色見[帳號與角色](https://github.com/kahlali/kahlali-sdk/blob/main/docs/zh-TW/04-rest.md#帳號與角色)。維護模式是給現場技師用的暫時狀態。設備會離開鎖定，受管應用程式會停止，直到維護結束。在裝置上怎麼進入維護模式，見下面的「在裝置上維護」。

沒有畫面的輔助程式，可以設成**背景**受管應用程式。它一樣受監督，但不會被帶到前景。我們已經在 RUBIK Pi 3 上，用發布前的 `-user` 映像和測試程式，在容器版上驗證過（見[概念](https://github.com/kahlali/kahlali-sdk/blob/main/docs/zh-TW/01-concepts.md#受管應用程式)）。前景預設是清單裡的第一個，也可以另外指定。用 `PUT /api/v1/managed` 送 `{"foreground": "<套件名>"}`，就能從清單裡選一個；送 `"none"` 表示沒有前景，送 `""` 回到清單第一個。安裝範例程式，或用 `PUT /api/v1/lock` 帶 `pkg` 鎖定，也會寫入這個設定（見 [REST 說明](https://github.com/kahlali/kahlali-sdk/blob/main/docs/zh-TW/04-rest.md#常用操作)）。整份清單存在一個系統屬性裡，含逗號最多 91 個字元，一般長度的套件名大約放得下 3 個。超過就會被拒絕（`400`、`reason: too_long`），什麼都不會改。

解除模式下，受管應用程式在每次裝置（或容器）啟動時會開一次，所以 `docker restart` 之後它會回來。要讓它一直顯示在畫面上，請鎖定。刻意的停止（`POST /api/v1/managed/stop`，需要 admin）在重新啟動後仍然有效。主控台會把它標成「已刻意停止」，旁邊有「恢復」按鈕，也可以用 `POST /api/v1/managed/resume` 恢復。要從主控台讓它離開畫面，請把它移出受管應用程式，或進入維護模式。

只有 admin 能切換鎖定。每次切換、安裝、移除都會寫進操作紀錄。同樣的操作也可以走本機 REST API（`GET/PUT /api/v1/lock`、`POST /api/v1/apps/install?then=lock`）。這些是主控台用的端點，不屬於給應用程式用的穩定 API，回應可能隨版本改變。REST 說明裡寫了[怎麼登入](https://github.com/kahlali/kahlali-sdk/blob/main/docs/zh-TW/04-rest.md#登入)和[這些呼叫要帶什麼](https://github.com/kahlali/kahlali-sdk/blob/main/docs/zh-TW/04-rest.md#其他主控台端點)。

**限制組**是鎖定時（或一律）可以套用的裝置限制，透過 Android 的 Device Owner 政策套用。例如禁止回復原廠設定、禁止安全模式開機、禁止新增使用者、禁止安裝不明來源的應用程式、禁止改日期時間、禁止調整音量、關閉相機等。每一項都有一個政策：*關閉*、*鎖定時* 或 *一律*。主控台只列出在這個平台上有作用的項目。預設值見[預設值](defaults.zh-TW.md#限制組)。

**容器裡的 Android 設定。** 設定都在主控台改。裝置上的 Android 設定首頁只留三個入口：Kahlali 主控台、應用程式、無障礙。歸主控台管的項目會變成灰色，標示「由 Kahlali 主控台管理」。連到被隱藏的頁面時，會改顯示一段 Kahlali 說明。應用程式的權限頁是唯讀的。在裝置上，Android 設定要在開發者模式開著時才打得開（**系統 › 開發與偵錯**）。要暫時看全部的 Android 設定，admin 可以在同一頁打開「顯示全部 Android 設定」。打開時要再輸入一次密碼，時間是 5–120 分鐘，預設 30 分鐘。只能在解除鎖定或維護中打開，裝置一鎖定就結束。這段期間，裝置畫面頂端會一直顯示橫幅，危險的項目會先顯示警告。開發人員選項只在這個模式出現。解除鎖定時，快速設定面板有 Kahlali 方塊，包括主控台網址、受管應用程式、網路、維護模式。它們只顯示資訊或開啟主控台，不會改任何設定。

**在裝置上維護。** 現場技師可以把鎖定中的設備帶出 kiosk。方法是在裝置畫面右上角，3 秒內連點 5 下。在容器裡，裝置畫面就是你在 scrcpy 看到的畫面。接著用本機的 `admin` 或 `engineer` 帳號登入。維護期間受管應用程式會停止，維護結束後再啟動。如果裝置畫面沒有任何輸入、主控台也沒有任何變更達 30 分鐘，維護會自動結束。這個登入畫面連錯 3 次密碼會鎖 30 秒，之後每次加倍，最多 15 分鐘。這個功能預設打開。角落連點與登入已在容器裡驗過。這一版的主控台還沒有這些設定的卡片。要修改設定或關掉這個入口，請走 REST（見[預設值](defaults.zh-TW.md#android-的確認維護與鎖定提示)）。

**鎖定時的鍵盤。** 容器啟動之後才插到主機上的 USB 鍵盤，會交給 Android 使用，設備鎖定時也一樣。這是用模擬鍵盤確認的，還沒有用實體鍵盤驗證（見[容器裡的硬體](#容器裡的硬體)）。設備鎖定時，scrcpy 照常可以用。

**時間與螢幕鎖定。** 容器的時鐘就是主機的時鐘。不論鎖定或解除，都不能在容器裡手動設定時間或立即校時，Android 設定和主控台都一樣。要改時間，請在主機上改。時區跟隨主機：在 `docker run` 加上 `-e TZ=<區域/城市>`，或把 `/etc/timezone` 掛進去。Android 設定裡的時區是唯讀的。如果在主控台改過時區，就以你的設定為準；設回主機的時區後，才會再跟隨主機。螢幕鎖定（PIN、圖形、密碼）一律不能設定，因為無人值守的裝置設了鎖，重新開機後受管應用程式會起不來。

**每日重新啟動（選用）。** **系統 › 開機與重設 › 每日重新啟動** 會在每天指定的時間重新啟動 Android 一次。預設是 04:00，再隨機延後 0–15 分鐘；開機還不到 6 小時的話，那一次就跳過。這個功能預設關閉，由 admin 打開。重新啟動前，Kahlali 會先通知受管應用程式，給它 30 秒結束。在容器裡，重新啟動 Android 會讓容器停止，再由 Docker 的 restart policy 把它啟動。所以請保留 `--restart unless-stopped`（如上面的指令），不然容器會一直停著。

## 移植 Linux 應用程式

如果你已經有一支在 Linux 上跑的 Python 程式，例如讀感測器、上報資料或提供小網頁，[移植包](https://github.com/kahlali/kahlali-porting-kit)可以把它變成受管 APK：

```sh
./kahlali-build doctor path/to/your-app                        # 0. 先檢查 Docker、amd64 支援、磁碟、網路與授權
./bin/kahlali-port-check path/to/your-app                     # 1. 哪些地方在 Android 上不能照搬、該怎麼改
./kahlali-build --accept-android-sdk-licenses path/to/your-app # 2. 只需一次：由你本人接受 Google 的 Android SDK 授權
./kahlali-build path/to/your-app                               # 3. -> dist/*.apk，再到主控台上傳並鎖定
```

第 2 步要接受 Android SDK 授權。打包容器需要 Google 的 Android SDK。我們不散布它，也絕不替你接受授權。第一次打包時，Google 的 `sdkmanager` 會完整顯示每一份授權，請你以自己的名義回答 `y`/`N`。條款也公開在 [Android Studio／SDK 條款](https://developer.android.com/studio/terms)。這只需要做一次，結果存在一個 Docker volume 裡；刪掉 volume 就會再問一次。`doctor` 會告訴你授權是否已經接受。

檢查器是純 Python，可以離線執行。我們用 Python 3.10，因為 numpy 和 OpenCV 的 Android 原生版本在這一版對齊。Qt 和「網頁＋原生 daemon」範本還在規劃中。

## 這台裝置上的 AI

社群版（容器）的模型檢查只看模型結構；實際跑模型、量 NPU 速度要在板子或手機上的原生版。原生版指的是評估映像和整合版，兩者都直接裝在設備上，和原廠驅動一起整合；在產品裡用 AI 晶片加速跑模型，只有這兩種提供（見[合作](#合作)）。這個版本裡，應用程式的 AI 推論用 CPU。主控台的 AI 頁面另外會偵測這台裝置有哪些 AI 能力。

主控台的 **AI › 平台能力** 會顯示你眼前這台裝置在本機 AI 上有哪些能力。它只回報這台裝置上偵測到的結果，不做平台之間的比較。在容器版裡，這一頁只顯示偵測到什麼，最後一張卡片的結尾寫著：「AI 晶片加速只在原生版提供；社群版（容器）的應用程式推論用 CPU，GPU 不用來推論。」裝置有 NPU 時，這段說明會先寫偵測到 NPU。

![Raspberry Pi 5 上容器版的 AI › 平台能力（照教學的設定）：NPU 無、GPU 偵測到但容器裡不用、CPU 已偵測，以及 NPU → GPU → CPU 的加速路徑](images/ai-platform.zh.png)

- **平台**卡片寫出晶片和上次偵測的時間。按 **重新偵測**（`admin`、`engineer` 帳號）會再偵測一次。
- **NPU**、**GPU**、**CPU** 三張卡片各顯示一個狀態，例如「已偵測」「無」「不可用」，有原因時會寫出原因。
- 裝置有 NPU 時，**NPU 軟體堆疊**卡片由上而下列出應用程式用到 NPU 要經過的每一層：**應用程式（推論）**、**執行環境**、**驅動服務（HAL）**、**裝置節點**、**硬體**。每一層各有狀態，看得出在哪一層斷掉，以及畫面為那一層寫出的原因。實際跑過模型之前，**應用程式（推論）**會顯示「需實測」。
- 裝置沒有 NPU 時，不畫堆疊，改顯示**加速路徑**卡片：NPU（標示「無」）→ 有可用的 GPU 時接 GPU → CPU。
- 接上外接 AI 加速卡時，會多一張**外接 AI 加速卡**卡片，顯示主機驅動的狀態：**驅動已安裝**、**驅動未安裝**或**需要重新啟動**。這張卡片跟板子本身的 NPU 分開，所以 **NPU** 卡片可能仍然顯示「無」。在容器版裡，這張卡片同樣只顯示偵測到什麼，說明跟上面那句相同。

[範例程式](https://github.com/kahlali/kahlali-sample)會跑真正的偵測模型（EfficientDet-Lite0，Apache-2.0），顯示實際用的後端和每一幀的時間。後端不能用時，會依 GPU → CPU 的順序退回。它在容器裡用 CPU 推論，所以顯示的結果不代表板子 AI 晶片的表現。

### 容器裡實測的速度

2026-12-12 我們在公開前的測試版上量了範例程式的相機偵測。推論用 CPU（XNNPACK）；範例程式不用 GPU 和 NPU。模型是 EfficientDet-Lite0（以 COCO 資料集訓練，uint8 輸入 320×320），USB 相機畫面 640×480。時間只算每張畫面的模型推論，不含擷取和繪製。數字來自範例程式的展示儀表板：打開記錄之後，範例程式每 10 秒在 logcat 記一行每張畫面的推論時間，下表是 7 個這樣的區間（合計約 70 秒）的中位數。

2026-12-16 我們在之後的測試版上重量了 Raspberry Pi 5，結果相同（一半低於約 23 毫秒、九成低於約 29 毫秒）。同時，整個流程約每秒 8 張，受相機限制：我們那顆 USB 相機每秒只送 8 張左右。

| 主機 | 容器分到的 CPU | 一半的畫面低於（p50） | 九成的畫面低於（p90） |
|---|---|---|---|
| Raspberry Pi 5 | 2 顆 | 約 23 毫秒 | 約 29 毫秒 |
| x86_64 桌機（Intel Core i9-12900K） | 4 顆 | 約 14 毫秒 | 約 20 毫秒 |

換主機、模型或相機解析度，數字都會不一樣。

範例程式的相機偵測頁上，標明使用的後端那一行，顯示的也是只算推論的時間：最近 30 張畫面的中位數，前 3 張暖身不算。要看九成的畫面低於多少，照下面的作法看記錄。

要自己看這個數字，範例程式要是受管應用程式（例如照 [Raspberry Pi 5 教學第 9 步](try-on-pi5.zh-TW.md#9-用測試圓鈕試試再換成範例程式)換成範例程式），然後在開著 adb 連線的電腦上跑：

```sh
adb -s 127.0.0.1:5555 shell setprop log.tag.CelSample DEBUG     # turn on the sample app's timing log
adb -s 127.0.0.1:5555 shell am start -n com.coreedgelab.cel.sample/.MainActivity --ez demo true   # open the demo dashboard
adb -s 127.0.0.1:5555 logcat -s CelSample | grep "inference over"   # one line every 10 s, with p50=… and p90=…
```

儀表板的相機卡右下角也會即時顯示每張的毫秒數。範例程式的相機偵測頁不記這一行，畫面上也不顯示這個數字。

## 平台

| 平台 | 形式 | 狀態 |
|---|---|---|
| RUBIK Pi 3（官方 Ubuntu 24.04 映像） | 容器 | 發布前驗證過。我們在 RUBIK Pi 3（官方 Ubuntu 24.04 映像，kernel 6.8.0-1089-qcom）上，用公開前的測試版（2026-12-04）照快速開始的步驟從零安裝，每一步都通過：安裝、首次設定、鎖定範例程式、崩潰和 ANR 後重新啟動、`docker stop` 再 `docker start` 之後仍然鎖定 |
| Raspberry Pi 5（Raspberry Pi OS，Debian 13） | 容器 | 發布前驗證過，供展示與試用。用公開前的測試版（2026-12-12）走完[在 Raspberry Pi 5 上試用](try-on-pi5.zh-TW.md)每一步都通過：首次設定、鎖定範例程式、崩潰和 ANR 後重新啟動、USB 相機與 AI 偵測、`docker stop` 再 `docker start` 之後仍然鎖定。那塊板子的作業系統、Docker 和開機選項是本來就設好的 |
| 其他有 Docker 的 arm64 Linux 主機 | 容器 | 未驗證，請跑 `host-preflight.sh` |
| x86_64 PC（Ubuntu 24.04） | 容器 | **只供試用**，不是部署平台：[在 PC 上試用 Kahlali](try-on-pc.zh-TW.md) |
| Apple silicon 的 Mac（colima） | 容器 | **只供試用**，不是部署平台：[在 Mac 上試用 Kahlali](try-on-mac.zh-TW.md) |

## 已知限制

- **沒有 Google Play／GMS**，以後也不會加。需要 Google 服務的話，請使用通過 Google 認證的硬體。
- **沒有網路定位（Wi-Fi／基地台）。** AOSP 本身沒有網路定位服務，所以收不到 GNSS 訊號的地方（例如室內）就沒有位置。這個容器也沒有 GNSS 接收器，所以完全沒有位置。
- **不能用 Android Enterprise（Google）方式註冊。** Microsoft Intune 這類透過 Android Enterprise 註冊的企業設備管理服務（EMM），需要 Google 服務。另外，Kahlali 本身就是 Device Owner，所以要當 Device Owner 的 EMM 或 MDM 目前裝不上。需要集中管理的話，請先寫信跟我們談整合（見[合作](#合作)）。
- **在板子上**（展示與試用）：arm64（RUBIK Pi 3、Raspberry Pi 5）。**在電腦上試用**：x86_64 Linux（Ubuntu 24.04）、macOS（Apple silicon，用 colima），見[入門](get-started.zh-TW.md)。x86_64 映像沒有 ARM 轉譯，只附 arm64 原生函式庫的應用程式在上面跑不起來。
- 在 16 KB 記憶體分頁的主機上（例如 Raspberry Pi 5），原生函式庫只對齊 4 KB 頁的應用程式，只能靠 Android 的頁大小相容模式執行，也可能跑不起來。Android 會先跳警告。受管應用程式已經用相容模式執行時，這個警告由 Kahlali 自己確認；其他應用程式的警告會一直等到有人按 OK。請重新編譯這類應用程式；Android Gradle Plugin 8.5.1+／NDK r28+ 預設就會對齊。`host-preflight.sh` 會提醒 16 KB 頁，[`tools/check_16k_align.py`](../tools/check_16k_align.py) 可以檢查 APK（[怎麼用](try-on-pi5.zh-TW.md#10-檢查你的-apk-是否支援-16-kb-頁)）。
- 只有軟體繪圖，不會輸出到接在主機上的螢幕（HDMI、DisplayPort）。
- 如果主機 kernel 沒有 `CONFIG_INET_DIAG_DESTROY`，網路斷掉或應用程式失去網路存取時，已開著的 TCP 連線不會被關閉，會一直卡到逾時。如果沒有 tc actions（`CONFIG_NET_ACT_BPF` 等），開發人員選項裡的下載速率限制不會生效。這兩項 `host-preflight.sh` 都會回報。RUBIK Pi 3 官方 Ubuntu 映像的 kernel 有這兩項；Raspberry Pi 5 上 Raspberry Pi OS 的 kernel 沒有。見 [Socket destroy 與 tc actions](#socket-destroy-與-tc-actions)。
- 沒有電話功能。
- 網路由主機管理。容器會讀取網路狀態，但不會改它。
- 有些功能依賴主機的 kernel 選項（熱點 NAT、流量配額、數據節省、NNAPI 共享記憶體）。`host-preflight.sh` 會列出你的主機缺什麼、會少哪些功能。
- 這不是手機 ROM。沒有消費性功能，也不打算加。

### 容器裡的硬體

這一版哪些能用、哪些沒驗證、哪些不支援，列在下面。「未驗證」就是字面上的意思：可能會動，但我們沒有在這份映像上測過，請不要當成可以用。

| | 狀態 | 說明 |
|---|---|---|
| 接在主機上的螢幕（HDMI、DisplayPort） | 不支援 | 虛擬螢幕；請用 scrcpy |
| 經 scrcpy 的觸控、滑鼠、鍵盤 | 可用 | scrcpy 預設的輸入方式（透過 adb）。打字見[用 scrcpy 打字](#用-scrcpy-打字)。`--keyboard=uhid`、`--mouse=uhid` 不支援 |
| 插在主機上的 USB 觸控螢幕、鍵盤、滑鼠 | 實體裝置未驗證 | 依設計，容器啟動之後才插上的裝置會交給 Android，**鎖定時也一樣**；啟動時已經插著的不會。這點用模擬鍵盤確認過，所以依設計可以用鍵盤操作鎖定中的設備，但還沒用實體鍵盤驗證。不想讓這些裝置進到 Android，見 [docs/running.zh-TW.md](running.zh-TW.md#命令列開機選項) 的 `androidboot.cel.input_allow` |
| 經 scrcpy 的聲音 | 可用 | scrcpy 會把聲音送到你連線用的電腦 |
| 主機的喇叭、HDMI 音訊 | 不支援 | 只有軟體音訊，不會送到主機的音效硬體 |
| 麥克風 | 不支援 | |
| USB 相機（UVC） | 在 x86_64 PC、RUBIK Pi 3 和 Raspberry Pi 5 上驗證過 | x86_64 PC（Ubuntu 24.04）：偵測得到，執行中插上也可以。RUBIK Pi 3（Ubuntu 24.04）：偵測得到。我們在主機上模擬拔掉再接回（不是真的拔線），範例程式使用相機時顯示相機已中斷，沒有崩潰；接回後約 2 秒，畫面自己恢復。Raspberry Pi 5（Raspberry Pi OS）：容器啟動前插上就偵測得到，範例程式畫出了偵測外框（2026-12-12）。其他 arm64 板子沒有驗證過，主機檢查會列出它找到的 UVC 相機。Mac 不支援。同一台主機跑多個容器時，如果某個容器裡的應用程式正在使用 USB 相機，另一個容器裡的應用程式可能打不開同一台相機；我們在 RUBIK Pi 3 上遇過，第二個容器裡的範例程式顯示相機錯誤。要在另一個容器開相機，請先停掉正在使用相機的應用程式（或那個容器） |
| 藍牙、Wi-Fi 無線電、行動網路 | 不支援 | 這些歸主機管，應用程式用主機的網路 |
| USB 序列埠轉接器（`/dev/ttyUSB*`、`/dev/ttyACM*`） | 未驗證 | |
| GPIO、板上 UART、I2C | 不支援 | 這一版沒有 |
| 動作感測器 | 不支援 | |

## 相關專案與致謝

Kahlali 建立在許多開源專案的成果上。下面列出跟 Kahlali 最接近的幾個專案：它們各自做什麼、Kahlali 用了或學到什麼、目標用途有什麼不同。這裡說的「不同」是用途和使用者不同，不是誰比較好。

| 專案 | 用途 | 授權 | 與 Kahlali 的關係 |
|---|---|---|---|
| **Android 開放原始碼專案（AOSP）** | Android 平台的開放原始碼 | 多數為 Apache-2.0 | Kahlali 以它為基礎。系統映像從 AOSP（Android 16）原始碼建置；這一版預覽的繪圖（ANGLE 跑在 SwiftShader 上）也來自 AOSP 樹。 |
| **redroid** | 在 Linux 主機的容器裡跑 Android，偏雲端用途：雲端遊戲、虛擬手機、自動化測試、一台主機跑多個實例 | Apache-2.0（依 redroid 文件聲明） | Kahlali 容器版沿用 redroid 證明可行的做法。少數原始碼檔衍生自 redroid，已在映像 NOTICE 標明；映像不含 redroid 的 binary。 |
| **LineageOS** | 社群維護、基於 Android 的免費發行版，給個人日常使用的手機與平板 | 依元件而定（Jelly：Apache-2.0） | Kahlali 內建瀏覽器以 LineageOS Jelly 為基礎，改了名稱與外觀，保留它的 NOTICE。 |
| **Waydroid** | 在一般桌面 Linux 的容器裡跑 Android，讓 Android 應用程式和 Linux 程式並用 | GPL-3.0 | 沒有共用程式碼；是同領域的相關專案。 |

**AOSP。** 沒有 Android 開放原始碼專案，就沒有 Kahlali。Kahlali 在它之上加了單一用途設備需要的系統層：受管應用程式的監督、鎖定模式、本機主控台。這一版的繪圖用 ANGLE（BSD-3-Clause，The ANGLE Project Authors）跑在 SwiftShader（Apache-2.0）上，兩者都來自 AOSP 樹。容器另外依賴 Linux kernel 的功能，例如 binderfs，讓每個容器有自己的一組 binder 裝置。

**redroid。** redroid 證明了完整的 Android 系統可以在 Docker 的一般 Linux 容器裡開機，Kahlali 容器版就是沿著這條路走的。Kahlali 現在用的是自己的容器 vendor 和啟動程式。衍生自 redroid 原始碼的部分都在映像 NOTICE 裡列明：gralloc 模組（AOSP gralloc，經 redroid 修改，再經我們修改）、framework overlay 設定值，以及 redroid 裝置設定裡的 HAL 清單。redroid 的目標是在雲端大量執行 Android 實例。Kahlali 是一台設備的系統，讓這台設備在沒人看著的時候持續執行它的應用程式。謝謝 redroid 的維護者。

**LineageOS。** LineageOS 社群多年來讓非常多款手機與平板，持續有基於 AOSP 的系統可以用。Kahlali 和 LineageOS 都基於 AOSP，服務的對象不同：LineageOS 給個人日常使用的手機與平板，Kahlali 給放在現場的設備。Kahlali 內建瀏覽器以 LineageOS Jelly（Apache-2.0）為基礎。我們改了套件名稱、配色和圖示，不使用 LineageOS 的圖示。NOTICE 保留 LineageOS 的版權，並列出我們的修改。謝謝 LineageOS 的貢獻者。

**其他。** Waydroid 在一般桌面 Linux 的容器裡跑 Android，讓人在自己的 Linux 電腦上用 Android 應用程式。Kahlali 沒有用到它的程式碼。列在這裡供對照。

映像裡每個元件和它的授權，都列在 `/system/etc/NOTICE.xml.gz` 與 `/vendor/etc/NOTICE.xml.gz`。這裡提到的專案名稱只用來指稱該專案；Kahlali 與這些專案沒有隸屬關係，也沒有獲得它們的背書。

## 名字由來

Kahlali（念法 *KAH-lah-lee*）由兩個台語詞素組成：甲 *kah* 是鱗甲，鯪鯉 *lâ-lí* 是穿山甲。這是組合出來的名字，不是既有的台語詞。教育部《[臺灣台語常用詞辭典](https://sutian.moe.edu.tw/zh-hant/su/12938/)》「鯪鯉」的釋義寫到，穿山甲全身有角質鱗甲、沒有牙齒、擅長挖土。所以 Kahlali 的穿山甲是用前肢把你的應用程式抱著，不是咬著。

在台灣遇到穿山甲時該怎麼做，農業部生物多樣性研究所野生動物急救站有說明：[發現穿山甲怎麼辦](https://www.tbri.gov.tw/WRRC/view.php?theme=web_structure&id=98)。這裡只是提供資訊連結，Kahlali 與這些機關沒有任何關係。

## 安全須知

- **這一版只發 user build 映像。** 它的行為跟正式上線的設備一樣：授權過的 adb 金鑰可以進 shell、安裝應用程式，但沒有 `adb root`。標籤是 **`1.1.0-a16-user`**，永遠指這一版；`user` 標籤會跟著每個新版移動。這一版沒有 userdebug 映像（可以 `adb root` 的那種）。映像只接受你交給它的金鑰，本身不帶任何金鑰。做不到驗證時，它寧可不啟動，也不會退回免驗證的 adb。能掌控主機 Docker 的人，就能掌控容器。
- 要在這個映像上分析自己的應用程式（Android Studio Profiler、heap dump），請安裝可偵錯（debuggable）版本，例如 Android Studio 預設建置的 debug 版。只宣告 `<profileable android:shell="true"/>` 的 release 版，只能用 Android 開放給 profileable 應用程式的部分分析功能，不包含 heap dump。
- **忘了 admin 密碼，或按了「重設 Kahlali 設定」？** 照快速開始啟動的容器，bootstrap 目錄已經掛在 `/cel/bootstrap`。這個工具跟 `host-preflight.sh` 一樣下載：`curl -fsSLO https://github.com/kahlali/kahlali-container/releases/latest/download/kahlali-bootstrap-pw.sh`。然後用 `sudo bash kahlali-bootstrap-pw.sh --dir /var/lib/kahlali/kahlali/bootstrap` 放一組一次性密碼。用它登入後，必須設定新密碼。沒掛這個目錄就啟動的容器，要先在同一個 volume 上重建，`kahlali-data` volume 會保留你的應用程式和資料。細節見 [docs/running.zh-TW.md](running.zh-TW.md#密碼重設)。
- 照範例把埠綁在 `127.0.0.1`。用 `-p` 開出去的埠會繞過 ufw 等主機防火牆。要遠端連線，請用 SSH 轉埠。主控台在這些埠上走的是明文 HTTP。
- 預覽映像用 Kahlali 社群金鑰（憑證 `O=Kahlali, CN=Kahlali Community`）簽章，不是 AOSP 測試金鑰。每一份預覽映像用的都是同一組金鑰，不能拿來代替產品自己的簽章金鑰，所以預覽映像不能直接商用。有商用客製需求，請[找我們](#合作)，簽章金鑰也在那時一起談定。自己重新簽章映像也行不通，因為這一版沒有 OS 原始碼，[LICENSE-IMAGE](../LICENSE-IMAGE)（英文，第 4 節）也不允許散布修改過的 Kahlali 元件。
- 漏洞請私下通報，見 [SECURITY.zh-TW.md](../SECURITY.zh-TW.md)。

## 合作

Kahlali 由 Hsin-Hsien Lee 發起並維護。專案頁：[https://github.com/kahlali](https://github.com/kahlali)。

- **合作，或商業部署的授權**：你的板子、你的應用程式、你的部署，請寫信到 **contact@kahlali.org**。信裡請寫設備要做什麼、用哪一塊板子和作業系統、希望 Kahlali 做什麼。有商用客製需求，請說明設備數量和板子，我們會回覆計價方式。
- **問題與 bug**：請到 [Discussions 與 issue](../SUPPORT.zh-TW.md) 公開提問，下一個人才找得到答案。**安全漏洞**請私下通報，見 [SECURITY.zh-TW.md](../SECURITY.zh-TW.md)。

信件和社群提問都不保證回應時間，預覽版也不承諾支援期，沒有固定的更新時程（[SUPPORT](../SUPPORT.zh-TW.md)、[SECURITY](../SECURITY.zh-TW.md#支援版本)）。安全通報照 [SECURITY.zh-TW.md](../SECURITY.zh-TW.md) 的方式讀取與處理，不保證修好的日期。已部署產品的支援期和回應時間，屬於商業合約的範圍。

停止維護時會公告，並公開當時能公開的部分。

一頁看完：[什麼開放、什麼另外簽約](open-and-agreement.zh-TW.md)。想先試試？[給設備商與代理商的短試用](quick-trial.zh-TW.md)。

## 授權與商標

- 工具與移植包：Apache-2.0。SDK 與範例程式：Apache-2.0 OR MIT，任選其一。每個 repo 都有自己的 `LICENSE` 與 `NOTICE`。
- 容器映像是免費的評估版二進位，不是開源。內含 Android Open Source Project 元件，各依其授權。GPL 元件附有取得對應原始碼的書面提供，連結放在每個 release。
- 映像內的 Kahlali 元件（系統代理與 web 主控台、主控台應用程式、系統 daemon）依 **[Kahlali 容器映像授權](../LICENSE-IMAGE)**（英文）提供。評估、學習、開發、展示與其他非商業用途免費，前提是不屬於商業部署。**商業部署需另行簽約**，見[聯絡方式](#合作)。「商業部署」的定義在該授權第 3 節：對外收費提供的裝置或服務，以及現場正式營運（企業、公家機關或其他組織真正上線工作的設備，非營利也算）。映像內的開源元件（AOSP、Mesa、WebView…）與我們以 Apache-2.0 公開的程式不受此限制。映像裡的清單在 `/system/etc/NOTICE.xml.gz`、`/vendor/etc/NOTICE.xml.gz`，授權本文在 `/system/etc/LICENSE-IMAGE`。
- 同意授權：容器要帶 `-e CEL_ACCEPT_LICENSE=<授權版本>`（或 `yes`）才會啟動。主控台的首次設定精靈也會顯示同一份摘要和全文連結。同意紀錄（帳號或部署者、時間、條款版本）只存在裝置的資料 volume 裡，不會傳到任何地方。新版本改了授權時，主控台會顯示改了什麼，設備照常運作。
- Kahlali 名稱、標誌、開機動畫、主控台開場動畫與預設桌布**不在**程式授權範圍內。你可以原封不動使用、整個換成自己的，或停用。未經我們書面授權，不可修改、改作或二次加工，也不可用在衍生產品上。有兩個例外。第一，介紹 Kahlali 本身的文章、教學、簡報、影片可以原樣使用標誌（不含角色），但不得暗示我們背書。第二，推出自己的產品時，可以用純文字說明產品以 Kahlali 為基礎，前提是 Kahlali 不是產品名稱的一部分，也不使用標誌或角色。見 [LICENSE-IMAGE](../LICENSE-IMAGE) 第 6 節與 [TRADEMARK.zh-TW.md](../TRADEMARK.zh-TW.md)。

Android 是 Google LLC 的商標。Kahlali 以 Android 開放原始碼專案（AOSP）為基礎。Raspberry Pi 是 Raspberry Pi Ltd 的商標。其他產品名稱（RUBIK Pi、Docker、GitHub…）僅用於指明 Kahlali 執行或搭配的硬體與軟體，屬於各自的擁有者，不表示任何隸屬或背書關係。見 [TRADEMARK.zh-TW.md](../TRADEMARK.zh-TW.md)。
