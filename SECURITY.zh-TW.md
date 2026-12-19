# 安全政策

[English](SECURITY.md)

## 通報漏洞

請**不要**開公開 issue，改用私下通報：

- **優先：**GitHub 私密漏洞通報（受影響 repo 的 Security 分頁上的「Report a vulnerability」）。
- **沒有用 GitHub 的話：**寫信到 **security@kahlali.org**。目前沒有公開 PGP 金鑰；需要加密通訊的話，先寄一封不含細節的信告知，我們再安排。

請附建置編號（`adb shell getprop ro.cel.os.build_id`，或網頁主控台 **系統 › 關於 › 建置編號**；較舊的映像：`adb shell getprop ro.cel.os.version` 加上映像 tag）、主機資訊（`host-preflight.sh --json`）、重現步驟與你看到的影響。**不要附 admin 密碼或 adb 私鑰。**

處理方式：
- 每一份通報我們都會讀。Kahlali 由一個人維護，所以回覆、評估和修補都**不保證時間**。
- 我們會告訴你是否屬於範圍內，以及打算怎麼處理。
- 協調揭露：公開前請給最多 90 天；修補提前推出或已被利用時縮短。除非你不願意，會列名致謝。

## 受理流程

| 步驟 | 內容 |
|---|---|
| 1. 確認收到 | 告訴你我們讀到了。 |
| 2. 分級 | 重現、判斷範圍與嚴重度（CVSS v4.0），並告訴你結果。 |
| 3. 修補 | 如果我們修了，修補會放進之後的預覽版。發版沒有固定時程。 |
| 4. 公告 | 在受影響 repo 發 GitHub Security Advisory、release notes 註明，適用時申請 CVE；除非你不願意，會列名致謝 |

以上每一步都不保證時間。若漏洞**已被實際利用**，請在第一封信就說明：我們會先看它，必要時先公布緩解方式，再推出修補。

上游元件（AOSP、Mesa、主機 kernel…）的問題若影響映像，由我們向上游通報。某一版收錄了上游的修補時，會在 release notes 註明。

## 支援版本

- 修補（如果有）只放進**最新的預覽版**，盡力處理；預覽版**不承諾支援期**，沒有固定的更新時程，也不保證修補時程。
- 我們不承諾定期發安全版。每一版的 release notes 會寫明它的 Android 安全修補等級。
- 已部署產品的支援期與回應時間，由商業合約約定，本 repo 不做承諾。

## 軟體物料清單（SBOM）

每個容器映像版本都在同一個 GitHub Release 附 SPDX 2.3 格式的 SBOM（`kahlali-container-<版本>.spdx.json`），與對應原始碼包放在一起。內容是我們在該映像辨識到的元件與授權；這是工程清冊，不是法律意見，也不保證完全無遺漏。

## 發行簽章金鑰

每一版的 release manifest 都以 OpenSSH 金鑰簽章；`kahlali-update.sh` 用 [`kahlali-release-keys.txt`](kahlali-release-keys.txt) 裡的公鑰驗證。信任那個檔之前，先確認它的指紋跟這裡列的一樣：

```sh
ssh-keygen -lf kahlali-release-keys.txt
```

| 金鑰 | 指紋 |
|---|---|
| `kahlali-release-1`：使用中 | `SHA256:D4EF4H2rdoeru3Grdq/ZjCg9uxH4Ie4dDtU7SJJOO/c` |
| `kahlali-release-2`：離線備援 | `SHA256:izgr1a9M/bBBzSdqh83a2bM4rFYU9YBpiIEKmluH5uc` |

指紋不一致時不要使用那個檔：從 release 頁面重新下載，並通報我們（見上方）。

任一把簽的版本都會通過驗證；只有第一把遺失或外洩時才改用第二把。`kahlali-update.sh` 信任的是它旁邊那份 `kahlali-release-keys.txt`，不會自動更換。金鑰失效時會在這裡與版本說明公告，請重新下載那個檔並核對指紋。

## 範圍

範圍內：Kahlali 各 repo 的程式碼，以及我們建置的容器映像（系統層、網頁主控台、容器 init、SDK、範例程式、移植包）。

預覽映像不提供擔保（見 [LICENSE-IMAGE](LICENSE-IMAGE) 第 7–8 節）；本政策說明我們如何處理通報，不是支援承諾。

**範圍外**，請向各自的維護者通報：
- 執行容器的主機 kernel 與主機作業系統；Docker／LXC 本身；
- 我們沒改過的 AOSP 上游程式碼（請向 Google 通報；若影響映像也請告訴我們）；
- 你自己的應用程式，以及你自行修改過的建置。

## 已知限制

我們把已知、還沒修好的弱點列在這裡。

- **找回密碼要主機 root。**主控台沒有「忘記密碼」；映像是 user build，沒有 `adb root`。弄丟 admin 密碼時，從主機把一次性密碼放進掛在 `/cel/bootstrap` 的 bootstrap 目錄（見 README）。主機上有 root 的人都能這樣做，所以主機本身必須可信。
- **只發 user build。**授權過的 adb 金鑰可以進 shell、裝應用程式，但沒有 `adb root`。即使如此，容器以 `--privileged` 執行：掌控主機 Docker 的人就掌控容器，所以主機本身必須可信。

- **容器是 privileged。**用於評估主機，不適合與不受信任的工作負載共用主機。
- **容器內沒有 SELinux。**不論主機是哪一種，容器內都不會執行 Android 的 SELinux 政策（`getenforce` 回報 `Disabled`）：主機 kernel 沒辦法在自己的政策之外再載入 Android 的。應用程式之間、應用程式與系統行程之間的隔離，主要靠 Android 的每個應用程式使用者（uid）、權限與檔案權限。系統屬性另有映像自己的一條規則：一般應用程式（任何應用程式的使用者 ID，含它的 isolated 行程）不能設定系統屬性，也不能藉此啟動或停止服務；平台本身的元件、root 與授權過的 adb shell 仍可以。沒有 SELinux 的其他影響仍在。不要在裡面跑不信任的應用程式。

- **網頁主控台是明文 HTTP。**請照 README 只綁 `127.0.0.1`，遠端用 SSH 轉埠。

- **以共用的社群金鑰簽章。**映像用 Kahlali 社群金鑰（`O=Kahlali, CN=Kahlali Community`）簽章，不是 AOSP 測試金鑰。每一份預覽映像用的都是同一組金鑰，不是每個產品各自的金鑰。預覽映像不能直接商用；有商用客製需求，請聯絡我們（見[合作](docs/details.zh-TW.md#合作)），簽章金鑰在那時一起談定。自己重簽映像行不通（這一版沒有 OS 原始碼；LICENSE-IMAGE 第 4 節）。

- **安全修補等級字串不一定反映實際收錄的修補。**Android 16 基底跟隨 AOSP 安全分支；release notes 會寫明涵蓋到哪一期公告。

- 若讓容器自動產生第一組 admin 密碼，它會留在該容器的 Docker log 裡直到輪替或刪除；能讀 `docker logs` 的人本來就進得了容器。

- **沒有自動更新，也沒有固定的更新時程。**更新是手動步驟（`kahlali-update.sh`，見 README）；無人值守的設備會停在你安裝的版本，直到你更新。

