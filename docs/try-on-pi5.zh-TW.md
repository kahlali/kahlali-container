# 在 Raspberry Pi 5 上試用 Kahlali

[English](try-on-pi5.md)

> **這是展示和試用。** 在 [Raspberry Pi 5](https://www.raspberrypi.com/products/raspberry-pi-5/) 上，你可以看主控台、裝你的應用程式、試試監督和鎖定模式，也可以接 USB 相機試 AI 偵測。它不能直接商用，Raspberry Pi 5 上的 Kahlali 也沒有固定的更新時程（見[主要限制](../README.zh-TW.md#主要限制)）。畫面用 scrcpy 看，接在板子上的螢幕不會有畫面。

**先看這段：16 KB 記憶體分頁。** kernel 用固定大小的區塊管理記憶體，這個區塊叫做「頁」。Raspberry Pi 5 上的 Raspberry Pi OS 用 16 KB 的頁。這只影響自己帶原生函式庫的應用程式（`.so` 檔，例如 AI、影像或遊戲引擎用的）。只用 Java 或 Kotlin 寫的應用程式不受影響。如果你的應用程式裡的原生函式庫是照 4 KB 頁編的，Android 會在應用程式啟動時跳出警告，改用相容模式執行。有些應用程式在這個模式下能跑，有些不能，所以不要依賴它：請用 16 KB 對齊重新編譯（Android Gradle Plugin 8.5.1 以上、NDK r28 以上預設就會對齊）。受管應用程式的這個警告由 Kahlali 代按 OK，不會在無人值守的設備上擋住畫面；其他應用程式還是要等有人按**OK**。[第 10 步](#10-檢查你的-apk-是否支援-16-kb-頁)說明怎麼在安裝前檢查 APK。

這份教學帶你從一塊裝好 Raspberry Pi OS 的 Raspberry Pi 5 開始，到在瀏覽器裡打開 Kahlali 主控台、把範例程式鎖定在畫面上，再接上 USB 相機試 AI 偵測。主控台是管理設備用的網頁。Kahlali 跑在容器裡；容器是一個打包好的環境，由 Docker 在板子上執行。scrcpy 是把 Android 畫面顯示在電腦視窗裡的工具。adb 是 Android 的工具，用來安裝應用程式、在設備上執行指令。

## 需要準備

會用到兩台機器：跑容器的**主機**（Raspberry Pi 5），以及**你的電腦**，也就是連線用、跑 adb、scrcpy 和瀏覽器的那台。每一項都附安裝指令。已經裝好的工具，可以跳過那一行。如果主機上還跑著其他服務，要注意：有新版時，`apt install` 會順便升級套件。「版本」欄寫「實測」的，是我們用的版本，不是最低要求。

### 主機要有（Raspberry Pi 5）

- Raspberry Pi 5。我們測的是 8 GB 的型號。
- 以 Debian 13（trixie）為基礎的 Raspberry Pi OS（64 位元），用它附的 kernel。我們測的是給 Raspberry Pi 5 用的 kernel 6.18.50，用 16 KB 頁。你的帳號要能用 `sudo`。
- CPU 與記憶體：容器拿 2 顆 CPU、1.5 GB 記憶體（第 6 步的 `--cpus 2 --memory 1536m`）。這是我們測過的值，包含相機和 AI 偵測。
- 磁碟：Docker 存資料的地方至少要空出 4 GB。這是主機檢查的門檻。
- 網路：安裝過程要能連 Debian 套件庫與 `ghcr.io`。
- USB 相機（選配）：UVC 相機，也就是不用裝驅動程式就能用的那種。我們測過一台。請在啟動容器之前插上。

| 軟體 | 怎麼裝 | 版本 |
|---|---|---|
| SSH 伺服器 | 寫記憶卡時就打開：在 Raspberry Pi Imager 的 **Customisation › Remote Access** 打開 **Enable SSH**。板子已經在跑的話：`sudo raspi-config`，選 **Interface Options › SSH › Yes**。兩種做法都在 [Raspberry Pi 的說明文件](https://www.raspberrypi.com/documentation/computers/remote-access.html#ssh)。第 5、7 步要用。 | — |
| 開機選項 `cgroup_enable=memory psi=1` | 第 2 步 | — |
| Docker Engine | 第 3 步：`sudo apt update && sudo apt install docker.io`，再把你的帳號加進 `docker` 群組 | 要 cgroup v2（第 3 步會檢查）。實測：26.1.5 |
| curl | `sudo apt update && sudo apt install curl` | Debian 13 的套件 |

### 你的電腦要有（連線用的電腦）

| 軟體 | 怎麼裝 | 版本 |
|---|---|---|
| adb（Android SDK Platform-Tools） | 到[下載頁](https://developer.android.com/tools/releases/platform-tools)下載你的系統用的 Platform-Tools，並在那裡同意它的條款；Linux 要解壓並加進 `PATH`，做法見[在 PC 上試用](try-on-pc.zh-TW.md#需要準備)。macOS：`brew install --cask android-platform-tools`。確認：`adb version` | 實測：37.0.0 |
| scrcpy | Linux：照 [scrcpy 的 Linux 說明](https://github.com/Genymobile/scrcpy/blob/master/doc/linux.md)裝靜態版；那份說明把 `apt install scrcpy` 標為過時版本。macOS：`brew install scrcpy`。Windows：[scrcpy 的 Windows 說明](https://github.com/Genymobile/scrcpy/blob/master/doc/windows.md) | 實測：4.0 |
| ssh 與 scp | Linux：`sudo apt install openssh-client`。macOS：系統內附，用 `ssh -V` 確認。Windows：照 [Microsoft 的說明](https://learn.microsoft.com/windows-server/administration/openssh/openssh_install_firstuse)裝 OpenSSH Client（Windows 我們沒測過） | — |
| 瀏覽器 | 任何新版瀏覽器 | — |
| Python 3，只有檢查 APK（第 10 步）時才要 | Linux：`sudo apt install python3`。macOS：`xcode-select --install` | 3.6 以上，只用標準庫 |

我們的測試板子本來就裝好 Raspberry Pi OS 和 Docker，第 2 步的開機選項也已經設好。這幾部分我們沒有從空白的記憶卡重做一次。這頁其他每一步，都是 2026-12-20 在那塊板子上，用公開的 1.1.0 版實際做過的。

## 1. 確認板子

```sh
uname -m                                       # must print aarch64
getconf PAGESIZE                               # 16384 = 16 KB pages
tr -d '\0' < /proc/device-tree/model; echo     # Raspberry Pi 5 Model B ...
```

## 2. 打開記憶體控制器和 PSI

Android 需要 kernel 的記憶體控制器（cgroup）和記憶體壓力回報（PSI）。Raspberry Pi OS 預設兩個都是關的。先檢查：

```sh
cat /sys/fs/cgroup/cgroup.controllers   # must include memory
ls /proc/pressure                       # must include memory
```

只要有一個沒有，就在 `/boot/firmware/cmdline.txt` 那唯一一行的最後加上兩個選項，然後重新開機：

```sh
sudo cp /boot/firmware/cmdline.txt /boot/firmware/cmdline.txt.bak
sudo sed -i '1 s/$/ cgroup_enable=memory psi=1/' /boot/firmware/cmdline.txt
sudo reboot
```

這個檔必須維持一行。重開之後，再跑一次上面兩個檢查。`sed` 這行我們在檔案的副本上跑過，也確認了結果。我們板子上這兩個選項本來就設好了，所以這次沒有為了這份教學重開機。

第 4 步的主機檢查也會看這兩項。在 Raspberry Pi OS 上，它對這兩項給的修法，指的就是這個檔和這兩個選項。

## 3. 安裝 Docker

已經裝了 Docker（`docker --version` 印得出版本），就跳過 `sudo apt install -y docker.io` 這一行。這時跑 `docker version`，在版本後面看到 `permission denied` 是正常的：你的帳號還沒加進 `docker` 群組，下面會加。Pi 上已經有 docker.com 的 Docker Engine 時，再裝 `docker.io` 會因為套件衝突裝不起來。

```sh
sudo apt update
sudo apt install -y docker.io
sudo usermod -aG docker $USER
```

登出再登入，讓你的帳號不用 `sudo` 就能跑 `docker`。然後確認：

```sh
docker version --format '{{.Server.Version}}'    # prints the Docker Engine version
docker info --format '{{.CgroupVersion}}'        # must print 2
```

## 4. 檢查主機（唯讀，不改任何東西）

```sh
curl -fsSLO https://github.com/kahlali/kahlali-container/releases/latest/download/host-preflight.sh
less host-preflight.sh            # read it before you run it
sudo sh host-preflight.sh         # 0 = ready, 1 = ready with reduced features, 2 = cannot run
```

主機檢查只讀不寫，會列出缺什麼、怎麼補。在我們的板子上，結束碼是 **1**，另外有一行 16 KB 頁的 `NOTICE`。Raspberry Pi OS 的 kernel 少了幾個 Android 專用的選項，所以映像會自動改用替代做法。少掉的功能如下：

| 缺少 | 影響 |
|---|---|
| legacy `ip_tables` 和 `xt_quota2` | 網路分享 NAT、數據用量統計與配額、數據節省 |
| ashmem（主線 Linux 5.18 起移除） | NNAPI 共享記憶體、MPEG-2 解析（改用 memfd） |
| `CONFIG_INET_DIAG_DESTROY` | 網路斷掉或應用程式失去網路存取時，已開著的 TCP 連線不會被關閉，會卡到逾時 |
| tc actions，`CONFIG_NET_ACT_BPF` 等 | 開發人員選項裡的下載速率限制不會生效 |
| 主機沒有 SELinux（Raspberry Pi OS 用 AppArmor） | Android 的 SELinux 沙箱不生效（在任何主機上容器內都不生效，見 [SECURITY.zh-TW.md](../SECURITY.zh-TW.md)） |

如果檢查說記憶體控制器或 PSI 沒開，回到第 2 步。

## 5. 準備 adb 金鑰

adb 只接受你交給容器的公鑰。你會在另一台電腦上跑 adb，所以要把那台的公鑰複製到板子上。這裡的 `scp` 和第 7 步的通道，都經過板子的 SSH 伺服器（見[需要準備](#需要準備)）。在有 adb 的那台電腦上跑：

```sh
adb start-server                  # creates ~/.android/adbkey.pub
scp ~/.android/adbkey.pub <user>@<the board>:kahlali-adbkey.pub   # lands in your home directory on the board
```

## 6. 先讀映像授權，再執行 Kahlali

映像用於評估、學習、開發和展示是免費的。如果要用在你販售、出租或收費的產品與服務上，或在現場正式營運，就需要另外簽約。請先讀 [LICENSE-IMAGE](../LICENSE-IMAGE)。`-e CEL_ACCEPT_LICENSE=0.3` 表示你同意它的第 0.3 版。沒帶的話，Android 不會啟動：容器會印出授權摘要然後結束，Docker 會一再重新啟動它。同意紀錄只存在資料 volume `kahlali-data` 裡，不會傳到任何地方。volume 是 Docker 替容器保留的儲存空間。

在板子上跑：

```sh
sudo install -d -o root -g root -m 0700 /var/lib/kahlali/kahlali/bootstrap   # an empty folder for a password reset (only root can read it)
docker run -d --name kahlali --hostname kahlali --privileged --ulimit nofile=32768:32768 --restart unless-stopped \
  --cpus 2 --memory 1536m \
  -p 127.0.0.1:5555:5555 -p 127.0.0.1:8080:8080 \
  -v kahlali-data:/data -v /lib/modules:/cel/host-modules:ro \
  --mount type=bind,src=/var/lib/kahlali/kahlali/bootstrap,dst=/cel/bootstrap \
  -e CEL_ADB_KEYS="$(cat ~/kahlali-adbkey.pub)" \
  -e TZ="$(timedatectl show -p Timezone --value)" \
  -e CEL_ACCEPT_LICENSE=0.3 \
  ghcr.io/kahlali/kahlali-container:1.1.0-a16-user
```

- `--privileged` 讓容器裡的 Android 能用主機的裝置和它需要的 kernel 功能，例如 binder 和網路設定。這也代表容器可以完全掌控主機，所以只在評估用的主機上跑（見 [SECURITY.zh-TW.md](../SECURITY.zh-TW.md)）。
- `--cpus 2 --memory 1536m` 是我們在 Raspberry Pi 5 上測過的資源。
- `--mount …,dst=/cel/bootstrap` 把 `sudo install` 那行建的空資料夾交給容器，只有 root 讀得到。忘了 admin 密碼，或在主控台按了「重設 Kahlali 設定」之後，要靠它重新登入（見[密碼重設](running.zh-TW.md#密碼重設)）。在那之前它都是空的。
- `-e TZ=…` 讓 Android 用板子的時區。`--hostname kahlali` 是主控台顯示的裝置名稱。
- 所有選項見 [docs/running.zh-TW.md](running.zh-TW.md)。

確認容器收到你的金鑰：

```sh
docker logs kahlali 2>&1 | grep "Kahlali adb"   # Kahlali adb: 1 key(s) authorized.
```

這行如果有 `WARNING`，adb 會拒絕你的電腦。檢查 `$(cat …)` 的路徑，跑 `docker rm -f kahlali`，再跑一次上面的指令。

新 volume 第一次啟動，會比之後慢，因為 Android 要先編譯一次應用程式。在我們的板子上，約 42 秒開完機，再過幾秒主控台就有回應。之後 `docker stop` 再啟動，約 11 秒。

## 7. 取得第一組密碼並登入

```sh
docker logs kahlali 2>&1 | grep "initial admin password"
```

密碼只在新 volume 第一次啟動時印一次。主控台和 adb 只聽板子的 `127.0.0.1`。要從另一台電腦用，在那台電腦上開一條 SSH 通道，並保持開著：

```sh
ssh -N -L 8080:127.0.0.1:8080 -L 5555:127.0.0.1:5555 <user>@<the board>
```

在那台電腦上打開 <http://127.0.0.1:8080>，用 `admin` 和這組密碼登入。設定新密碼（這是必要的），然後完成設定精靈。精靈的授權步驟會顯示你已經用 `CEL_ACCEPT_LICENSE` 同意過授權。做完精靈進到主控台，總覽的記憶體卡可能是黃色的「注意」（我們看到 92%，1.38 G／1.50 G）。在第 6 步 1.5 GB 的上限下，這是預期會看到的值，當時應用程式也沒有被結束。這個上限是我們跑展示用的設定，不是替你自己的應用程式估的容量。之後如果忘了密碼，或在主控台按了「重設 Kahlali 設定」，見[密碼重設](running.zh-TW.md#密碼重設)。需要的資料夾在第 6 步已經掛好了。

## 8. 確認可以用

在開著 SSH 通道的那台電腦上：

```sh
adb connect 127.0.0.1:5555
adb -s 127.0.0.1:5555 shell getprop sys.boot_completed    # 1 = boot completed
adb -s 127.0.0.1:5555 shell getprop ro.product.cpu.abi    # arm64-v8a
```

要看畫面，跑 `scrcpy -s 127.0.0.1:5555`。

## 9. 用測試圓鈕試試，再換成範例程式

1. 第 7 步的設定精靈做完，設備就鎖定在全螢幕網頁和內建的展示頁上。網頁出現前，畫面可能先黑一下；我們的板子上，按下精靈的確定後約 6 秒內網頁就出來了。橘色測試圓鈕的選單裡也有「解除鎖定」，要離開鎖定就用它（[畫面長怎樣](../README.zh-TW.md#鎖定之後的畫面)）。在設備畫面上點橘色測試圓鈕，選「結束程序」。網頁關掉後，Kahlali 會把它拉回來。再打開圓鈕一次，選「讓它卡住」，然後點一下網頁。Android 會判定網頁沒有回應，Kahlali 把它拉回來，不跳 Android 的對話框。
2. 第 11 步的相機要用範例程式。在主控台到**應用 › 受管應用程式**，在**範例程式**卡按**改用範例程式（取代網頁）**，再按**確定**。設備維持鎖定，畫面換成範例程式。
3. 在範例程式裡打開「自我修復」，按「故意崩潰」，再按「執行」確認。應用程式結束後，Kahlali 會重新啟動它。在我們的板子上，一秒內就有新的行程在跑。
4. 要在範例程式裡試卡住的話（ANR，也就是應用程式沒有回應），在同一頁按「故意卡住（ANR）」，按「執行」確認，然後在 20 秒內點一下畫面。Android 這時會判定應用程式沒有回應，Kahlali 會重新啟動它，不跳 Android 的對話框。在我們的板子上，按「執行」後約 6 秒應用程式就回來了。

要換回網頁，在**網頁（全螢幕）**卡按**改用網頁（取代範例程式）**。你自己的 APK 可以取代網頁或範例程式，見[快速開始第 5 步](details.zh-TW.md#快速開始)。

## 10. 檢查你的 APK 是否支援 16 KB 頁

在任何裝了 Python 3.6 以上的電腦上，從這個 repo 下載 [`tools/check_16k_align.py`](../tools/check_16k_align.py)，對你的 APK 跑。它只用 Python 標準庫：

```sh
curl -fsSLO https://raw.githubusercontent.com/kahlali/kahlali-container/main/tools/check_16k_align.py
python3 check_16k_align.py your-app.apk    # 0 = aligned, 1 = not aligned (each problem is printed as FAIL)
```

- `0`：APK 裡每個原生函式庫都對齊 16 KB 頁，或是 APK 裡沒有原生函式庫。
- `1`：應用程式要重新編譯。每一行 `FAIL` 指出一個函式庫：可能是它的區段只對齊 4 KB（`p_align 0x1000`），也可能是它在 APK 裡的位置不是 16 KB 的倍數。

我們試過一支過不了這個檢查的 APK。Android 裝得上，會「using page size compatible mode」執行它。用手打開時跳出警告，說這個應用程式「isn't 16 KB compatible」，按**OK**之後就跑起來了。把它設成受管應用程式、切到鎖定模式之後，警告就沒再出現：當掉被 Kahlali 拉回來時沒有，`docker stop` 再 `docker start` 之後也沒有。Kahlali 只替受管應用程式代按 OK，而且只在 Android 已經用相容模式執行它的時候。Android 對這個模式的說明：[Support 16 KB page sizes](https://developer.android.com/guide/practices/page-sizes)（英文）。

## 11. 接 USB 相機試 AI 偵測

請在 `docker run`（第 6 步）之前，把相機插到板子上。主機檢查會在選配項目裡列出它，寫成 `UVC cameras`。在 Raspberry Pi 5 上，容器執行中才插相機，我們沒有試過。

在範例程式裡打開「相機＋AI 偵測」。你會看到相機畫面、模型偵測到的物件外框、每一類的數量，以及使用的後端和它的時間。角落的標籤寫著 **實機 · USB 相機**。

角落的 FPS 是整個流程每秒處理幾張畫面，包括等相機、縮放、推論和畫框。在我們的板子上大約是 8 FPS，這是相機的上限：我們那顆 USB 相機每秒只送 8 張左右，換相機可能不同。

「使用的後端（推論時間：最近 30 張畫面的中位數）」那一行只算模型推論，不含等相機和畫框，所以比 FPS 換算出來的快得多。頁面打開後，前 3 張當暖身不算；收滿 30 張之前會寫「量測中，要收 30 張畫面…」，之後隨新畫面更新，顯示最近 30 張的中位數。預覽右上的「推論」是當下這一張的時間。照第 6 步讓容器分到 2 顆 CPU，一半的畫面低於約 23 毫秒，九成低於約 29 毫秒（EfficientDet-Lite0，uint8 輸入 320×320，用 CPU；[怎麼量的](details.zh-TW.md#容器裡實測的速度)）；主機上同時跑別的程式時會高一點，我們看過 24 到 26 毫秒。容器裡的 AI 一律用 CPU，不會用到板子的 GPU。

離開這一頁時，應用程式會關掉相機。同一塊板子上，一次只能有一個容器使用相機。

## 已知限制

- 這是展示和試用。不能直接商用，也沒有固定的更新時程。
- 原生函式庫只對齊 4 KB 頁的應用程式，只能靠 Android 的相容模式執行，也可能根本跑不起來（見這頁開頭）。
- 畫面只用軟體繪製。接在板子上的螢幕不會有畫面。螢幕是虛擬的，請用 scrcpy 看。
- 應用程式用 CPU 做 AI 推論。就算板子接了 AI 加速卡，容器也不會用它；AI 晶片加速只在直接裝在設備上的評估映像和整合版提供（見[邊緣 AI](../README.zh-TW.md#邊緣-ai)）。
- 第 4 步主機檢查列出的功能缺口。
- 沒有 Google Play／GMS。

## 停止與移除

```sh
docker stop kahlali                  # stop (apps and settings stay in the kahlali-data volume)
docker start kahlali                 # start again
docker rm -f kahlali                 # remove the container (the volume stays)
docker volume rm kahlali-data        # delete apps, settings and the admin account too: cannot be undone
sudo rm -r /var/lib/kahlali/kahlali     # delete the password-reset folder from step 6 too
sudo rmdir /var/lib/kahlali             # and its empty parent folder (skip if other containers on this host use it)
docker image rm ghcr.io/kahlali/kahlali-container:1.1.0-a16-user   # delete the image too (docker pull brings it back)
```

在我們的板子上，`docker stop` 再 `docker start` 之後，回來的是同一支應用程式，而且仍然鎖定。

## 疑難排解

| 狀況 | 怎麼做 |
|---|---|
| 主機檢查說記憶體控制器或 PSI 沒開 | 做第 2 步，然後重新開機。 |
| 容器一啟動就停，或一直重新啟動 | `docker logs kahlali`。如果印的是授權摘要，代表沒帶 `-e CEL_ACCEPT_LICENSE=0.3` 或值不對。 |
| `docker: permission denied` | 第 3 步 `usermod -aG docker` 之後還沒登出再登入。 |
| 找不到「initial admin password」那行 | 這不是新 volume：密碼在它第一次啟動時就印過了。忘了的話見[密碼重設](running.zh-TW.md#密碼重設)。 |
| 主控台打不開 | 在板子上 `curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8080` 要印 `200`。不是的話等它開完機（第 8 步）。在另一台電腦上，確認 SSH 通道還開著。 |
| 8080 或 5555 已經被佔用（`docker run` 顯示 `address already in use`） | 只改 `-p` 左邊的數字，例如 `-p 127.0.0.1:18080:8080`。然後開 `http://127.0.0.1:18080`，SSH 通道兩邊也用同一個數字：`-L 18080:127.0.0.1:18080`。改的是 5555 的話，例如改成 15555，通道也照樣改，第 8 步的 `adb connect`、`adb -s`、`scrcpy -s` 也要換成 `127.0.0.1:15555`。 |
| `adb` 顯示 `unauthorized` | `docker logs kahlali 2>&1 \| grep "Kahlali adb"`：有 `WARNING` 就是金鑰沒送進去。否則是你給容器的金鑰不是跑 adb 那台電腦的。用正確的金鑰重建容器（`docker rm -f kahlali`，再做一次第 6 步）；`kahlali-data` 裡的資料會保留。 |
| 應用程式跳出「`This app isn't 16 KB compatible`」 | 它的原生函式庫只對齊 4 KB 頁。受管應用程式的這個警告由 Kahlali 代按 OK；其他應用程式要等有人按**OK**。不管哪一種，都請用第 10 步檢查，然後重新編譯。 |
| 相機頁沒有畫面 | 相機要在容器啟動前插上，而且不能有別的容器正在用它。`sudo fuser /dev/video0` 看不到容器裡的程式；要查有沒有程式開著相機，在板子上跑 `sudo find /proc/[0-9]*/fd -lname '/dev/video*' 2>/dev/null`。有印出任何一行，就是有程式開著它；先停掉其他 Kahlali 容器。 |

Raspberry Pi 是 Raspberry Pi Ltd 的商標。Android 是 Google LLC 的商標。其他名稱僅用於指明所指的軟硬體，不表示任何合作或背書關係。見 [TRADEMARK.zh-TW.md](../TRADEMARK.zh-TW.md)。

Raspberry Pi is a trademark of Raspberry Pi Ltd.
