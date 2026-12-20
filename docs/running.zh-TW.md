# 執行 Kahlali 容器

[English](running.md)

這一頁是容器映像的參考資料，包括主機需求、`docker run` 選項、adb 金鑰與密碼重設。主機就是跑容器的那台機器。簡短版見[快速開始](details.zh-TW.md#快速開始)。

## 主機需求

先跑 `host-preflight.sh`。它只讀不寫：不載入模組、不寫檔、不改設定。它檢查的是執行中的 kernel，不只是 kernel 的 config。結束碼的意思是：

- `0`：可以跑。
- `1`：可以跑，但少一些功能。
- `2`：不能跑。

`--json` 會把同一份結果輸出成 JSON（`verdict`、`exit_code`、`host`、`image`、`losses`、`checks[]`）。

下面大多是 Linux kernel 的功能。你不用全部看懂。主機檢查會告訴你缺哪些、怎麼補。有兩個詞常出現。binder 是 kernel 裡的一部分，Android 的程式靠它互相溝通（IPC）。netd 是 Android 設定網路的程式。

**必要**

| 項目 | 原因 |
|---|---|
| arm64 主機 | 預覽映像是 arm64。4 KB 與 16 KB 頁都可以；64 KB 不行 |
| 或 x86_64 主機（試用） | 只用來在 PC 上試用 Kahlali，不用來部署：4 KB 頁；見[在 PC 上試用 Kahlali](try-on-pc.zh-TW.md)。Mac 在 colima VM 裡跑 arm64 映像：[在 Mac 上試用 Kahlali](try-on-mac.zh-TW.md) |
| Linux kernel ≥ 5.4 | 更舊的 kernel 開不了 Android 16 |
| binder＋binderfs | Android 的 IPC。內建，或可載入的 `binder_linux` 模組（見[額外掛載](#額外掛載)） |
| 沒有已知有問題的 binder | 部分 Ubuntu 6.8、6.11 kernel 有一個 binder bug（LSM context 沒有初始化），會讓 Android 程序隨機崩潰。kernel 用 `CONFIG_INIT_STACK_ALL_ZERO=y` 編譯時這個 bug 不會出現，所以檢查只在沒開這個選項的受影響 kernel 上判失敗（讀不到 kernel config 時回報 UNVERIFIED）。映像沒辦法繞過它；檢查會印出你這個 kernel 該怎麼做（Ubuntu 24.04：改用 HWE kernel `linux-generic-hwe-24.04`；其他：6.14 以上的 kernel，或用 `CONFIG_INIT_STACK_ALL_ZERO=y` 編的 kernel） |
| cgroup v2 含 memory controller | Android 的 task profiles |
| memfd 含 `F_SEAL_FUTURE_WRITE`、DMA-BUF system heap | 共享記憶體與圖形緩衝區 |
| namespaces；eBPF，含 cgroup 上的 eBPF（`CONFIG_BPF_SYSCALL`、`CONFIG_CGROUP_BPF`） | 容器本身；Android 的網路程式。沒有的話容器開機不會完成 |
| IPv4 **與** IPv6 的 policy routing（`CONFIG_IP_MULTIPLE_TABLES`、`CONFIG_IPV6_MULTIPLE_TABLES`；IPv6 沒有用 `ipv6.disable=1` 關掉） | Android 的網路服務（netd）啟動時會替兩者加路由規則，有一個被拒就結束：沒有網路，開機也不會完成。用 sysctl `net.ipv6.conf.all.disable_ipv6=1` 關掉 IPv6 位址沒關係 |
| netlink XFRM 與 NETFILTER（`CONFIG_XFRM_USER`、`CONFIG_NETFILTER_NETLINK`；模組也可以） | netd 啟動時兩個都會開，沒有就結束 |
| Docker、≥ 4 GB 可用磁碟 | —（檢查也認得 podman 和 LXC；這一版只支援 Docker） |

**建議。** 缺了這些，容器照樣能跑，只是少一些功能。預設指令已經打開對應的替代做法。

| 項目 | 沒有的話 |
|---|---|
| PSI（`psi=1`） | 沒有 low-memory killer daemon，改用 kernel 的 OOM killer |
| 給 netd 的 legacy iptables（含 `xt_quota2`，只有 Android Common Kernel 有） | 沒有網路分享 NAT、流量計費／配額、數據節省模式 |
| ashmem（只有 Android Common Kernel 有） | 沒有 NNAPI shared memory，不能解析 MPEG-2 |
| FUSE | 沒有 `/sdcard` 共用儲存空間 |
| 主機啟用 SELinux | Android 在沒有 SELinux 沙箱的情況下執行：服務與應用程式不受政策限制（預設指令設了 `androidboot.cel.binder_nosid=1`）。不需要為了 Kahlali 把主機改成 SELinux |
| 帶 destroy 的 socket diagnostics（`CONFIG_INET_DIAG_DESTROY`） | 網路斷掉或應用程式失去網路存取時，已開著的 TCP 連線不會被關閉，會卡到逾時 |
| tc eBPF（`CONFIG_NET_SCH_INGRESS`、`CONFIG_NET_CLS_BPF`） | 網路分享與 464XLAT 沒有 eBPF 快速路徑，沒有 DSCP 標記 |
| tc actions（`CONFIG_NET_ACT_BPF`、`CONFIG_NET_ACT_POLICE`、`CONFIG_NET_CLS_MATCHALL`） | 沒有網路下載速率限制（開發人員選項） |
| AF_KEY（`CONFIG_NET_KEY`） | 沒有網路用量統計 |
| ESP 與 XFRM 介面（或 VTI） | 沒有內建的 IKEv2／IPsec VPN |
| BPF JIT、seccomp filter | 網路路徑較慢；應用程式與媒體服務沒有系統呼叫沙箱（兩者都沒測過） |
| cgroup v2 controller：cpu、cpuset、io、pids | 容器的資源上限（`--cpus`、`--pids-limit`……）沒有作用 |
| veth、bridge 與 NAT | 預設 bridge 網路上的 `docker run -p` 不能用 |
| overlayfs | Docker 每個容器都要複製整份映像（佔更多磁碟） |
| ≥ 2 GB RAM | 應用程式比較常被結束 |
| `/proc/config.gz` 的 kernel config | Android 會讀。沒有的話由映像補一份：有掛 `/boot/config-$(uname -r)` 就用它（見[額外掛載](#額外掛載)），否則用一份最小的。兩種情況檢查都回報 `ok` |

**資源。** 上面兩張表是主機檢查會檢查的項目。下面這張表，是我們量過的值與我們的建議：

| | 數值 | 依據 |
|---|---|---|
| 映像 | 下載約 0.9 GB；磁碟上約 2.0 GB，用 Docker 的 containerd 映像儲存時約 2.9 GB | 實測（arm64）。下載的是壓縮過的內容。containerd 映像儲存（`docker info` 會顯示 `io.containerd.snapshotter.v1`；我們在 [RUBIK Pi 3](https://www.rubikpi.ai/) 的 Ubuntu 上用的 Docker 29 就是用它）會把下載的內容和解開的映像都留著，`docker image ls` 的 `DISK USAGE` 是兩者相加 |
| 可用磁碟 | 4 GB（強制）；要更新的話 8 GB | 4 GB 由檢查強制；8 GB 是*建議*：兩個映像版本加一份資料 volume 的備份 |
| RAM | 2 GB 通過檢查，4 GB 沒有提醒；我們在 8 GB 的板子上測 | RUBIK Pi 3 閒置時的記憶體用量還沒量 |
| CPU | 上面指令裡的 `--cpus 4` | 限制第一次開機時的應用程式編譯（Android 會用所有核心編譯），我們之前的測試裡這曾讓 RUBIK Pi 3 重開；板子有主動散熱的話可以拿掉。在 RUBIK 上用 Docker 還沒量 |

每一項的完整表格與原因，見[需求](details.zh-TW.md#需求)。

你要自己編主機的 kernel 嗎？例如用 Yocto 或 Buildroot。請用 [`kernel/kahlali-container.cfg`](../kernel/kahlali-container.cfg) 當 config 片段。它的段落對應上面兩張表。有時候檢查讀不到 kernel config，從執行中的 kernel 也看不出答案。這時那一項會印 `UNVERIFIED`，不影響判定。

**16 KB 頁。** 頁的大小，是 kernel 管理記憶體的單位。主機 kernel 用 16 KB 頁時（例如 [Raspberry Pi 5](https://www.raspberrypi.com/products/raspberry-pi-5/) 上的 Raspberry Pi OS），你的應用程式裡每個原生函式庫都應該 16 KB 對齊。沒對齊的話，Android 會跳警告並嘗試相容模式；有些應用程式這樣能跑，有些不能，所以不要依賴它。用 `tools/check_16k_align.py <apk>` 檢查 APK，任何裝了 Python 3.6 以上的電腦都能跑，只用標準庫（[怎麼用](try-on-pi5.zh-TW.md#10-檢查你的-apk-是否支援-16-kb-頁)）。Android Gradle Plugin 8.5.1 以上／NDK r28 以上，預設就會對齊。

### 其他 arm64 Linux 主機

我們在裝官方 Ubuntu 24.04 映像的 RUBIK Pi 3 上驗證 Kahlali，[快速開始](details.zh-TW.md#快速開始)是照它寫的；也在裝 Raspberry Pi OS 的 Raspberry Pi 5 上驗證，它有[自己的教學](try-on-pi5.zh-TW.md)。其他有 Docker 的 arm64 Linux 主機**沒有驗證過**。要試的話，映像和 `docker run` 指令都一樣。可能不同的是這幾步：

- **Docker。** 照你的發行版的方式裝 Docker Engine（Ubuntu 與 Debian：`sudo apt update && sudo apt install docker.io`），或照 [Docker 的說明](https://docs.docker.com/engine/install/)。然後讓你的使用者不用 sudo 就能跑 `docker`（[安裝後步驟](https://docs.docker.com/engine/install/linux-postinstall/)）。
- **先跑主機檢查。** `sudo sh host-preflight.sh` 在任何主機上都會檢查執行中的 kernel，並說出缺什麼。它的 `fix:` 行有 Ubuntu 或 Debian 的指令時就給指令，沒有就給一般步驟。其他發行版，請找同一個 kernel 模組或選項。完全沒有 binder 的話，就得重編 kernel（見上面的 config 片段）。
- **16 KB 頁。** 有些 arm64 板子的 kernel 用 16 KB 頁。這時主機檢查會印一行 `NOTICE`。你的應用程式裡，每個原生函式庫都應該 16 KB 對齊（見上段）。
- **時區。** `-e TZ="$(timedatectl show -p Timezone --value)"` 需要 systemd。沒有 systemd 的話，自己寫時區 ID，例如 `-e TZ=Asia/Taipei`。
- **CPU。** `--cpus` 不能超過主機的 CPU 數。板子不到 4 顆的話，請調低。
- **型號。** 型號名稱來自主機的 device tree，也就是描述板子硬體的檔案（見下面 [docker run](#docker-run) 的「型號」）。
- **硬體。** USB 相機（UVC）與[容器裡的硬體](details.zh-TW.md#容器裡的硬體)裡的其他項目，只有那張表寫驗證過的地方，才驗證過。主機檢查會在選配項目裡，列出它找到的 UVC 相機。

## docker run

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
```

- `CEL_ACCEPT_LICENSE` 是你對[映像授權](../LICENSE-IMAGE)的同意。填授權版本（`0.3`），或填 `yes`，表示同意映像隨附的那一版。填比映像裡更新的版本，容器也會啟動。有幾種情況，容器不會啟動 Android：沒有帶這個變數、值不是版本也不是 `yes`，或在還沒同意過任何授權的 volume 上填了較舊的版本。這時容器會印出授權摘要、全文在哪裡看、怎麼同意，然後在 Android 啟動前以狀態 2 結束；`docker logs kahlali` 看得到。有 `--restart unless-stopped` 時，Docker 會一直重新啟動容器，每次都印一次摘要。請先 `docker rm -f kahlali`，再帶著這個變數重新啟動。同意紀錄存在資料 volume 上（`/data/misc/cel/license/acceptance.json`，容器內只有 root 讀得到），不會傳到任何地方。新映像可能帶來新的授權版本。這時同意過舊版的 volume 照常啟動，網頁主控台會顯示改了什麼，直到 admin 同意新版為止。重建容器時，請把 `CEL_ACCEPT_LICENSE` 改成新版本。主控台的**重設 Kahlali 設定**也會清掉這份紀錄。容器緊接著會依你的 `CEL_ACCEPT_LICENSE` 再記一次。

- `-v /lib/modules:/cel/host-modules:ro` 讓容器在 binder 還沒載入時，載入主機自己的 binder 模組（見[額外掛載](#額外掛載)）。binder 已經載入或內建時，掛了也沒有影響。
- 監督與鎖定設定的預設值，以及怎麼改，見[預設值](defaults.zh-TW.md)。
- `/data` 是存放應用程式、設定與 admin 帳號的 volume。volume 是 Docker 替容器保留的儲存空間。重建容器時，例如換新映像，請沿用同一個 volume。
- `--ulimit nofile=32768:32768` 設定你用 `docker exec kahlali …` 執行的指令，最多能開幾個檔。沒有的話，會用容器 runtime 的預設值。這個值取決於主機的 Docker 設定。我們看過 Docker 26 是 1073741816，Docker 29 是 1024。值這麼大時，`screencap` 這類 Android 工具會因為 `fdsan: mmap failed: Out of memory` 失敗，因為 Android 會依這個上限，替每個程序配置一張表。`adb shell` 與 scrcpy 不受影響，因為 adbd 自己設上限。
- `--cpus 4` 限制第一次開機時的應用程式編譯。板子有主動散熱的話，可以拿掉（見[需求](details.zh-TW.md#需求)）。
- `TZ` 是主機的時區，寫成時區 ID（`Asia/Taipei`、`Europe/Berlin`）。Android 每次啟動都會套用。沒有 `TZ` 的話，用 bind mount 掛 `/etc/timezone`（`-v /etc/timezone:/etc/timezone:ro`）也可以。只掛 `/etc/localtime` 的話，只適用沒有日光節約時間的時區。有人在主控台改過時區後，就以主控台的設定為準，直到設回主機的時區。不接受 `CST-8` 這種 POSIX 規則。
- `docker restart kahlali` 照常可用。容器每次啟動，都會從 Docker 讀位址、路由與 DNS。解除模式下，受管應用程式每次啟動時會開一次，但刻意停止的除外。
- **更換容器的網路。** 請在容器停著時做：`docker stop kahlali`，再 `docker network disconnect`／`docker network connect`，然後 `docker start kahlali`。容器執行中先 `disconnect` 再 `docker network connect`，會失敗（`failed to set gateway … network is unreachable`）。容器就會一直沒有網路，直到停掉再啟動。
- **裝置名稱。** `--hostname kahlali` 是這台裝置的名稱。`-e CEL_DEVICE_NAME=<名稱>` 也可以；兩者都有時，以 `CEL_DEVICE_NAME` 為準。這個名稱會顯示在 Android 設定裡的「裝置名稱」、主控台頁首、首次設定精靈，以及 `GET /api/v1/device`（`device_name`）。主控台的登入頁顯示的則是[安裝 ID](#安裝-id)。什麼文字都可以（例如 `RUBIK-展示機`），最多 32 個字元。控制字元與引號會被拿掉。Docker 預設的 hostname 是容器 ID，`--name` 不會改到它。所以每個容器請給自己的 `--hostname`。每次啟動都會重新設定名稱，所以請在這裡改，不要在 Android 設定裡改。
- **型號。** 型號（`ro.product.model`）會顯示在 scrcpy、`adb devices -l` 這些地方。它寫的是容器所在的板子：`Container on <板子>`。`<板子>` 取自主機的 device tree（PC 上取自 DMI 的產品名稱；產品名稱沒填時取主機板名稱），縮成板子的名稱。RUBIK Pi 3 上，型號是 `Container on RUBIK Pi 3`，所以 scrcpy 顯示 `Kahlali Container on RUBIK Pi 3`。什麼都找不到時（例如沒有 `--privileged`），就只有 `Container`。要自己設定板子名稱，用 `-e CEL_PLATFORM_NAME=<名稱>`。名稱可以用 ASCII 字母、數字、空白與 `. - _ +`，最多 32 個字元；太長時，截到最後一個放得下的完整單字。`-e CEL_PLATFORM_NAME=none` 不放板子名稱。`docker logs` 會顯示用了哪個名稱（`Kahlali platform: …`），關掉時是 `Kahlali platform: (none, CEL_PLATFORM_NAME)`。
- `-e CEL_MODEL_SUFFIX=on` 也會在型號後面加一段後綴，讓你分得出好幾個容器。裝置名稱只有 ASCII 字母、數字、`.`、`_`、`-` 時，後綴就用裝置名稱（`--hostname kahlali-01` 得到 `Container on RUBIK Pi 3 · kahlali-01`）。否則，例如名稱有空白或其他字元（像 `RUBIK-展示機`），後綴用[安裝 ID](#安裝-id) 的最後 4 個字元（`Container on RUBIK Pi 3 · 2aa5`）。`off` 一律不加後綴。沒有設定這個變數（`auto`）時，依上次啟動時的開發者模式決定。在這個映像上，開發者模式明確打開時加，其他情況都不加。品牌、產品名稱、device 與 fingerprint 一律不變。
- **歡迎畫面的主控台網址。** 現場的人要用哪個位址和埠打開主控台，容器自己不知道，因為那取決於你的 `-p` 和主機的位址。所以預設歡迎畫面只說去哪裡找主控台。加上 `-e CEL_WELCOME_URL=<網址>`，歡迎畫面就會顯示這個網址和它的 QR code。例如主機位址是 192.0.2.20、用 `-p 8080:8080` 轉出主控台時，寫 `-e CEL_WELCOME_URL=http://192.0.2.20:8080/`。網址必須以 `http://` 或 `https://` 開頭，不能有空白。不符合的會被忽略，`docker logs` 會說明。`docker logs` 會顯示用了哪個網址（`Kahlali welcome screen: …`）。設成 `none` 就不顯示網址。每次啟動都會重新套用，要改請改這裡。
- `--restart unless-stopped` 跟選用的**每日重新啟動**（主控台：**系統 › 開機與重設**）也有關係。重新啟動 Android 會讓容器停止，再由 Docker 啟動。用 `--restart no` 的話，每日重新啟動之後，容器會停著。

### 額外掛載

`host-preflight.sh` 會告訴你需不需要這些。掛載是讓容器裡看得到主機上的某個檔案或目錄。

| 掛載 | 什麼時候要 |
|---|---|
| `-v /lib/modules:/cel/host-modules:ro` | binder 是還沒載入的模組；容器會載入主機自己的 `binder_linux` |
| `--mount type=bind,src=/boot/config-$(uname -r),dst=/cel/host-kconfig,readonly` | 主機沒有 `/proc/config.gz`，但有 `/boot/config-*`（檔案不存在就不要加） |

### 命令列（開機選項）

開機選項是 Android 啟動時讀的設定。在這個映像裡，它們就是容器的預設指令。映像名稱後面的參數，會**取代**整個預設指令。所以要改其中一個選項，請從映像的預設指令開始，把整串都帶上。這行會印出預設指令：

```sh
docker image inspect --format '{{join .Config.Cmd " "}}' ghcr.io/kahlali/kahlali-container:1.1.0-a16-user
```

你可以把印出來的那一行，貼在 `docker run` 指令的映像名稱後面，在那裡改選項。也可以讓 shell 來做，像下面直式螢幕的例子。不要把那一行存進變數，再傳 `$CMD`。zsh 是 macOS 預設的 shell，它不會把變數拆成多個字。Docker 收到的整行會變成一個參數，Android 就會一直重新啟動（log 裡有 `Kernel configs could not be fetched`）。下面的 `$(…)` 寫法，在 bash 與 zsh 都一樣能用。

| 選項 | 意思 |
|---|---|
| `androidboot.hardware=…` | 容器的 vendor（照預設指令的值，不要改） |
| `androidboot.cel.gpu=guest` | 軟體繪圖 |
| `androidboot.cel.display=1280x720@30` | 螢幕：`寬x高[@Hz][:dpi]`。不寫 `:dpi` 時，密度會算成讓最短邊剛好超過 600dp（1280×720 → 191，1920×1080 → 287）：任何解析度都是平板版面，返回／主畫面／最近使用鍵在工作列上、dock 旁邊。明確寫了 `:dpi` 就用它；Android 設定或 Kahlali 主控台裡的「顯示大小」會再疊在上面。 |
| `androidboot.cel.binder_nosid=1` | 主機沒有 SELinux：binder 不要求安全標籤 |
| `androidboot.cel.ashmem_memfd=1` | 主機沒有 ashmem：改用 memfd |
| `androidboot.cel.netd_no_iptables=1` | 主機沒有 legacy iptables：netd 不用 iptables 執行 |
| `androidboot.cel.net.eth=auto` | 用 Docker 給容器的位址、路由與 DNS |
| `androidboot.cel.kconfig=auto` | 主機沒有 `/proc/config.gz` 時補一份 kernel config |
| `androidboot.cel.binder_module=auto` | 需要時從 `/cel/host-modules` 載入主機的 `binder_linux` |
| `androidboot.cel.input_allow=…` | 不在預設指令裡（不想改指令的話用 `-e CEL_INPUT=…`，值的寫法一樣；命令列有寫這個選項就以命令列為準）：插在主機上的哪些輸入裝置（USB 鍵盤、滑鼠、觸控螢幕）會傳給 Android。沒有這個選項時，這個映像用 `auto`：容器啟動之後插上的每個裝置都傳，鎖定時也一樣；容器啟動時就已經插著的裝置不傳，要拔掉重插。`hotplug`＝只傳啟動之後插上的。`none`＝都不傳；`vvvv:pppp`（十六進位的 USB vendor ID 與 product ID，多個用逗號分開）＝只傳這些；寫在 `hotplug,` 後面可以同時保留熱插拔，例如 `hotplug,046d:c31c`。`all`＝全部都傳，包括啟動前就插著的和主機板自己的按鍵。ID 只能辨識裝置，不能驗證它。`docker logs kahlali 2>&1 \| grep 'input:'` 會顯示目前生效的規則與怎麼改 |

例：直式螢幕。這是預設指令，只把預設的螢幕選項換成 `androidboot.cel.display=720x1280@30`。其他選項同 [docker run](#docker-run)。

```sh
IMG=ghcr.io/kahlali/kahlali-container:1.1.0-a16-user
sudo install -d -o root -g root -m 0700 /var/lib/kahlali/kahlali/bootstrap   # an empty folder for a password reset (only root can read it)
docker run -d --name kahlali --hostname kahlali --privileged --ulimit nofile=32768:32768 --restart unless-stopped --cpus 4 \
  -p 127.0.0.1:5555:5555 -p 127.0.0.1:8080:8080 \
  -v kahlali-data:/data -v /lib/modules:/cel/host-modules:ro \
  --mount type=bind,src=/var/lib/kahlali/kahlali/bootstrap,dst=/cel/bootstrap \
  -e CEL_ADB_KEYS="$(cat ~/.android/adbkey.pub)" \
  -e TZ="$(timedatectl show -p Timezone --value)" \
  -e CEL_ACCEPT_LICENSE=0.3 \
  "$IMG" $(docker image inspect --format '{{join .Config.Cmd " "}}' "$IMG" | sed 's/androidboot\.cel\.display=[^ ]*/androidboot.cel.display=720x1280@30/')
docker inspect -f '{{join .Config.Cmd " "}}' kahlali   # the command the container got
```

## adb 金鑰

adb 是 Android 的工具，用來安裝應用程式、在設備上執行指令。每台跑 adb 的電腦都有一對金鑰，公鑰在 `~/.android/adbkey.pub`。在手機上，你是按「允許 USB 偵錯」來允許一台新電腦。容器沒有螢幕可以按，所以 adb **只接受你給它的公鑰**。沒有有效的金鑰時，`adb devices` 會顯示 `unauthorized`。它絕不會退回不驗證的 adb。沒辦法強制驗證時，容器不會啟動。

- **金鑰從哪裡來。** 下面兩種可以一起用。合併後，最多 32 把。
  - 環境變數 `CEL_ADB_KEYS`：一行一把，`adbkey.pub` 的格式；
  - 掛在 `/cel/adb_keys`：一個檔（多行），或一個放 `*.pub` 檔的目錄，例如 `--mount type=bind,src=$HOME/kahlali-keys,dst=/cel/adb_keys,readonly`。
- 每一行都會檢查是不是 adb 公鑰。其他東西，例如貼錯的私鑰，會被丟掉，不會存下來。注意 `docker inspect` 看得到你放在 `-e` 裡的內容。所以**一律只給 `.pub` 檔**。
- **每次啟動**時，`/data` 裡的金鑰清單會換成你這次給的金鑰。`CEL_ADB_KEYS=none`，而且沒有掛載，會撤銷所有金鑰。什麼都沒給的話，沿用上次啟動的金鑰。log 仍會印一行沒給金鑰的 `WARNING`，之前的金鑰照常可用。
- `docker logs kahlali 2>&1 | grep "Kahlali adb"` 顯示這次啟動，容器收了幾把金鑰（`Kahlali adb: 1 key(s) authorized.`）。沒有任何授權的金鑰時，會印 `WARNING`。一個例子是：`CEL_ADB_KEYS="$(cat …)"` 指到不存在的檔，清單變成空的，這會撤銷所有金鑰。另一個例子是：什麼都沒給，那就只有這個 volume 上之前啟動時給的金鑰能用。
- **另一台電腦的金鑰。** 主機不需要 adb。把跑 adb 那台電腦的金鑰複製過去：`scp ~/.android/adbkey.pub <user>@<host>:kahlali-adbkey.pub`。然後用 `-e CEL_ADB_KEYS="$(cat ~/kahlali-adbkey.pub)"`。
- **換金鑰。** 用環境變數的話，先 `docker rm -f kahlali`，再用新的金鑰在**同一個 volume** 上重新執行。用掛載檔的話，在主機上改檔，然後 `docker restart kahlali`。
- 這個映像（`1.1.0-a16-user`）是 user build，也就是正式上線的設備用的那種建置。授權過的金鑰可以開 shell、裝應用程式，但不能 `adb root`。這一版沒有 userdebug 映像。

**5555 埠。** adb 透過 5555 埠連到容器。Docker 只有在用 `-p` 時，才會對外開埠。除非你需要從區域網路連線，否則請保留 `-p 127.0.0.1:5555:5555`。絕對不要把它開到網際網路上。用 `-p` 開的埠，會繞過 ufw 這類主機防火牆。同一個 Docker 網路上的其他容器，不用 `-p` 也連得到 5555，但仍然需要金鑰。要遠端連線，請用 SSH 通道。

## 第一組 admin 密碼

**新 volume 第一次啟動**時，容器會產生一組隨機的一次性 admin 密碼。它只在 `docker logs` 印**一次**：

```sh
docker logs kahlali 2>&1 | grep "initial admin password"
```

用 `admin` 登入主控台。設一組新密碼（這是必要的），然後完成首次設定精靈。改密碼之後，印出來的那組就失效。它不會寫進 logcat、檔案或系統屬性。系統只保留它的雜湊值。

你也可以不讓密碼出現在 log 裡。給容器一個檔案，內容是一行 8–128 個可列印 ASCII 字元。然後把 `CEL_ADMIN_PASSWORD_FILE` 設成這個檔案在容器裡的路徑。我們刻意不提供放明文密碼的環境變數。用 `docker run` 的話，掛上這個檔案，並在 [docker run](#docker-run) 指令加兩個選項。它們是映像名稱前的最後兩行：

```sh
install -m 600 /dev/null cel_admin_pw.txt   # an empty file only you can read; then write the password into it (one line)
sudo install -d -o root -g root -m 0700 /var/lib/kahlali/kahlali/bootstrap   # an empty folder for a password reset (only root can read it)
docker run -d --name kahlali --hostname kahlali --privileged --ulimit nofile=32768:32768 --restart unless-stopped --cpus 4 \
  -p 127.0.0.1:5555:5555 -p 127.0.0.1:8080:8080 \
  -v kahlali-data:/data -v /lib/modules:/cel/host-modules:ro \
  --mount type=bind,src=/var/lib/kahlali/kahlali/bootstrap,dst=/cel/bootstrap \
  -e CEL_ADB_KEYS="$(cat ~/.android/adbkey.pub)" \
  -e TZ="$(timedatectl show -p Timezone --value)" \
  -e CEL_ACCEPT_LICENSE=0.3 \
  --mount type=bind,src="$PWD/cel_admin_pw.txt",dst=/run/secrets/cel_admin_pw,readonly \
  -e CEL_ADMIN_PASSWORD_FILE=/run/secrets/cel_admin_pw \
  ghcr.io/kahlali/kahlali-container:1.1.0-a16-user
```

用 Docker Compose 的話，同樣的事寫成 secret。Docker Compose 用一個檔案來啟動容器，不用打一長串指令。`docker compose` 是另一個套件，Ubuntu 的 `docker.io` 不含它（Ubuntu 24.04：`sudo apt install docker-compose-v2`）。下面的檔案帶了 [docker run](#docker-run) 指令的每一個選項。少了其中一個，容器可能起不來。沒有 `CEL_ACCEPT_LICENSE` 時，它只會印授權摘要。把檔案存成 `compose.yaml`，跟 `cel_admin_pw.txt` 放在一起：

```yaml
services:
  kahlali:
    image: ghcr.io/kahlali/kahlali-container:1.1.0-a16-user
    container_name: kahlali        # the name kahlali-update.sh and the commands in these docs use
    hostname: kahlali
    privileged: true
    restart: unless-stopped
    cpus: 4
    ulimits:
      nofile: 32768
    ports:
      - "127.0.0.1:5555:5555"
      - "127.0.0.1:8080:8080"
    volumes:
      - kahlali-data:/data
      - /lib/modules:/cel/host-modules:ro
      - type: bind                 # the folder for a password reset (see Password reset)
        source: /var/lib/kahlali/kahlali/bootstrap
        target: /cel/bootstrap
    environment:
      CEL_ACCEPT_LICENSE: "0.3"
      CEL_ADB_KEYS: ${CEL_ADB_KEYS:?set CEL_ADB_KEYS to your adbkey.pub}
      TZ: ${TZ:?set TZ to the host time zone}
      CEL_ADMIN_PASSWORD_FILE: /run/secrets/cel_admin_pw
    secrets: [cel_admin_pw]
volumes:
  kahlali-data:
    name: kahlali-data             # the same volume as with docker run
secrets:
  cel_admin_pw:
    file: ./cel_admin_pw.txt       # create it yourself, chmod 600; the first sign-in still requires a change
```

```sh
sudo install -d -o root -g root -m 0700 /var/lib/kahlali/kahlali/bootstrap   # an empty folder for a password reset (only root can read it)
export CEL_ADB_KEYS="$(cat ~/.android/adbkey.pub)" TZ="$(timedatectl show -p Timezone --value)"
docker compose config --quiet && docker compose up -d   # config checks the file without starting anything
docker logs kahlali 2>&1 | grep CEL_ADMIN_PASSWORD_FILE   # first admin password: from CEL_ADMIN_PASSWORD_FILE; ...
```

同時給了好幾種時，順序是：先看 bootstrap 檔（見下節），再看 `CEL_ADMIN_PASSWORD_FILE`，最後才是 log 裡的隨機密碼。這個順序只在 volume 第一次設密碼時有作用。

檔案可能讀不到，或內容不是一行 8–128 個可列印 ASCII 字元。這時檔案會被拒絕，而且**不會**設任何 admin 密碼。我們刻意不退回隨機密碼。`docker logs kahlali 2>&1 | grep CEL_ADMIN_PASSWORD_FILE` 會說明原因。把檔案改好，再重新啟動容器。下次啟動會再試一次。

## 密碼重設

主機上的 root 隨時可以放一組一次性密碼。第一次啟動前放，會取代隨機密碼。之後放，會重設 `admin` 的密碼。bootstrap 目錄 `/var/lib/kahlali/kahlali/bootstrap`，就是放密碼的地方。主機上要有 root 權限（`sudo`）、bash 和 curl。在 Mac 上，主機是 colima 的 VM：`sudo install` 和 `kahlali-bootstrap-pw.sh` 那幾行要在 VM 裡跑（`colima ssh --profile kahlali` 進去後先 `cd ~`），不是在 Mac 終端機，因為 Docker 和這個目錄都在 VM 裡。

如果容器是照[快速開始](details.zh-TW.md#快速開始)、[PC](try-on-pc.zh-TW.md)、[Raspberry Pi 5](try-on-pi5.zh-TW.md)、[Mac](try-on-mac.zh-TW.md) 教學或這一頁的 `docker run` 啟動的，這個目錄已經掛在 `/cel/bootstrap`，直接跳到下面的工具。

沒掛這個目錄就啟動的容器，要先在同一個 volume 上重建。先停掉容器，再把它改名（或用 `docker rm kahlali` 刪掉）。`docker rm` 不要加 `-v`，也不要刪 `kahlali-data` volume，你的應用程式、資料和設定都在裡面。然後把你原本的 `docker run` 指令再跑一次，選項全部照舊，再加上 `--mount` 那一行。改名保留了舊容器、原本的指令又找不到的話，`docker inspect kahlali-old` 看得到它的選項。

```sh
# only for a container started without the bootstrap mount
sudo install -d -o root -g root -m 0700 /var/lib/kahlali/kahlali/bootstrap
docker stop kahlali
docker rename kahlali kahlali-old    # keeps the old container; the kahlali-data volume stays either way
docker run ... --mount type=bind,src=/var/lib/kahlali/kahlali/bootstrap,dst=/cel/bootstrap ...   # your earlier command, plus this line
docker rm kahlali-old                # once the new container works (no -v: the volume stays)
```

```sh
# when you need it (the container may be running): you type the password; the tool does not generate or print it
curl -fsSLO https://github.com/kahlali/kahlali-container/releases/latest/download/kahlali-bootstrap-pw.sh   # once, next to host-preflight.sh
less kahlali-bootstrap-pw.sh         # read it before you run it
sudo bash kahlali-bootstrap-pw.sh --dir /var/lib/kahlali/kahlali/bootstrap
```

- 大約 5 秒內，密碼會套用到 `admin`，檔案會被刪掉。下次登入時，必須設新密碼。`admin` 已有的 session 會結束。
- 檔案必須屬於 root、權限 0600、一行、8–128 個字元。否則會被拒絕，並留在原處。原因會出現在操作紀錄與 `GET /api/v1/setup/state`（`bootstrap.last`）。
- 工具也會拒絕這些密碼：開頭或結尾有空白、含控制字元，或是出廠預設值。它的訊息是英文；`LANG` 以 `zh` 開頭時是繁體中文。用 `--lang en|zh` 可以指定語言。它的 `--adb` 模式需要 `adb root`，所以在這個 user build 映像上不能用。請在主機上用 `--dir`。
- **做過*重設 Kahlali 設定*之後**（**系統 › 開機與重設**），帳號會重新開始，admin 密碼會變成一組沒人知道的隨機值。要再登入，照上面的方式放一組一次性密碼。

## 安裝 ID

容器沒有硬體序號。所以第一次啟動時，它會產生一個**安裝 ID**：`kahlali-` 加 8 個十六進位數字，例如 `kahlali-6b5a4fb7`。這個 ID 存在 volume 裡。每次啟動都會印在 `docker logs`。它也顯示在主控台的登入頁與**系統 › 關於**。`/api/v1/device` 會以 `serial` 回傳它。`docker restart` 之後，以及在同一個 volume 上重建容器之後，它都不變。新的 volume 會拿到新的 ID。

## 已知限制

- 主機沒有 legacy iptables 時，就沒有用 iptables 的功能：網路分享 NAT、流量計費／配額、數據節省模式。
- NNAPI shared memory 與 MPEG-2 解析需要 ashmem。
- 主機 kernel 沒有 `CONFIG_INET_DIAG_DESTROY` 時，網路斷掉或應用程式失去網路存取時，已開著的 TCP 連線不會被關閉。沒有 tc actions（`CONFIG_NET_ACT_BPF` 等）時，開發人員選項裡的下載速率限制沒有作用。
- 畫面只用軟體繪製。預覽版沒有主機 GPU 加速。
- 這一版不能接實體螢幕（HDMI、DisplayPort）。容器的螢幕是虛擬的，請用 scrcpy 看。
- USB 輸入、聲音、相機與其他硬體能用到什麼程度：[容器裡的硬體](details.zh-TW.md#容器裡的硬體)。
