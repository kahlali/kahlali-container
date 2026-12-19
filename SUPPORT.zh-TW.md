# 取得協助

[English](SUPPORT.md)

Kahlali 是小型專案。這頁說明各種訊息該送到哪裡，以及可以期待什麼。

## 三條路

| 你遇到的是… | 請到 | 說明 |
|---|---|---|
| **Bug**：行為和文件寫的不一樣 | [開 issue](https://github.com/kahlali/kahlali-container/issues/new/choose) → *Bug report* | 表單會問建置編號、主機平台與重現步驟。請附診斷包或 `host-preflight.sh --json`。表單是英文，用中文填也可以。 |
| **問題**：怎麼設定、某件事做不做得到 | [Discussions › Q&A](https://github.com/kahlali/kahlali-container/discussions/categories/q-a) | 其他使用者也能回答，答案會留下來，之後的人也搜得到。 |
| **安全漏洞** | [SECURITY.zh-TW.md](SECURITY.zh-TW.md) | 請私下通報，**不要**開公開 issue 或討論。 |

想法請到 [Discussions › Ideas](https://github.com/kahlali/kahlali-container/discussions/categories/ideas)；能具體描述問題時，也可以用 *Feature request* 表單開 issue。用 Kahlali 做出來的設備或應用程式歡迎貼到 [Show and tell](https://github.com/kahlali/kahlali-container/discussions/categories/show-and-tell)。

## 可以期待什麼

- issue 與討論由維護者有空時整理，盡力處理，沒有固定時程；社群支援**不保證回應時間**，也沒有服務等級承諾（SLA）。板子上的 Kahlali 是展示與試用（見[主要限制](README.zh-TW.md#主要限制)）。
- 能重現的回報優先回覆。沒有建置編號或重現步驟的回報會標 `needs-info`；資料一直沒補，issue 可能會被關閉，補上資料後可以重新打開。
- 不在專案目標內的請求會標 `out-of-scope` 關閉，並附簡短理由。專案目標是設備上的受管應用程式崩潰或卡住時，自動把它恢復運行，一支或好幾支都可以。見 [CONTRIBUTING.zh-TW.md](CONTRIBUTING.zh-TW.md#範圍)。
- 安全通報照 [SECURITY.zh-TW.md](SECURITY.zh-TW.md) 說的方式私下通報，不走 issue。

## 發文前

1. 確認用的是最新的預覽映像；舊版不修（見 [SECURITY.zh-TW.md](SECURITY.zh-TW.md#支援版本)）。
2. 先搜尋既有的 issue 與討論。
3. 找到建置編號：`adb shell getprop ro.cel.os.build_id`，或網頁主控台 **系統 › 關於 › 建置編號**。較舊的映像：`adb shell getprop ro.cel.os.version` 加上映像 tag。
4. 貼上或附加任何內容前，拿掉 admin 密碼、adb 私鑰、token、IP 與 MAC 位址、Wi-Fi 名稱、序號與帳號名稱。映像有主控台診斷包功能時會自動遮蔽這些；上傳前仍請自己看一遍。

### 主控台打不開時

建置編號和 log 一樣可以在主機上拿到（容器不叫 `kahlali` 的話換成你的容器名稱）：

```sh
docker inspect kahlali --format '{{index .Config.Labels "io.lali.build_id"}}'   # 建置編號
docker inspect kahlali --format '{{.Config.Image}}  {{.State.Status}}'         # 映像與狀態
docker logs --since 10m kahlali 2>&1 | grep -v "initial admin password"       # 最近 10 分鐘的 log
```

貼上 log 前，一樣照第 4 點檢查一遍。

## 商業協助

特定板子、應用程式或部署的協助不在社群支援範圍內，見[詳細說明](docs/details.zh-TW.md#合作)的「合作」一節。
