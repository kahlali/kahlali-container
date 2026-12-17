# 貢獻指南

[English](CONTRIBUTING.md)

感謝參與。Kahlali 是小型專案，請先讀完這頁，可以省下雙方的時間。

## 範圍

Kahlali 只有一個目標：**設備上的受管應用程式崩潰或卡住時，自動把它恢復運行；一支或好幾支都可以。**服務這個目標的改動都歡迎；消費性功能、與此無關的 UI 打磨，即使做得很好也會標 `out-of-scope` 關閉。

## 哪裡收貢獻

| Repo | Pull request | Issue |
|---|---|---|
| `kahlali-porting-kit`、`kahlali-sample`、`kahlali-sdk`、`kahlali-container`（主機腳本與文件） | 收 | 收 |
| 容器映像／系統層（這個預覽版沒有公開原始碼） | — | 收：bug、相容性回報、功能需求 |

任何 repo 都不收：
- 從 vendor 映像抽出或受 NDA 約束的檔案。
- 沒有原始碼或授權不明的預編二進位。
- 授權不明，或含個資（人臉、車號）的模型、資料集、影音。
- 預設指向任何真實伺服器的位址。

## 開 issue 前

- 容器的 bug：附上 `host-preflight.sh --json`、映像 tag，以及**刪掉初始密碼那一行**的 `docker logs <名稱>`。
- 移植包：附失敗部分的 `kahlali-port-check --json` 報告。
- 新主機：附 `host-preflight.sh` 報告。特定產品的 bring-up 屬於商業合作，遇到這種情況我們會直接講明。
- 問題請到 Discussions（Q&A）；各類訊息送哪裡見 [SUPPORT.zh-TW.md](SUPPORT.zh-TW.md)。
- 安全問題不要開公開 issue，見 [SECURITY.zh-TW.md](SECURITY.zh-TW.md)。

## 回應時間

社群 issue 與 PR 不保證回應時間。

## Pull request（合併請求）

1. 小修以外的改動先開 issue，確認在範圍內再動手。
2. 一個 PR 一件事；沿用該檔既有風格。
3. 新檔要有 SPDX 標頭。目前沒有公開的 CI：合併前由維護者檢查授權標頭、跑機密掃描與測試。
4. 寫明怎麼測、在哪測（主機、映像 tag、設備）。「編得過」不等於「有作用」。
5. 公開介面（SDK 的 AIDL stub、主控台 `/api/v1`）只增不刪；刪除或改變既有方法的 PR 不會合併。

## 開發者來源證明（DCO）

我們用 [DCO](https://developercertificate.org/)（Developer Certificate of Origin，開發者來源證明；簽署表示你有權貢獻這段程式），不用 CLA。每個 commit 都要由「人」簽署：

```
git commit -s      # adds: Signed-off-by: Your Name <you@example.com>
```

簽署代表：這個改動是你寫的或你有權以本 repo 授權提交，並由你負責。

### AI 輔助的貢獻

- `Signed-off-by` 必須是讀過、理解、能回答問題的人；AI 工具不能簽署。
- 建議（不強制）加 `Assisted-by: <工具>`；標註工具的 co-author trailer 可以保留，不算簽署。
- 不要提交說不出來源的大段生成程式碼；維護者可能會詢問。

## 貢獻的授權

貢獻以該 repo 的授權接受：你提交時用的授權，就是這個 repo 對外發布用的授權。品牌素材不接受貢獻。
