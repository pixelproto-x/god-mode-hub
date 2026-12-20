# DeveloperTool V5

DeveloperTool V5 是一套模組化的全中文 Roblox 開發者與測試工具，採用 Rayfield 介面與獨立生命週期管理，針對高穩定性與執行器相容性（包含 Xeno）進行最佳化，所有修改皆支援完整還原與一鍵卸載。

## 一行載入

```lua
loadstring(game:HttpGet("[https://raw.githubusercontent.com/a0983439343-dot/god-mode-hub/main/loader.lua](https://raw.githubusercontent.com/a0983439343-dot/god-mode-hub/main/loader.lua)"))()
```

## 專案結構

- `loader.lua`：根目錄啟動器（Key 驗證介面、多執行器 HTTP／剪貼簿相容、防快取重試載入）
- `DeveloperTool_V5/main.lua`：主程式入口、模組隔離載入、防重複執行、重載與完整卸載管理
- `DeveloperTool_V5/src/Core/Cleanup.lua`：統一資源清理器（支援事件連線、執行緒、具名槽位、Token 退場與子模組連鎖清理）
- `DeveloperTool_V5/src/Modules/Movement.lua`：雙模式飛行、快取式穿牆、無限跳躍、移速／跳躍力／重力調整與原值還原
- `DeveloperTool_V5/src/Modules/Visuals.lua`：全亮、移除大氣、停用後製、寫實光影、場景物件雷達、縮放距離解鎖、自由鏡頭（FreeCam）與視野角度（FOV）
- `DeveloperTool_V5/src/Modules/ESP.lua`：玩家／NPC 高亮透視（含距離上限與 28 個高亮保護機制）與玩家傳送
- `DeveloperTool_V5/src/Modules/Teleport.lua`：準心射線傳送（可開關 `T` 鍵熱鍵）、出生點傳送、返回上一個位置、座標傳送與書籤管理
- `DeveloperTool_V5/src/Modules/Performance.lua`：即時 FPS／延遲監控與可還原低畫質模式

## 核心架構與穩定性設計

- **單一模組錯誤隔離**：每個功能模組皆透過 `pcall` 獨立載入與初始化，單一模組異常不會影響其他分頁與系統管理功能。
- **零殘留生命週期**：重複執行或點擊「卸載工具」時，會先停止背景迴圈、斷開所有事件並還原角色屬性、光照、鏡頭與場景材質。
- **避免 `RenderStepped` 與全圖卡頓**：飛行、自由鏡頭與效能監控全面改由 `Heartbeat` 驅動；NPC 透視、物件雷達與低畫質模式皆改採分批佇列掃描搭配 Token 取消機制，降低大型地圖凍結風險。
- **非侵入式初始化**：載入後不主動覆蓋遊戲原生移動速度、跳躍力與熱鍵設定，僅於使用者啟用或修改時套用。
- **記憶體與上限保護**：低畫質備份採用弱鍵表避免動態物件造成記憶體洩漏；ESP 內建 Highlight 上限保護，超額時優先保留玩家高亮。
- **操作輸入分流**：速度、重力、FOV、座標等精準數值維持數字輸入框（含防無效數值檢查），距離與縮放幅度等範圍項目搭配滑桿操作。

## 載入說明

直接執行根目錄 `loader.lua`（或上方一行載入指令）即可啟動驗證流程並載入主程式。主程式與所有子模組皆由 GitHub `main` 分支的 `DeveloperTool_V5/` 路徑讀取，並內建斷線重試與編碼清理。

## 已知限制

- 本專案依賴執行器提供的 `HttpGet`、`loadstring`、`request`（或同類 HTTP API）以及外部 Rayfield UI 來源。
- 若遠端資源失效、網路中斷，或目標遊戲有嚴格的伺服器端移動／數值校正，部分功能可能受限或無法載入。

## 更新紀錄

### V5.3（穩定性與 Xeno 相容性重構）
- 重寫 `Cleanup.lua`，新增執行緒管理、具名覆蓋槽位、`Flush()` 與世代 Token 機制，並正式整合至 `main.lua`。
- `loader.lua` 移除 `CoreGui` 硬性依賴改掛 `PlayerGui`，新增可拖曳標題列、關閉鍵、Enter 送出與主程式預編譯驗證。
- `main.lua` 加入模組錯誤隔離、防快取重新載入、停止運作中狀態按鈕與一鍵卸載還原功能。
- `Movement`、`Visuals`、`Performance` 全面移除 `RenderStepped` 邏輯與每幀 `GetDescendants()` 掃描，修正切視窗與輸入框卡鍵問題。
- 修復 `Visuals` 視角縮放解鎖在關閉後殘留鏡頭鎖定與吞掉 UI 捲動的問題，並統一全亮與寫實光影的原始光照備份。
- `ESP` 加入距離滑桿、28 個 Highlight 上限優先權、死亡自動清除與玩家列表自動同步。
- `Teleport` 新增 `T` 鍵準心傳送開關（預設關閉）、返回上一個位置、坐姿解除與書籤即時刷新／單筆刪除。

### V5.2
- FreeCam 啟用時鎖定角色位置與移動輸入，鏡頭可獨立移動，並於角色重生時自動退出。
- FreeCam 與飛行互斥，避免控制衝突。
- 新增「解鎖視角縮放限制」，支援調整最大縮放距離並於清理時還原。
