# Parley｜讓夥伴接著談，不讓討論失控

查核日：2026-12-15（台灣）。本文區分公開資料、Parley 設計與既有測試，不是外部服務的開通紀錄。

**結論：值得做的是「下一位專門回答這個反例」，不是多開幾個模型輪流發言。** 每次只交棒給一席，原句可查、有異議就保留，停止後由人決定採納什麼。免網域隧道只適合另行核准的合成資料試驗：它免買網域，卻會把端點放到公網，並不等於私有連線。本輪不開隧道，不部署 MCP，也不啟動 S3c。

## 1. 先核授權，再談值得學什麼

| 專案 | 一手證據與判斷 | 本輪取捨 |
| --- | --- | --- |
| 666ghj/BettaFish | [目前預設分支](https://github.com/666ghj/BettaFish) 是 `announcement`，頁面只見重整公告。舊 GitHub 索引的 [main README](https://github.com/666ghj/BettaFish/blob/main/README.md) 把專案標為 GPL-2.0；[舊 LICENSE](https://github.com/666ghj/BettaFish/blob/main/LICENSE) 以 GNU GPL v2 開頭，另列非商用學習、Apache-2.0、MIT 文本。舊連結可能已無法直接打開。沒有證據可以為整個專案任選 MIT，也無法確認重整版授權。 | 只研究舊版公開的討論流程，不引入程式、提示詞、素材、資料擷取器或依賴。 |
| 729-chazi/web-ai-local-mcp | [上游 LICENSE](https://github.com/729-chazi/web-ai-local-mcp/blob/main/LICENSE) 明載 MIT。[專案說明](https://github.com/729-chazi/web-ai-local-mcp) 將隨機網址路徑與 MCP 放在一起，另提供本機檔案及命令能力。 | 只評估臨時網域與單次讀取；不把網址當密碼，不照搬其工具或長期允許設定。 |
| cloudflared | [客戶端 LICENSE](https://github.com/cloudflare/cloudflared/blob/master/LICENSE) 為 Apache-2.0；使用代管服務另受[適用服務條款](https://www.cloudflare.com/terms/)約束。 | 未安裝、未隨附執行檔。免網域、免自架中繼不等於正式產品免維運或永遠免費。 |

這是獨立設計的資料來源紀錄，不是再散布授權意見。若日後真的引入任何元件，須另核版本、檔案、相依項與服務條款；本研究不改動授權白名單。

## 2. ForumEngine 的主持人做了什麼

[舊版流程表](https://github.com/666ghj/BettaFish/blob/main/README-EN.md) 把查詢、媒體與資料分析交給不同角色。[監看器](https://github.com/666ghj/BettaFish/blob/main/ForumEngine/monitor.py) 觀察各方產出，[主持人](https://github.com/666ghj/BettaFish/blob/main/ForumEngine/llm_host.py) 按前後順序比較觀點、指出證據或推論衝突、給出下一輪方向。報告另由報告階段整理。這是一個讓模型引導討論的流程，並非能證明事實或自動判定真的達成共識的演算法。

**Parley 的改寫：主持人負責把分歧變成可回答的問題，不能替人拍板。** 例如「週五全開」已被「週一分批」取代，A 又說「週一沒有人能處理回退」。主持人不該追問哪天大家比較喜歡，而要引述 A 的原句，請 B 核對「週一若安排值班，還有哪個條件不成立？」若 B 只證明週一有人值班，仍不能宣稱回退演練也通過。收尾要把目前決定、雙方確實同意的部分、尚無答案的風險分列，並能回到各自原話。

| 步驟 | 對 Parley 的要求 | 什麼情況停止 |
| --- | --- | --- |
| 開始 | 預設關閉，在開發者討論設定明示啟用。固定話題、可參與的席位、通道與本輪硬上限（預設 3，選 2 至 5）。 | 未授權、私聊、目標缺失、權限或房間已換，都不啟動。 |
| 交棒 | 只接受本輪已完成回覆的明確文末點名。主持人可指出單一分歧並點名；正文引文、多人同名、模糊提議不能自行擴大參與名單。 | 無下一位、明示無新分歧、重複無進展或無法唯一判斷時收束，不能靠補問額外模型耗掉下一次額度。 |
| 真正送出前 | 重驗本輪授權、版本、收件人和預算，只給穩定的共享決定與異議、前一棒的短立場、精確引句與指標。不要送出任一席的私有筆記。 | 原句撤回、決定變更、私密內容、過長、取消、逾時、通道風險改變時停下，不換帳、不換計費、更不偷偷重試。 |
| 收尾 | 立即停止須阻斷下一棒，遲到事件不可重啟。上限不是必須跑滿的輪數。結果是可核對草稿，只能由人確認成為決定。 | 停止或沉默不等於認同；有爭議時保留作者及原句。停止不保證撤回已外送的資料或已發生的用量。 |

以上是審查契約，不表示每個原廠通道已驗通。封包、5／10 輪離線比較與估計方法見[接力協議](TOKEN_DEBATE_PROTOCOL.md)。10 輪只供比較，不是產品選項。

### 為什麼不用「全員都同意」當終點

- [稀疏通訊研究](https://aclanthology.org/2024.findings-emnlp.427/)與 [S²-MAD](https://aclanthology.org/2025.naacl-long.475/)提供減少不必要傳話的實驗依據。這支持先試單一接棒者，不能借用論文的省量百分比。
- [AgendaFlow](https://aclanthology.org/2026.findings-emnlp.322/)將發言順序、共有材料與完成條件拆開。對 Parley，下一棒只回答一項未解問題，止損由程式掌握，不交給主持模型自行延長。
- [投票或共識](https://aclanthology.org/2025.findings-acl.606/)與 [Pitre 等人的真實議題研究](https://proceedings.mlr.press/v306/pitre26a.html)提醒，更多輪次、較高同意率都不是正確性的替代指標。要能指出少數意見是否被真正回應。
- [DISSENT 預印本](https://arxiv.org/abs/2612.03780)以可追查證據與新增證據是否枯竭來評估停點。Parley 可採「新增何種證據能改變判斷」作追問，但文字去重不等於能辨識語意上的新證據。
- [Loomio 的異議處理](https://loomio.app/docs/en/user_manual/polls/proposals/consent)與 [Kialo 的主張來源](https://releases.kialo-edu.com/2021/12/08/sources-sidebar/)提供產品啟發：保留具體風險，允許人回看原句；不把多數票轉成自動寫入權。

## 3. 免網域，能不能直接接上 S3b？

**不能直接接。** [S3a](LOCAL_MCP.md) 是本機 stdio 與受限 IPC；[S3b](MCP_HTTP_FIXTURE.md) 是 `tests/MCPHTTP.swift` 的記憶體與回環測試，使用合成授權、固定時間及測試簽章。它只驗證單一 HTTP 訊框與 JSON 回應，沒有正式 HTTPS、授權探索、登入及安全的公開伺服器。不能把這個測試入口包一層隧道就拿來分享資料。

[Cloudflare Quick Tunnels](https://developers.cloudflare.com/tunnel/get-started/quick-tunnels/) 可由本機向外連線換得臨時的公開 HTTPS 網址，不用自購網域或在路由器開入站埠。限制是新程序可能換址、無可用性保證、同時處理上限 200 筆（超過回 429）、不支援 SSE。選用 email 一次性密碼須由人在瀏覽器互動，不能替代 MCP 客戶端每次請求的授權。依 [Cloudflare TLS 說明](https://developers.cloudflare.com/ssl/concepts/)，邊緣及來源是兩段連線；服務端可能接觸內容，**不是零知識盲轉**。

[MCP Streamable HTTP 2026-07-28](https://modelcontextprotocol.io/specification/2026-07-28/basic/transports/streamable-http) 允許用單次 POST 收一份 JSON，客戶端仍應宣告接受 JSON 及 SSE。故可以研究的交集僅有「讀一頁、回一次」；要求事件串流、長訂閱、進度通知、舊版握手的客戶端不能假設相容。此限制與 Parley 自己的 AI 聊天串流不同。也不代表任何特定外部 App 已支援連線。

## 4. 若將來另准一次試驗，必須先過這些門檻

1. **前門與授權分離。** 未來只允許獨立唯讀轉接器到本機受限 IPC，不轉發整個 Mac 橋接服務。固定 `/mcp`，網址和路徑都不含秘密。依 [MCP 授權](https://modelcontextprotocol.io/specification/2026-07-28/basic/authorization)、[資源中繼資料](https://www.rfc-editor.org/rfc/rfc9728.html)及 [OAuth 安全規範](https://www.rfc-editor.org/rfc/rfc9700.html)提供受信任的授權伺服器、探索、PKCE S256 與確切資源對象。主機名一變，原授權不可沿用。若無法提供這些條件，就留在本機。
2. **一次授權只讀一間房。** 建議授權僅數分鐘、限制次數、不給離線刷新。每次請求只從授權標頭接受 Bearer，重驗簽發者、簽章、效期、受眾、範圍、裝置與房間世代。只把內部授權別名交給 Parley，不轉交原權杖，也不接受外部模型的登入票據。[Bearer 使用原則](https://www.rfc-editor.org/rfc/rfc6750.html#section-2.1)。
3. **不給列舉入口。** 固定已授權房間，不讓客戶端按名稱、任意 ID 或其他席位找資料；只提供 `recall_decisions` 的可分享短摘錄與來源收據。游標綁定房間、版本、授權及期限。限制頁數、大小、速率與併發；未知與無權讀的資料對外不可區別。驗章失敗用 401、權限不足用 403，不附資料存在與否。拒收不符的 Host、Origin、方法、工具名及版本；不因外部客戶端省略 Origin 就放寬 S3b。
4. **撤銷優先。** 讀前及交出結果前再次檢查權限世代；撤銷、換房、撤回來源、App 關閉或隧道失聯即停止，不等短效票自然到期。換發不得讓舊票復活。單靠[上游撤銷](https://www.rfc-editor.org/rfc/rfc7009.html#section-2.1)仍可能有傳播延遲，外部已收到的內容不能追回。
5. **避免旁路留存。** 不記正文、權杖、完整 URL、游標與私有來源，禁回應快取。尤其 [cloudflared 偵錯模式](https://developers.cloudflare.com/tunnel/reference/run-parameters/)會記錄網址及標頭；即使使用授權標頭，也不能因此假設沒有日誌風險。對無法接受第三方處理的內容，維持本機，不走此方案。

**離線驗收門檻（規格，非本次已部署結果）：** 同名兩房不能互查；錯受眾、過期、撤銷及換網址的舊票都拒收；在資料讀完但送出前撤回來源須回空或拒收；舊游標不能跨房重用；私有筆記、提案、核准及命令不可觸達；SSE 必需的客戶端明確顯示不相容。所有情況只用合成資料。正式服務、真實遠端 MCP、月費與商用可用性未驗證。

## 5. 不混淆「自動」與「外送」

自動接力只驗離線模擬與假 CLI，沒有自動串接付費服務。另一條是經使用者確認的手動單棒 `/v2/debate/{provider}`：Swift 在預覽和派送時複核同一話題內未受保護的來源與原句；Gateway 的 digest 不是數位簽章，不能獨立驗證原話。既有一般對話及 BYOK 直連不變。量測口徑與限制見[對質協定](TOKEN_DEBATE_PROTOCOL.md)。
