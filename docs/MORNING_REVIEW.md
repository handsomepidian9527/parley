# Parley｜先試一次群聊

**不用帳號的第一輪**　開 iPhone 的 `ios/Parley.xcodeproj` → Parley，或 Mac 的 `mac/ParleyMac.xcodeproj` → ParleyMac。這台 Mac 的開發版建置方式見 [README](../README.md)。兩個 App 各自存檔，沒有自動同步。下列是待人工操作的劇本，不是已完成的裝置測試。

1. **點名。** 進「想法」，下方點「@ 所有人」→ ↑。三個預設角色都標「模擬」時，應只看到一張核對卡，總預留 US$0.00。先按取消，應無新訊息。再核對並確認，應依序看到三個角色依職責報到；不是三個模型的推論。
2. **挑人。** 用「新建群聊」選兩位以上、指定領隊、修改職責，保持模擬。輸入 `@前端設計師 看一下`，確認只有指定的人；可在開頭以空白分隔多位。無點名時由領隊回覆，改「僅記錄背景」則只存文字。領隊回覆的「⋯」可把提案帶回草稿，改選對象後仍須重新核對，沒有代理人自動轉發。
3. **追原句。** 在無領隊或明確選模式的空群，用「拍板為決定」存「週五一次開放」，從該句標記異議「週五驗收只剩半天」，再從原決定更新為「改週一分批上線」。打開 ✨ 共享記憶，異議應指週五，點一下回原句。若兩個決定衝突，氣泡的更新只改一項；在記憶欄選裁決才能一次取代同範圍多項，先點草稿上方查看完整清單。
4. **核對。** 再次點所有人，查核現行、歷史、異議與作者。只有卡上列出的內容會交給各自的引擎。看完一則回覆的「查看過程 ↗」，核對當輪引文、估計 tokens、上限與請求識別碼。這是操作紀錄，不是模型內部思考。舊引文若刪除，不從稽核紀錄偷偷還原。
5. **窄版與輔助。** 人工檢查軟鍵盤、主動貼上、VoiceOver 焦點、超大字級、深淺切換、iPad 分割視窗與 Mac 兩側欄收合。測試取消、錯誤收件人、已變更草稿與未配置引擎都不能外送。匯入／匯出和清除請另用可拋棄的合成資料。

### 現版 32 張｜直接開原圖

| 場景 | iPhone 393×852 | Mac 1280×800 |
|---|---|---|
| 群聊與成員 | [淺](previews/groupchat/phone-room-light.png)／[深](previews/groupchat/phone-room-dark.png) | [淺](previews/groupchat/mac-room-light.png)／[深](previews/groupchat/mac-room-dark.png) |
| @ 所有人 | [淺](previews/groupchat/phone-mention-light.png)／[深](previews/groupchat/phone-mention-dark.png) | [淺](previews/groupchat/mac-mention-light.png)／[深](previews/groupchat/mac-mention-dark.png) |
| 合併核對 | [淺](previews/groupchat/phone-review-light.png)／[深](previews/groupchat/phone-review-dark.png) | [淺](previews/groupchat/mac-review-light.png)／[深](previews/groupchat/mac-review-dark.png) |
| 查看過程 | [淺](previews/groupchat/phone-audit-light.png)／[深](previews/groupchat/phone-audit-dark.png) | [淺](previews/groupchat/mac-audit-light.png)／[深](previews/groupchat/mac-audit-dark.png) |
| 共享記憶 | [淺](previews/groupchat/phone-memory-light.png)／[深](previews/groupchat/phone-memory-dark.png) | [淺](previews/groupchat/mac-memory-light.png)／[深](previews/groupchat/mac-memory-dark.png) |
| 新建群聊 | [淺](previews/groupchat/phone-create-light.png)／[深](previews/groupchat/phone-create-dark.png) | [淺](previews/groupchat/mac-create-light.png)／[深](previews/groupchat/mac-create-dark.png) |
| 設定 | [淺](previews/groupchat/phone-settings-light.png)／[深](previews/groupchat/phone-settings-dark.png) | [淺](previews/groupchat/mac-settings-light.png)／[深](previews/groupchat/mac-settings-dark.png) |
| 隱私政策 | [淺](previews/groupchat/phone-privacy-light.png)／[深](previews/groupchat/phone-privacy-dark.png) | [淺](previews/groupchat/mac-privacy-light.png)／[深](previews/groupchat/mac-privacy-dark.png) |

