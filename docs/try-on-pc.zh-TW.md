# 在 PC 上試用 Kahlali：x86_64 Linux（Ubuntu 24.04）

> **這是試用和開發環境。** 在 PC 上，你可以看主控台、裝你的應用程式，試試監督和鎖定模式。它不是部署平台。Kahlali 能在 PC 上跑，不代表 x86 板子可以拿到現場用。要在板子上跑，見[入門](get-started.zh-TW.md#在板子上跑)。畫面用 scrcpy 看，接上的螢幕不會有畫面。

這份教學帶你從一台裝了 Ubuntu 24.04 的 x86_64 電腦開始，一直到在瀏覽器裡打開 Kahlali 主控台。主控台是管理設備用的網頁。Kahlali 跑在容器裡；容器是一個打包好的環境，由 Docker 在你的電腦上執行。scrcpy 是把 Android 畫面顯示在電腦視窗裡的工具。adb 是 Android 的工具，用來安裝應用程式、在設備上執行指令。

## 需要準備

會用到兩台機器，也可以是同一台：跑容器的**主機**（就是這台 PC），以及**你的電腦**，也就是連線用、跑 adb、scrcpy 和瀏覽器的那台。每一項都附安裝指令。已經裝好的工具，可以跳過那一行。如果主機上還跑著其他服務，要注意：有新版時，`apt install` 會順便升級套件。「版本」欄寫「實測」的，是我們用的版本，不是最低要求。

### 主機要有（這台 PC）

- x86_64 電腦，Ubuntu 24.04 LTS，Ubuntu generic kernel（`uname -r` 結尾是 `-generic`）。我們測的是 Ubuntu 24.04.5、kernel 6.8.0-149-generic。你的帳號要能用 `sudo`。
- CPU 與記憶體：容器拿 4 顆 CPU、3 GB 記憶體（第 5 步的 `--cpus 4 --memory 3g`）。這是我們測過的值。電腦在原本跑的東西之外，要再空得出這麼多。
- 磁碟：Docker 存資料的地方至少要空出 4 GB。這是主機檢查的門檻。x86_64 映像拉下來後約佔 3.1 GB（實測）。如果打算更新，我們建議空出 8 GB，因為更新會保留上一版映像。
- 網路：安裝過程要能連 Ubuntu 套件庫與 `ghcr.io`。

| 軟體 | 怎麼裝 | 版本 |
|---|---|---|
| Docker Engine | 第 2 步：`sudo apt update && sudo apt install docker.io`，再把你的帳號加進 `docker` 群組。docker.com 的 Docker Engine 也可以。 | 要 cgroup v2（第 2 步會檢查）。實測：29.9 |
| curl | `sudo apt update && sudo apt install curl` | Ubuntu 24.04 的套件 |
| SSH 伺服器，只有 adb 在另一台電腦時才要 | `sudo apt update && sudo apt install openssh-server` | Ubuntu 24.04 的套件 |
| binder 模組，只有第 3 步說缺少時才要 | `sudo apt update && sudo apt install linux-modules-extra-$(uname -r)` | 要跟執行中的 kernel 一致，指令會自己選 |

### 你的電腦要有（連線用的電腦，可以就是這台 PC）

| 軟體 | 怎麼裝 | 版本 |
|---|---|---|
| adb（Android SDK Platform-Tools） | 到[下載頁](https://developer.android.com/tools/releases/platform-tools)下載你的系統用的 Platform-Tools，並在那裡同意它的條款。Linux 要解壓並加進 `PATH`（指令在下面）。macOS 也可以用 `brew install --cask android-platform-tools`。確認：`adb version` | 實測：37.0.0 |
| scrcpy | Linux：照 [scrcpy 的 Linux 說明](https://github.com/Genymobile/scrcpy/blob/master/doc/linux.md)裝靜態版；那份說明把 `apt install scrcpy` 標為過時版本。macOS：`brew install scrcpy`。Windows：[scrcpy 的 Windows 說明](https://github.com/Genymobile/scrcpy/blob/master/doc/windows.md) | 實測：4.0 |
| 瀏覽器 | 任何新版瀏覽器 | — |
| ssh 與 scp，只有 adb 在另一台電腦時才要 | Linux：`sudo apt install openssh-client`。macOS：系統內附，用 `ssh -V` 確認。Windows：照 [Microsoft 的說明](https://learn.microsoft.com/windows-server/administration/openssh/openssh_install_firstuse)裝 OpenSSH Client（Windows 我們沒測過） | — |

Linux 上下載完 Platform-Tools 之後：

```sh
sudo apt update && sudo apt install unzip
unzip ~/Downloads/platform-tools-latest-linux.zip -d ~               # creates ~/platform-tools
echo 'export PATH="$HOME/platform-tools:$PATH"' >> ~/.bashrc         # open a new terminal afterwards
```

其他 Linux 發行版、其他 Ubuntu 版本，以及 Windows（含 WSL），我們都沒拿來當主機測過。

## 1. 確認電腦

```sh
uname -m          # must print x86_64
uname -r          # must end in -generic
```

## 2. 安裝 Docker

已經裝了 Docker（`docker version` 有回應），就跳過 `sudo apt install -y docker.io` 這一行。電腦上已經有 docker.com 的 Docker Engine 時，再裝 `docker.io` 會因為套件衝突裝不起來。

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

## 3. 檢查主機（唯讀，不改任何東西）

```sh
curl -fsSLO https://github.com/kahlali/kahlali-container/releases/latest/download/host-preflight.sh
less host-preflight.sh            # read it before you run it
sudo sh host-preflight.sh         # 0 = ready, 1 = ready with reduced features, 2 = cannot run
```

主機檢查只讀不寫，會列出缺什麼、怎麼補。在 Ubuntu 24.04 的 generic kernel 上，我們得到 **1**。原因是 Ubuntu 的 kernel 少了幾個 Android 專用的選項，所以映像會自動改用替代做法。少掉的功能如下：

| 缺少 | 影響 |
|---|---|
| `xt_quota2`（只有 Android Common Kernel 有） | 網路分享 NAT、數據用量統計與配額、數據節省 |
| ashmem（主線 Linux 5.18 起移除） | NNAPI 共享記憶體、MPEG-2 解析（改用 memfd） |
| `CONFIG_INET_DIAG_DESTROY`（如果主機 kernel 沒有） | 網路斷掉或應用程式失去網路存取時，已開著的 TCP 連線不會被關閉，會卡到逾時 |
| tc actions，`CONFIG_NET_ACT_BPF` 等（如果主機 kernel 沒有） | 開發人員選項裡的下載速率限制不會生效 |
| 主機沒有 SELinux（Ubuntu 用 AppArmor） | Android 的 SELinux 沙箱不生效（在任何主機上容器內都不生效，見 [SECURITY.zh-TW.md](../SECURITY.zh-TW.md)） |

- binder 是 Linux kernel 裡的一部分，Android 的程式靠它互相溝通。檢查回報缺 binder 模組的話，跑 `sudo apt update && sudo apt install linux-modules-extra-$(uname -r)`，再跑一次檢查。
- 「Ubuntu 6.8/6.11 binder bug」那一項必須是 `ok`。在 generic kernel 上就是 `ok`。如果是 `MISSING`，見[疑難排解](#疑難排解)。

## 4. 準備 adb 金鑰

adb 只接受你交給容器的公鑰。在要跑 adb 的那台電腦上，跑一次這個指令：

```sh
adb start-server                  # creates ~/.android/adbkey.pub
```

如果 adb 跑在另一台電腦上，跑容器的這台就不用裝 adb，也不會有 `~/.android`。這時要先把那台的公鑰複製過來。這裡的 `scp` 和第 6 步的通道，都需要這台 PC 上的 SSH 伺服器（見[需要準備](#需要準備)）。在有 adb 的那台電腦上跑：

```sh
scp ~/.android/adbkey.pub <user>@<這台電腦>:kahlali-adbkey.pub   # 放到這台的家目錄
```

然後在第 5 步，改用 `-e CEL_ADB_KEYS="$(cat ~/kahlali-adbkey.pub)"`，取代 `~/.android/adbkey.pub` 那一行。

## 5. 先讀映像授權，再執行 Kahlali

映像用於評估、學習、開發和展示是免費的。如果要用在你販售、出租或收費的產品與服務上，或在現場正式營運，就需要另外簽約。請先讀 [LICENSE-IMAGE](../LICENSE-IMAGE)。`-e CEL_ACCEPT_LICENSE=0.3` 表示你同意它的第 0.3 版。沒帶的話，Android 不會啟動。容器會印出授權摘要，然後結束。因為有 `--restart unless-stopped`，Docker 會一再重新啟動它，每次都再印一次摘要。要修正，先 `docker rm -f kahlali`，再帶上這個變數重跑一次指令。同意紀錄只存在這個資料 volume 裡，不會傳到任何地方。volume 是 Docker 替容器保留的儲存空間，這裡叫 `kahlali-data`。

```sh
sudo install -d -o root -g root -m 0700 /var/lib/kahlali/kahlali/bootstrap   # an empty folder for a password reset (only root can read it)
docker run -d --name kahlali --hostname kahlali --privileged --ulimit nofile=32768:32768 --restart unless-stopped \
  --cpus 4 --memory 3g \
  -p 127.0.0.1:5555:5555 -p 127.0.0.1:8080:8080 \
  -v kahlali-data:/data -v /lib/modules:/cel/host-modules:ro \
  --mount type=bind,src=/var/lib/kahlali/kahlali/bootstrap,dst=/cel/bootstrap \
  -e CEL_ADB_KEYS="$(cat ~/.android/adbkey.pub)" \
  -e TZ="$(timedatectl show -p Timezone --value)" \
  -e CEL_ACCEPT_LICENSE=0.3 \
  ghcr.io/kahlali/kahlali-container:1.1.0-a16-user
```

- `--privileged` 讓容器裡的 Android 能用主機的裝置和它需要的 kernel 功能，例如 binder 和網路設定。這也代表容器可以完全掌控主機，所以只在評估用的主機上跑（見 [SECURITY.zh-TW.md](../SECURITY.zh-TW.md)）。
- `-v /lib/modules:/cel/host-modules:ro` 讓容器載入主機自己的 binder 模組。
- `--mount …,dst=/cel/bootstrap` 把 `sudo install` 那行建的空資料夾交給容器，只有 root 讀得到。忘了 admin 密碼，或在主控台按了「重設 Kahlali 設定」之後，要靠它重新登入（見[密碼重設](running.zh-TW.md#密碼重設)）。在那之前它都是空的。
- `-e TZ=…` 讓 Android 用主機的時區。
- `--hostname kahlali` 是 Android 設定與主控台顯示的裝置名稱。
- `--ulimit nofile=32768:32768` 讓你用 `docker exec` 執行的 Android 工具（例如 `screencap`）有合理的開檔數上限。不帶的話，可能出現 `fdsan: mmap failed: Out of memory`。
- `--cpus 4 --memory 3g` 是我們測過的資源。其他值我們沒測過。
- 所有選項見 [docs/running.zh-TW.md](running.zh-TW.md)。

確認容器收到你的金鑰：

```sh
docker logs kahlali 2>&1 | grep "Kahlali adb"   # Kahlali adb: 1 key(s) authorized.
```

這行如果有 `WARNING`，adb 會拒絕你的電腦。先檢查 `$(cat …)` 的路徑。改好後，跑 `docker rm -f kahlali`，再跑一次上面的指令。volume 會保留。

新 volume 第一次啟動，會比之後慢，因為 Android 要先編譯一次應用程式。在我們的測試 PC 上，這花了約 30 秒。`docker logs` 不會說什麼時候開完機。第 7 步會檢查：`sys.boot_completed` 印出 `1`。

## 6. 取得第一組密碼並登入

```sh
docker logs kahlali 2>&1 | grep "initial admin password"
```

密碼只在新 volume 第一次啟動時印一次。系統只保留它的雜湊值。打開 <http://127.0.0.1:8080>，用 `admin` 和這組密碼登入。設定新密碼（這是必要的），然後完成設定精靈。精靈的授權步驟會顯示你已經用 `CEL_ACCEPT_LICENSE` 同意過授權。之後如果忘了密碼，或在主控台按了「重設 Kahlali 設定」，見[密碼重設](running.zh-TW.md#密碼重設)。需要的資料夾在第 5 步已經掛好了。

主控台和 adb 只聽這台電腦的 `127.0.0.1`，所以其他電腦不能直接連。要從另一台電腦連，開一條 SSH 通道，並保持開著：

```sh
ssh -N -L 8080:127.0.0.1:8080 -L 5555:127.0.0.1:5555 <user>@<這台電腦>
```

然後在那台電腦上用 `http://127.0.0.1:8080` 和 `127.0.0.1:5555`。

## 7. 確認可以用

```sh
adb connect 127.0.0.1:5555
adb -s 127.0.0.1:5555 shell getprop sys.boot_completed    # 1 = boot completed
adb -s 127.0.0.1:5555 shell getprop ro.product.cpu.abi    # x86_64
```

要看畫面，跑 `scrcpy -s 127.0.0.1:5555`。設定精靈做完，設備就鎖定在全螢幕網頁和內建的展示頁上。點頁面上的橘色測試圓鈕，選「結束程序」或「讓它卡住」，看 Kahlali 把網頁拉回來（[畫面長怎樣](../README.zh-TW.md#鎖定之後的畫面)）。接下來，照[快速開始第 5 步](details.zh-TW.md#快速開始)，換成你自己的應用程式。

## 已知限制

- 這是試用和開發環境，不是部署平台。
- x86_64 映像沒有 ARM 轉譯。只附 arm64 原生函式庫的應用程式，在這裡跑不起來。
- 畫面只用軟體繪製，沒有 GPU 加速。接在電腦上的螢幕不會有畫面。螢幕是虛擬的，請用 scrcpy 看。
- 這份教學還沒涵蓋 USB 相機。
- 主機檢查列出的功能缺口（網路分享 NAT、數據用量統計、NNAPI 共享記憶體、SELinux 沙箱）。
- 沒有 Google Play／GMS。

## 停止與移除

```sh
docker stop kahlali                  # stop (apps and settings stay in the kahlali-data volume)
docker start kahlali                 # start again
docker rm -f kahlali                 # remove the container (the volume stays)
docker volume rm kahlali-data        # delete apps, settings and the admin account too: cannot be undone
sudo rm -r /var/lib/kahlali/kahlali     # delete the password-reset folder from step 5 too
sudo rmdir /var/lib/kahlali             # and its empty parent folder (skip if other containers on this host use it)
docker image rm ghcr.io/kahlali/kahlali-container:1.1.0-a16-user   # delete the image too (frees about 3.1 GB; docker pull brings it back)
```

## 疑難排解

| 狀況 | 怎麼做 |
|---|---|
| 容器一啟動就停，或一直重新啟動 | `docker logs kahlali`。如果印的是授權摘要，代表沒帶 `-e CEL_ACCEPT_LICENSE=0.3` 或值不對。 |
| `docker: permission denied` | 第 2 步 `usermod -aG docker` 之後還沒登出再登入。 |
| 檢查結束碼是 2 | 照它的 `fix:` 那行做。缺 binder 模組：`sudo apt update && sudo apt install linux-modules-extra-$(uname -r)`。 |
| 「Ubuntu 6.8/6.11 binder bug」是 `MISSING` | 這個 kernel 沒用 `CONFIG_INIT_STACK_ALL_ZERO=y` 編；Android 行程會隨機崩潰，映像無法繞過。改用 Ubuntu generic kernel，或照 `fix:` 那行改 kernel。 |
| 找不到「initial admin password」那行 | 這不是新 volume：密碼在它第一次啟動時就印過了。忘了的話見[密碼重設](running.zh-TW.md#密碼重設)。 |
| 主控台打不開 | 在主機上 `curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8080` 要印 `200`。不是的話等它開完機（第 7 步：`sys.boot_completed` 印出 `1`）。從另一台電腦連的話，確認 SSH 通道還開著。 |
| 8080 或 5555 已經被佔用（`docker run` 顯示 `address already in use`） | 只改 `-p` 左邊的數字，例如 `-p 127.0.0.1:18080:8080`。然後開 `http://127.0.0.1:18080`，SSH 通道兩邊也用同一個數字：`-L 18080:127.0.0.1:18080`。改的是 5555 的話，例如改成 15555，通道也照樣改，第 7 步的 `adb connect`、`adb -s`、`scrcpy -s` 也要換成 `127.0.0.1:15555`。 |
| `docker network disconnect`／`connect` 之後容器沒有網路 | 容器執行中先 `disconnect` 再 `connect` 會失敗（`failed to set gateway`）。請在容器停著時換網路：`docker stop kahlali`，再 `docker network connect …`，然後 `docker start kahlali`。 |
| `adb` 顯示 `unauthorized` | `docker logs kahlali 2>&1 \| grep "Kahlali adb"`：有 `WARNING` 就是金鑰沒送進去（檢查 `$(cat …)` 的路徑）。否則是你給容器的金鑰不是跑 adb 那台電腦的。用正確的 `adbkey.pub` 重建容器（`docker rm -f kahlali`，再做一次第 5 步）；`kahlali-data` 裡的資料會保留。 |
