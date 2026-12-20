# 在 Mac 上試用 Kahlali：macOS（Apple silicon）＋colima

> **這是試用和開發環境。** 在 Mac 上，你可以看主控台、裝你的應用程式，試試監督和鎖定模式。它不是部署平台。要在板子上跑，見[入門](get-started.zh-TW.md#在板子上跑)。畫面用 scrcpy 看，接上的螢幕不會有畫面。

Kahlali 需要 binder。binder 是 Linux kernel 裡的一部分，Android 的程式靠它互相溝通。macOS 沒有 binder。所以在 Mac 上，要用 [colima](https://github.com/abiosoft/colima) 開一台裝 Ubuntu 24.04 的 Linux 虛擬機（VM）。你在 VM 裡載入 binder 模組。然後在 Mac 終端機，用跟 Linux 一樣的 `docker run` 執行 Kahlali。

主控台是管理設備用的網頁。scrcpy 是把 Android 畫面顯示在電腦視窗裡的工具。adb 是 Android 的工具，用來安裝應用程式、在設備上執行指令。

## 需要準備

在 Mac 上，跑容器的**主機**是 colima 在第 2 步開的 Linux VM。**你的電腦**就是這台 Mac：colima、adb、scrcpy 和瀏覽器都在 Mac 上跑。每一項都附安裝指令。已經裝好的工具，可以跳過那一行。有新版時，Homebrew 和 `apt` 會順便升級套件。「版本」欄寫「實測」的，是我們用的版本，不是最低要求。

### 主機要有（colima 的 VM）

- 第 2 步由 colima 開好：Ubuntu 24.04，6 顆 CPU、8 GiB 記憶體、60 GiB 磁碟。容器從中拿 4 顆 CPU／3 GB（`--cpus 4 --memory 3g`）。這是我們測過的值。Mac 要空得出這麼多。
- 網路：要能連 Ubuntu 套件庫與 `ghcr.io`。arm64 映像下載約 0.9 GB，拉下來後在 VM 磁碟上約佔 2.9 GB。

| 軟體 | 怎麼裝 | 版本 |
|---|---|---|
| Docker Engine | 第 2 步由 colima 裝在 VM 裡 | 實測：29.5.2 |
| binder 模組 | 第 3 步，在 VM 裡：`sudo apt install linux-modules-extra-$(uname -r)` | 要跟 VM 的 kernel 一致，指令會自己選 |
| curl 與 less | 第 3 步，在 VM 裡：`sudo apt install curl less`。第 4 步會用到。 | Ubuntu 24.04 的套件 |

之後的 `kahlali-update.sh`（[更新](details.zh-TW.md#更新與退回)）和密碼重設工具（[密碼重設](running.zh-TW.md#密碼重設)）也都在 VM 裡跑，不是在 Mac 終端機。用 `colima ssh --profile kahlali` 進去，再照第 4 步先 `cd ~`。

### 你的電腦要有（這台 Mac）

- Apple silicon 的 Mac。Intel Mac 不支援。
- macOS 13 以上：colima 的 `--vm-type vz` 需要。我們在 macOS 26 上測。

| 軟體 | 怎麼裝 | 版本 |
|---|---|---|
| Homebrew | 照 [brew.sh](https://brew.sh) 的說明（指令在下面） | Homebrew 完整支援 macOS 15 以上（[它的需求](https://docs.brew.sh/Installation)） |
| colima 與 docker CLI | `brew install colima docker`，照 [colima 的安裝說明](https://github.com/abiosoft/colima#installation) | 實測：colima 0.10.3 |
| adb（Android SDK Platform-Tools） | `brew install --cask android-platform-tools`，或到 [Platform-Tools 下載頁](https://developer.android.com/tools/releases/platform-tools)下載。確認：`adb version` | 實測：37.0.0 |
| scrcpy | `brew install scrcpy`，照 [scrcpy 的 macOS 說明](https://github.com/Genymobile/scrcpy/blob/master/doc/macos.md) | 實測：4.0 |
| 瀏覽器 | 任何新版瀏覽器 | — |

還沒有 Homebrew 的話：

```sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

第三方工具照它們自己的說明安裝，授權條件請自己閱讀。

## 1. 確認 Mac

```sh
uname -m          # must print arm64
colima version
docker --version
```

## 2. 為 Kahlali 開一台 VM

```sh
colima start --profile kahlali --arch aarch64 --vm-type vz --cpus 6 --memory 8 --disk 60
colima ssh --profile kahlali -- sh -c '. /etc/os-release; echo $PRETTY_NAME; uname -m; uname -r'
```

應該看到 `Ubuntu 24.04…`、`aarch64`，以及結尾是 `-generic` 的 kernel。我們測的是 6.8.0-117-generic。

`colima start` 也會讓 Mac 上的 `docker` 指令指向這台 VM。之後在 Mac 終端機打 `docker`，都是在 VM 裡執行。colima 的做法，是把 Mac 目前的 docker context 換成 `colima-kahlali`。docker context 是一個設定，決定 `docker` 指令要連哪個 Docker 引擎。如果你也在用 Docker Desktop 或其他 colima profile，`docker context ls` 會列出所有 context，目前用的那個標 `*`。之後要切回去，用 `docker context use <名稱>`。

## 3. 在 VM 裡載入 binder 模組

開 VM 的 shell：

```sh
colima ssh --profile kahlali
```

進到 VM 後，提示字元會變。接著跑：

```sh
sudo apt update
sudo apt install -y linux-modules-extra-$(uname -r)                 # about 123 MB to download when we tested
sudo apt install -y curl less                                         # used in step 4
sudo modprobe binder_linux
echo binder_linux | sudo tee /etc/modules-load.d/kahlali-binder.conf   # load it again after the VM restarts
grep -w binder /proc/filesystems                                     # must show binder
```

## 4. 檢查 VM（唯讀，不改任何東西）

還在 VM 裡。先到 VM 自己的家目錄：`colima ssh` 一進去是在 Mac 的資料夾，在那裡下載，檔案會存到 Mac 上。

```sh
cd ~                              # the VM's own home folder (colima ssh opens in a Mac folder)
curl -fsSLO https://github.com/kahlali/kahlali-container/releases/latest/download/host-preflight.sh
less host-preflight.sh            # read it before you run it
sudo sh host-preflight.sh         # 0 = ready, 1 = ready with reduced features, 2 = cannot run
exit                              # back to the Mac
```

主機檢查只讀不寫，會列出缺什麼、怎麼補。結果是 0 或 1，就繼續。是 1 的話，報告會列出少了哪些功能。是 2 的話，照它的 `fix:` 那幾行做。

## 5. 先讀映像授權，再執行 Kahlali

回到 **Mac 終端機**。先讀 [LICENSE-IMAGE](../LICENSE-IMAGE)。映像用於評估、學習、開發和展示是免費的。如果要用在你販售、出租或收費的產品與服務上，或在現場正式營運（非營利也算），就需要另外簽約。`-e CEL_ACCEPT_LICENSE=0.3` 表示你同意第 0.3 版。沒帶的話，Android 不會啟動。容器會印出授權摘要，然後結束。因為有 `--restart unless-stopped`，Docker 會一再重新啟動它，每次都再印一次摘要。要修正，先 `docker rm -f kahlali`，再帶上這個變數重跑一次指令。

adb 只接受你交給容器的公鑰。如果這台 Mac 沒用過 adb，先跑一次 `adb start-server`。它會產生 `~/.android/adbkey.pub`。

```sh
colima ssh --profile kahlali -- sudo install -d -o root -g root -m 0700 /var/lib/kahlali/kahlali/bootstrap   # in the VM: an empty folder for a password reset
docker run -d --name kahlali --hostname kahlali --privileged --ulimit nofile=32768:32768 --restart unless-stopped \
  --cpus 4 --memory 3g \
  -p 127.0.0.1:5555:5555 -p 127.0.0.1:8080:8080 \
  -v kahlali-data:/data -v /lib/modules:/cel/host-modules:ro \
  --mount type=bind,src=/var/lib/kahlali/kahlali/bootstrap,dst=/cel/bootstrap \
  -e CEL_ADB_KEYS="$(cat ~/.android/adbkey.pub)" \
  -e TZ="$(readlink /etc/localtime | sed 's#.*/zoneinfo/##')" \
  -e CEL_ACCEPT_LICENSE=0.3 \
  ghcr.io/kahlali/kahlali-container:1.1.0-a16-user
```

- 選項跟 Linux 教學相同。`$(cat ~/.android/adbkey.pub)` 與時區是在 Mac 上讀的。`-v /lib/modules:…` 掛的是 **VM 裡**的目錄。
- 第一行在 **VM 裡**建一個空資料夾，`--mount …,dst=/cel/bootstrap` 再把它交給容器，只有 root 讀得到。忘了 admin 密碼，或在主控台按了「重設 Kahlali 設定」之後，要靠它重新登入（見[密碼重設](running.zh-TW.md#密碼重設)）。在那之前它都是空的。
- macOS 沒有 `timedatectl`。`readlink /etc/localtime` 會得到 Mac 的時區，例如 `Asia/Taipei`。
- 所有選項見 [docs/running.zh-TW.md](running.zh-TW.md)。

```sh
docker logs kahlali 2>&1 | grep "Kahlali adb"   # Kahlali adb: 1 key(s) authorized.
```

這行如果有 `WARNING`，adb 會拒絕這台 Mac。先檢查 `$(cat …)` 的路徑。改好後，跑 `docker rm -f kahlali`，再跑一次上面的指令。volume（Docker 替容器保留的儲存空間，這裡叫 `kahlali-data`）會保留。

`docker logs` 不會說什麼時候開完機，第 7 步會檢查：`sys.boot_completed` 印出 `1`。

## 6. 取得第一組密碼並登入

```sh
docker logs kahlali 2>&1 | grep "initial admin password"
```

密碼只在新 volume 第一次啟動時印一次。colima 會把綁在 VM `127.0.0.1` 的埠，轉到 Mac 的 `127.0.0.1`。所以在 Mac 上打開 <http://127.0.0.1:8080>，用 `admin` 和這組密碼登入。設定新密碼（這是必要的），然後完成設定精靈。之後如果忘了密碼，或在主控台按了「重設 Kahlali 設定」，見[密碼重設](running.zh-TW.md#密碼重設)。需要的資料夾在第 5 步已經掛好了。

## 7. 確認可以用

```sh
adb connect 127.0.0.1:5555
adb -s 127.0.0.1:5555 shell getprop sys.boot_completed    # 1 = boot completed
adb -s 127.0.0.1:5555 shell getprop ro.product.cpu.abi    # arm64-v8a
```

要看畫面，跑 `scrcpy -s 127.0.0.1:5555`。要在 scrcpy 視窗打字，先把 macOS 輸入法切到英文，例如 ABC。開著中文輸入法時，字送不進設備，scrcpy 會顯示 `Could not inject char`。見[用 scrcpy 打字](details.zh-TW.md#用-scrcpy-打字)。設定精靈做完，設備就鎖定在全螢幕網頁和內建的展示頁上。點頁面上的橘色測試圓鈕，選「結束程序」或「讓它卡住」，看 Kahlali 把網頁拉回來（[畫面長怎樣](../README.zh-TW.md#鎖定之後的畫面)）。接下來，照[快速開始第 5 步](details.zh-TW.md#快速開始)，換成你自己的應用程式。

## 已知限制

- 這是試用和開發環境，不是部署平台。
- Intel Mac 不支援，也不支援在 Mac 上接 USB 相機。
- 畫面只用軟體繪製，沒有 GPU 加速。接在電腦上的螢幕不會有畫面。螢幕是虛擬的，請用 scrcpy 看。
- 第 4 步主機檢查列出的功能缺口。
- Mac 上的開機時間與推論速度，我們還沒量。
- 沒有 Google Play／GMS。

## 停止與移除

```sh
docker stop kahlali                  # stop the container (apps and settings stay in the kahlali-data volume)
colima stop --profile kahlali        # shut down the VM
colima start --profile kahlali       # start the VM again (then docker start kahlali, since you stopped it by hand)
docker rm -f kahlali                 # remove the container (the volume stays)
docker volume rm kahlali-data        # delete apps, settings and the admin account too: cannot be undone
colima ssh --profile kahlali -- sudo rm -r /var/lib/kahlali/kahlali   # delete the password-reset folder from step 5 too
docker image rm ghcr.io/kahlali/kahlali-container:1.1.0-a16-user   # delete the image too (frees about 2 to 3 GB in the VM; docker pull brings it back)
colima delete --data --profile kahlali   # delete the VM; --data also deletes the images and volumes in it (without it they stay on the Mac): cannot be undone
docker context ls                    # after deleting the VM: list the docker contexts (the one in use is marked *)
docker context use NAME              # NAME = the one you used before, from the docker context ls list above
```

## 疑難排解

| 狀況 | 怎麼做 |
|---|---|
| 容器一啟動就停，或一直重新啟動 | `docker logs kahlali`。如果印的是授權摘要，代表沒帶 `-e CEL_ACCEPT_LICENSE=0.3` 或值不對。 |
| `docker` 連不到 daemon | `colima status --profile kahlali`；VM 沒在跑就 `colima start --profile kahlali`。 |
| 檢查回報缺 binder | 回第 3 步：`modprobe` 要在 **VM 裡**跑（`colima ssh --profile kahlali`），不是在 Mac 上。 |
| 主控台打不開 | 在 Mac 上 `curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8080` 要印 `200`。不是的話等它開完機（第 7 步：`sys.boot_completed` 印出 `1`）。 |
| 8080 或 5555 已經被佔用（`docker run` 顯示 `address already in use`） | 只改 `-p` 左邊的數字，例如 `-p 127.0.0.1:18080:8080`，然後在 Mac 上開 `http://127.0.0.1:18080`。改的是 5555 的話，例如改成 15555，第 7 步的 `adb connect`、`adb -s`、`scrcpy -s` 也要換成 `127.0.0.1:15555`。 |
| 改了開機選項之後 Android 一直重新啟動（log 有 `Kernel configs could not be fetched`） | 預設指令被當成一個參數送進 Docker。Mac 預設的 shell 是 zsh，它不會把 `$CMD` 這種變數拆成多個字。請把 `$(docker image inspect …)` 那段直接寫在 `docker run` 那一行，像[命令列](running.zh-TW.md#命令列開機選項)的例子；或改在 bash 裡跑。 |
| `docker network disconnect`／`connect` 之後容器沒有網路 | 容器執行中先 `disconnect` 再 `connect` 會失敗（`failed to set gateway`）。請在容器停著時換網路：`docker stop kahlali`，再 `docker network connect …`，然後 `docker start kahlali`。 |
| `adb` 顯示 `unauthorized` | `docker logs kahlali 2>&1 \| grep "Kahlali adb"`：有 `WARNING` 就是金鑰沒送進去（檢查 `$(cat …)` 的路徑）。否則是你給容器的金鑰不是這台 Mac 的。用正確的 `adbkey.pub` 重建容器（`docker rm -f kahlali`，再做一次第 5 步）；`kahlali-data` 裡的資料會保留。 |
| `docker run` 在 5555 報 `port is already allocated` | Mac 上已經有東西佔了 5555，例如 Android Emulator。換一個主機埠，例如 `-p 127.0.0.1:5565:5555`，再用 `adb connect 127.0.0.1:5565` 連（其他 adb 指令的 `-s` 也改成 `127.0.0.1:5565`）。 |
