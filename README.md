# 銘傳大學校園系統小幫手 (McuPortalHelper)

一款使用 **WinUI 3 + WebView2** 打造的 Windows 桌面應用程式，專門解決銘傳大學學生資訊系統常見的 Cookie / Session 錯誤（`Error_Msg.asp`）、提供雙系統獨立環境隔離與自動登入，並以現代化的 **WinUI 3 / Material Design 3** 重新設計首頁概覽與學生系統介面。

Windows 版目前版本：**v1.0.7 [build10]**

macOS 原生版：**1.0.0 [build 4]**

---

## ✨ 主要功能

### 1. 獨立 Cookie 隔離與自動修復
- **雙環境完全隔離**：學生資訊系統與 Moodle 使用各自獨立的 WebView2 資料夾（`%LocalAppData%\McuPortalHelper\Profiles\Student` 與 `Moodle`），清除學生系統 Cookie **不會影響 Moodle 登入狀態**。
- **自動攔截修復**：偵測到 `Error_Msg.asp` 或「處理 URL 伺服器發生錯誤／資料遺失／Session 逾時」彈窗時，自動清除學生系統 Cookie 並導回登入頁重新連線。
- **一鍵重置**：網址列與頂部「工具」選單皆提供「清 Cookie 重登」功能。

### 2. 加密記住帳密與啟動自動登入
- **本機 DPAPI 加密**：帳密透過 Windows 原生 `DataProtectionProvider("LOCAL=user")` 加密儲存於 `%LocalAppData%\McuPortalHelper\settings.json`，不儲存明文。
- **雙系統自動登入**：支援設定學生系統與 Moodle 各自獨立帳密（或勾選共用同一組帳密）。程式啟動時即同步自動登入雙系統，Moodle 登入後會自動導向 `https://moodle.mcu.edu.tw/mcu/mysemmnetcourses.php`。

### 3. 首頁概覽 Dashboard（WinUI 3 原生介面）
- **雙系統快速切換**：一鍵切換至「學生資訊系統」或「Moodle 課程」。
- **本學期現代化課表**：背景自動解析 `sel2_CourseSchedule.aspx`（若非選課期間自動切換至 `sel-5-2.asp`），輸出彩色圓角週課表卡片，並自動隱藏空白週末／晚間節次。
- **成績查詢速覽**：自動同步 `mcu221.aspx` 成績表並提供完整成績頁快捷入口。
- **課程列表與缺課燈號**：即時顯示本學期修課清單與 `🟢`／`🟡`／`🔴` 缺課狀態燈號，點擊課程可直接開啟教學大綱。
- **點名考勤快速入口**：8 項考勤功能（一般假、預先請假、考試請假、週累計、週明細、單科請假、點名資料輸入、注意事項）一鍵直達。
- **穩定頁面切換**：考勤頁面會在主題與介面轉換完成後顯示，降低切換選單時短暫閃現原始網頁的情況。
- **考勤個人資訊卡**：重新整理「平時點名考勤系統」標題與登入者資訊的呈現，並以淺藍色標示學號與姓名。
- **完整表格主題**：統一考勤內容表格與成績摘要表格樣式；考勤假別卡片保留正確項目名稱。
- **右下角通知**：操作與錯誤訊息以可關閉、自動消失的右下角提示顯示。
- **淺色啟動預設**：每次開啟程式均先載入淺色模式。

### 4. 學生資訊系統與考勤系統視覺重製
- **Material Design 3 + Bento 排版**：重新編排 `Default.asp` 首頁，移除舊版大橫幅與圖片按鈕，完整保留原本 8 大分類與下拉選單項目。
- **點名考勤系統去舊換新**：移除舊版綠色背景與橫幅圖片，重製為均衡雙欄工作區與 2×2 請假卡片。
- **外觀設定**：在「設定」內選擇 **✨ 現代淺色樣式**或**🏛️ 顯示原始網頁**；深色模式因部分頁面相容性問題暫時停用，Moodle 維持原生介面。

### 5. VS Code / macOS 風格三層式導覽列
- **第一層**：校徽 App Icon +「系統／工具」功能選單 + 拖曳標題列與 **設定**；外觀選項集中於設定，不占用導覽列。
- **第二層**：分頁列（釘選首頁概覽、學生資訊系統、Moodle 課程，另開視窗會自動以可關閉子分頁開啟）。
- **第三層**：精簡麵包屑／網址列與常用操作。

---

## 💻 支援系統與需求