以 Mac SwiftUI ImageRenderer、共用內容與隔離的真實離線報到流程生成。是尺寸對應的靜態渲染，不是螢幕截圖。捲動區採固定視口；輸入控制、原生選單、系統列、摺疊細節及轉場不等同裝置實際行為。僅列隱私頁作為法務畫面範例，設定中原有七頁仍在。未接供應商、登入、真機或計費。

---

## 歷史對照｜M1–N5 的圖示、版型與 61 張原圖

以下是群聊改版前的設計紀錄，保留供回顧。舊的卡片式房間與「＋助手」操作不再是現版入口。請以本頁頂部的群聊劇本和 32 張圖為準。

**建議：A 對位圖示＋A 日常版。** 先看 [對質畫面](previews/main/debate-light.png)，不往下捲，試著說出哪一天上線、B 反對哪一天、兩個模型各擔心什麼。若你更想立刻比較兩家的取捨，才把 C 帶進下一輪。這是試看題，不是已做過的使用者測試。

| 版型 | 淺色／深色 | 最適合的時候 | 代價 |
|---|---|---|---|
| A 原生均衡 · 已實作 | [淺](previews/variants/A-light.png)／[深](previews/variants/A-dark.png) | 從挑戰直接讀到原句 | 提問與回答各占一張卡 |
| B 精密工作台 · 提案 | [淺](previews/variants/B-light.png)／[深](previews/variants/B-dark.png) | 依版次、時間追改動 | 多一組編號要理解 |
| C 攻防辯論室 · 提案 | [淺](previews/variants/C-light.png)／[深](previews/variants/C-dark.png) | 同時看到「先試 10%」與「按版本分組」 | 左右分欄易讓人誤以為只能二選一 |

**圖示**　[A 對位](previews/icons/A-Counterpoint.png) 已放進 App，縮小仍有輪廓；[B 留白](previews/icons/B-Margins.png) 溫暖，但像錄音鍵；[C 匯流](previews/icons/C-Confluence.png) 有人味，較像社群服務。

**主版索引**　26 組淺／深色圖，含設定下半頁與加大字級對照。第一次可離線試看：「試看三句範例」只用記憶體，不代填問題、不存入房間。

初次開啟 [淺](previews/main/first-light.png)／[深](previews/main/first-dark.png) · 找到週五 [淺](previews/main/found-light.png)／[深](previews/main/found-dark.png) · 未連接模型 [淺](previews/main/disconnected-light.png)／[深](previews/main/disconnected-dark.png) · 改看本機 [淺](previews/main/local-light.png)／[深](previews/main/local-dark.png)

| 瀏覽 | 房間內 | 核對與設定 |
|---|---|---|
| 房間 [淺](previews/main/rooms-light.png)／[深](previews/main/rooms-dark.png) | 空房 [淺](previews/main/empty-light.png)／[深](previews/main/empty-dark.png) | 預覽 [淺](previews/main/review-light.png)／[深](previews/main/review-dark.png) |
| 決策與異議 [淺](previews/main/decisions-light.png)／[深](previews/main/decisions-dark.png) | 三句範例 [淺](previews/main/sample-light.png)／[深](previews/main/sample-dark.png) | 設定 [淺](previews/main/settings-light.png)／[深](previews/main/settings-dark.png) |
| 收件匣 [淺](previews/main/inbox-light.png)／[深](previews/main/inbox-dark.png) | 模型對質 [淺](previews/main/debate-light.png)／[深](previews/main/debate-dark.png) | 隱私 [淺](previews/main/privacy-light.png)／[深](previews/main/privacy-dark.png) |