- **支援作業系統**：Windows 10 版本 19041 以上、Windows 11，僅支援 x64。
- **必要元件**：Microsoft Edge WebView2 Runtime。Windows 11 通常已內建；Windows 10 若尚未安裝，請由[微軟 WebView2 官網](https://developer.microsoft.com/microsoft-edge/webview2/)安裝 Evergreen Runtime。
- **執行環境**：發布安裝檔內含 .NET 10 與 Windows App Runtime（Self-Contained），一般使用者不需另外安裝 .NET SDK。
- **網路與帳號**：需可連線至銘傳大學學生資訊系統及 Moodle，並使用有效的校園帳號；自動登入需先於應用程式設定帳密。
- **Windows 版平台限制**：不支援 Linux 與 Windows ARM64。

---

## 🍎 macOS 原生版本

macOS 版以 **Swift、SwiftUI、WebKit** 獨立實作，不依賴 WinUI 3、.NET 或 WebView2，並依照 [Apple Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/) 採用原生側邊欄、工具列、系統字體與標準控制項；macOS 26 使用 SwiftUI **Liquid Glass**，macOS 14–25 使用系統材質作為相容呈現。

- **支援系統**：macOS 14 Sonoma 或更新版本；提供 Apple Silicon 與 Intel 通用版。
- **功能移植**：本學期課程與缺課燈號、課表解析（選課期間方塊課表與一般課表備援）、成績各欄位同步，並在登入後自動更新；亦可手動重新同步。
- **校務入口**：學生資訊系統、Moodle、完整課表／成績查詢及八項點名考勤快捷入口。
- **深色原生介面、淺色網頁**：App、側邊欄、設定與概覽採深色外觀；學生系統、考勤、成績、課表及 Moodle 網頁固定以淺色呈現。
- **現代淺色頁面**：將 Windows 版學生首頁 Bento 版面、登入區、課程狀態、公告／校園連結、考勤導覽與請假卡片，以及成績／課表表格樣式移植至 macOS WebKit。
- **原生概覽**：卡片式課程、當日課程、週課表、成績與考勤捷徑；學生系統與 Moodle 分頁常駐，切換時保留登入與頁面狀態。
- **登入與同步**：以全頁面登出標記確認學生系統登入，避免因標記不在課程表容器內而誤判未登入；等待課表／成績表載入完成後再擷取。
- **Moodle 登入**：預設只自動填入學號，密碼留給使用者手動輸入；可在設定中另行啟用密碼填入與自動登入，避免錯誤的共用密碼造成登入失敗。
- **錯誤修復**：有限次數自動修復學生系統 `Error_Msg.asp` Cookie/Session 問題，避免無限重試。
- **帳密安全**：密碼存放於 macOS 鑰匙圈；學生系統與 Moodle 使用獨立的持久化 WebKit 網站資料庫。
- **自動登入**：可在設定中開啟帳密填入與登入；只會向對應的銘傳校務網域填入憑證。
- **安裝檔**：前往 [macOS 1.0.0 build 4 Release](https://github.com/Weijie0418subact/mcu_student_system_fix-upgrade/releases/tag/macos-v1.0.0-build4)，下載 `.dmg` 或 `.zip`。
- **首次開啟**：目前安裝包採 ad-hoc 簽署、尚未使用 Developer ID 簽署及公證；若 Gatekeeper 阻擋，請在 Finder 對 App 按住 Control 點擊並選擇「打開」。

### 建置 macOS 版

需要 macOS 26 SDK 與 Swift 工具鏈；在專案根目錄執行：

```bash
swift test --package-path macOS
swift build --package-path macOS --configuration release
```

GitHub Actions 會先測試資料解析，再編譯 Apple Silicon 與 Intel 版本、封裝通用 `.app`，並建立 `.dmg` 與 `.zip`。推送 `macos-v*` 標籤即可自動建立 GitHub Release。

---

## 📥 安裝方式

1. 前往本儲存庫的 [Releases](https://github.com/Weijie0418subact/mcu_student_system_fix-upgrade/releases) 頁面。
2. Windows 下載 `McuPortalHelper-Setup-v1.0.7-build10.exe`；macOS 下載最新 `McuPortalHelper-macOS-1.0.0-build4-universal.dmg` 或 `.zip`。
3. 執行安裝檔並依精靈指示完成安裝即可（預設安裝至目前使用者的 `AppData\Local\Programs\McuPortalHelper`，無需系統管理員權限）。
4. 首次開啟請點右上角「**設定**」輸入學號與密碼，儲存後即可自動登入並同步首頁概覽。

---

## 🛠️ 從原始碼建置

### 開發環境需求
- .NET 10 SDK
- Windows 10/11 SDK (`10.0.26100.0`)
- （選用）Inno Setup 6（用於製作安裝檔）

### 建置與執行
```powershell
dotnet restore
dotnet build -c Release -p:Platform=x64
```

### 發布獨立執行版本（Self-Contained）
```powershell
dotnet publish -c Release -p:Platform=x64 -r win-x64 --self-contained true -p:WindowsAppSDKSelfContained=true -o publish\win-x64
```

### 製作 Windows 安裝檔
安裝 Inno Setup 6 後執行：
```powershell
& "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" installer\McuPortalHelper.iss
```
輸出的安裝檔位於 `installer\output\McuPortalHelper-Setup-v1.0.7-build10.exe`。

---

## 📁 專案結構

```text
McuPortalHelper/
├── Assets/                    # App Icon (.ico / .png)
├── Models/                    # 設定與 Dashboard 資料模型
├── Services/
│   ├── PortalScripts.cs       # 學生系統/考勤 Material 3 主題、自動登入與資料解析腳本
│   └── SettingsService.cs     # Windows DPAPI 加密設定與雙獨立 Profile 路徑管理
├── Views/
│   ├── DashboardView.xaml*    # WinUI 3 原生首頁概覽（課表、成績、課程列表、考勤入口）
│   └── SettingsDialog.xaml*   # 帳密與偏好設定對話框
├── installer/
│   └── McuPortalHelper.iss    # Inno Setup 安裝檔腳本
├── macOS/
│   ├── Package.swift          # Swift Package for native macOS app
│   └── Sources/               # SwiftUI, WebKit and Keychain implementation
├── .github/workflows/
│   └── macos-release.yml      # Universal macOS build and release
├── App.xaml*                  # 應用程式進入點
├── MainWindow.xaml*           # VS Code 風格三層式視窗殼層與 WebView2 分頁管理
└── McuPortalHelper.csproj     # WinUI 3 (.NET 10) 專案檔
```

---

## 🔒 隱私與資安說明

- 本程式為純本機桌面工具，**不會**將你的帳號、密碼、課表、成績或任何個人資料上傳至第三方伺服器。
- 所有密碼皆透過 Windows DPAPI 加密，僅限目前 Windows 使用者帳號在本機解密。
- 本專案為學生自主開發之輔助工具，與銘傳大學官方無隸屬關係。