**本房助手**　[角色卡](previews/main/helpers-light.png)／[深色](previews/main/helpers-dark.png) · [加大](previews/main/helpers-larger-light.png)／[深色](previews/main/helpers-larger-dark.png) · [單句核對](previews/main/helper-review-light.png)／[深色](previews/main/helper-review-dark.png) · [未連接](previews/main/helper-offline-light.png)／[深色](previews/main/helper-offline-dark.png) · [同題模擬回覆](previews/main/helper-result-light.png)／[深色](previews/main/helper-result-dark.png) · [同題加大](previews/main/helper-result-larger-light.png)／[深色](previews/main/helper-result-larger-dark.png)。房內按「＋助手」，選自訂或兩款可修改的範本，各自核准。回覆附最近另一則同題同來源的摘要，可跳回原文。不會接管個人 Dot。

**閱讀與費用**　設定下半頁 [淺](previews/main/settings-end-light.png)／[深](previews/main/settings-end-dark.png) · 方案 [淺](previews/main/plan-light.png)／[深](previews/main/plan-dark.png)。標準版保留本機與資料保護功能；[為何先試 NT$290 買斷](PRD_GAP.md)？尚未定價、未販售，模型用量另計。

**加大對照**　設定 [淺](previews/main/settings-larger-light.png)／[深](previews/main/settings-larger-dark.png) · 方案 [淺](previews/main/plan-larger-light.png)／[深](previews/main/plan-larger-dark.png) · 房間 [淺](previews/main/rooms-larger-light.png)／[深](previews/main/rooms-larger-dark.png) · 對質 [淺](previews/main/debate-larger-light.png)／[深](previews/main/debate-larger-dark.png) · 預覽 [淺](previews/main/review-larger-light.png)／[深](previews/main/review-larger-dark.png)

版面為 393×852 pt @2x，以合成範例在 Mac 的 SwiftUI ImageRenderer 渲染，**不是 iOS 截圖**。加大圖以主機固定字階各增 2 pt 近似呈現；App 用原生 Dynamic Type 下限，不限制更大的輔助字級。A 與主版對質圖相同；原生導覽、貼上與輸入控制為近似呈現，部分摺疊細節僅在 iOS 提供。B、C 只有排版試作，App 內無切換開關。模型文字與時間均為示意。

**文案二選一**（[更多選項](BRAND_PROPOSALS.md)）

- 建議：「留下決定，也留下不同意見」｜把原話、拍板和反對理由放在同一間房。｜空房：「第一句，想留下什麼？」
- 備選：「從決定，回看討論脈絡」｜點一下，回看這項決定取代了哪一句。｜空房：「有兩種做法？先記下來，不急著選。」

**五分鐘只做決策，不要求完成上架或驗機**

- [ ] 0–2 分鐘：圈圖示、版型、文案。範例答案：週一取代週五；B 當時反對週五，因驗收剩半天。OpenAI 建議小量試，Anthropic 擔心漏掉舊裝置。
- [ ] 2–3 分鐘：準備真實營運者、客服／隱私信箱及公開政策 HTTPS 網址，補 [政策草稿](../ios/App/Policy.swift) 的 `[待填入]`。沒有正式資料就保留草稿，先不送審。見 [上架前 20 項](PRE_RELEASE.md)。
- [ ] 3–4 分鐘：決定是否備份到私人 GitHub。仍只在本機。**先確認帳號、可見範圍、歷史檔案、名稱可用且沒有 origin**；確認後才由本人在專案根目錄用 zsh 執行下列 [GitHub CLI](https://cli.github.com/manual/gh_repo_create)／[Git](https://git-scm.com/docs/git-push) 指令。若已有遠端，停下核對，不要覆蓋。
- [ ] 4–5 分鐘：選一個可拋棄的測試容器、安排 [iPhone 驗收](../README.md)。直接開 `ios/Parley.xcodeproj`，先試三句範例與跳回週五，再試放大字、鍵盤、系統貼上、分享與取消；不要在真資料上試清庫。簽章、實機及真實模型尚未驗證。

```zsh
gh repo create parley --private --source=. --remote=origin --push && git push origin refs/tags/parley-ui-m{0..4} refs/tags/parley-ui-n{1..5}
```
