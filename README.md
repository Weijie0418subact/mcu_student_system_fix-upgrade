<div align="center">

<img src="Assets/AppIcon.png" alt="McuPortalHelper Icon" width="128" height="128" />

# 銘傳大學校園系統小幫手 McuPortalHelper

**專為銘傳大學學生打造的 Windows + macOS 雙平台原生校務輔助工具**

*學生系統與 Moodle 雙環境 Cookie 隔離 · `Error_Msg.asp` 自動修復 · 本機加密自動登入 · 課表 / 成績 / 課程狀態即時同步 · 八項點名考勤捷徑 · 現代化原生介面*

![macOS Stable](https://img.shields.io/badge/macOS_Stable-1.0.0_%5Bbuild5%5D_(stable)-2ea043?style=flat&logo=apple&logoColor=white)
![macOS Support](https://img.shields.io/badge/macOS_Support-14.0+_%7C_SwiftUI_%2B_WebKit-0969da?style=flat)
![Windows Stable](https://img.shields.io/badge/Windows_Stable-v1.0.7_%5Bbuild10%5D-0078d4?style=flat&logo=windows&logoColor=white)
![Windows Tech](https://img.shields.io/badge/Windows_Tech-WinUI_3_%2B_.NET_10_%2B_WebView2-512bd4?style=flat)
![Privacy](https://img.shields.io/badge/Privacy-DPAPI_%2F_Keychain_本機加密-d97706?style=flat)

[快速下載](#-安裝方式) · [核心特色](#-核心特色) · [Windows 版](#windows-版winui-3--webview2) · [macOS 原生版](#macos-原生版swiftui--webkit) · [從原始碼建置](#-從原始碼建置) · [專案結構](#-專案結構) · [隱私聲明](#-隱私與免責聲明)

</div>

---

| 平台 | 最新版本 | 技術架構 | 系統需求 | 下載 |
| :--- | :--- | :--- | :--- | :--- |
| **Windows** | `v1.0.7 [build10]` | WinUI 3 · .NET 10 · WebView2 | Windows 10 (19041+) / 11 (x64) | [前往 Releases](https://github.com/Weijie0418subact/mcu_student_system_fix-upgrade/releases/tag/v1.0.7) |
| **macOS** | `macOS 1.0.0 [build5] (stable)` | Swift · SwiftUI · WebKit | macOS 14 Sonoma+ (Universal) | [前往 Releases](https://github.com/Weijie0418subact/mcu_student_system_fix-upgrade/releases/tag/macos-v1.0.1) |

---

## 核心特色

- **雙系統環境隔離**：學生資訊系統與 Moodle 使用各自獨立的瀏覽器資料庫，清除學生系統 Cookie 不影響 Moodle 登入狀態。
- **Cookie / Session 自動修復**：自動偵測 `Error_Msg.asp` 與常見 Session 逾時錯誤，在安全重試上限內清除網站資料並重新連線。
- **本機加密帳密與自動登入**：Windows 使用 DPAPI、macOS 使用鑰匙圈（Keychain）安全儲存憑證，不保存明文密碼，也不將資料上傳至第三方伺服器。
- **原生首頁概覽 Dashboard**：
  - 自動同步本學期課程清單與缺課燈號（`🟢`／`🟡`／`🔴`），點擊課程即可開啟教學大綱。
  - 背景解析 `sel2_CourseSchedule.aspx` 方塊課表（非選課期間自動切換至 `sel-5-2.asp` 備援）。
  - 自動同步 `mcu221.aspx` 成績查詢速覽與完整欄位。
  - 內建 8 項點名考勤快捷入口（一般假、預先請假、考試請假、週累計、週明細、單科請假、點名資料輸入、注意事項）。
- **現代化校務介面**：重製學生系統首頁與考勤頁面排版，保留原始完整功能選單，同時維持 Moodle 原生體驗。

---

## 平台功能說明

### Windows 版（WinUI 3 + WebView2）
- **三層式視窗導覽**：整合校徽標題列、釘選分頁（首頁概覽／學生系統／Moodle）與精簡網址工具列，外部連結自動以子分頁開啟。
- **外觀設定**：可切換「現代淺色樣式」或「原始網頁」，每次啟動預設載入淺色模式。
- **穩定頁面切換與提示**：考勤頁面完成樣式套用後再顯示，操作與錯誤訊息透過右下角可關閉通知呈現。
- **加密儲存位置**：憑證以 `DataProtectionProvider("LOCAL=user")` 加密儲存於 `%LocalAppData%\McuPortalHelper\settings.json`；瀏覽器設定檔隔離於 `Profiles\Student` 與 `Profiles\Moodle`。

### macOS 原生版（SwiftUI + WebKit）
- **原生 Apple 體驗**：遵循 Apple Human Interface Guidelines 實作側邊欄、工具列與常駐分頁；macOS 26 使用 **Liquid Glass**，macOS 14–25 使用系統材質。
- **深色原生殼層 / 淺色網頁**：原生介面採深色外觀，校務系統、考勤、課表、成績與 Moodle 網頁固定以淺色呈現並套用現代化排版。
- **課表與成績同步修正 (`build5`)**：修正因 `Default_AspNet.asp` 重新導向追蹤、跳轉中斷錯誤及離屏 `WKWebView` 處理造成的同步失敗，並優先從已登入的主視窗擷取課程清單。
- **Moodle 安全登入預設**：預設僅自動填入學號，密碼由使用者手動輸入；可視需求於設定中啟用密碼填入與自動登入。
- **首次開啟說明**：目前採 ad-hoc 簽署（尚未 Developer ID 公證）。若 Gatekeeper 阻擋，請在 Finder 對 App 按住 Control 點擊並選擇「打開」。

---

## 安裝方式

### Windows
1. 前往 [Releases](https://github.com/Weijie0418subact/mcu_student_system_fix-upgrade/releases) 下載 `McuPortalHelper-Setup-v1.0.7-build10.exe`。
2. 執行安裝精靈（預設安裝至 `AppData\Local\Programs\McuPortalHelper`，無需系統管理員權限）。
3. 啟動後開啟右上角「**設定**」輸入學號與密碼，儲存後即可自動登入並同步概覽資料。

> **需求備註**：Windows 11 通常已內建 WebView2 Runtime；Windows 10 若尚未安裝，請至[微軟 WebView2 官網](https://developer.microsoft.com/microsoft-edge/webview2/)下載 Evergreen Runtime。安裝檔已內含 .NET 10 與 Windows App Runtime，無需另行安裝 SDK。不支援 Windows ARM64 與 Linux。

### macOS
1. 前往 [macOS 1.0.0 [build5] (stable) Release](https://github.com/Weijie0418subact/mcu_student_system_fix-upgrade/releases/tag/macos-v1.0.1) 下載 `McuPortalHelper-macOS-1.0.1-universal.dmg` 或 `.zip`。
2. 將 **銘傳校務助手** 拖曳至 `Applications` 資料夾。
3. 首次開啟後於設定中輸入帳密，系統會安全存放於 macOS 鑰匙圈。

---

## 從原始碼建置

### Windows
環境需求：.NET 10 SDK、Windows 10/11 SDK (`10.0.26100.0`)、Inno Setup 6（製作安裝檔用）。

```powershell
# 還原與建置
dotnet restore
dotnet build -c Release -p:Platform=x64

# 發布獨立執行版本 (Self-Contained)
dotnet publish -c Release -p:Platform=x64 -r win-x64 --self-contained true -p:WindowsAppSDKSelfContained=true -o publish\win-x64

# 製作安裝檔
& "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" installer\McuPortalHelper.iss
```

### macOS
環境需求：macOS 26 SDK 與 Swift 工具鏈。

```bash
swift test --package-path macOS
swift build --package-path macOS --configuration release
```

GitHub Actions 會在 macOS runner 上執行測試、分別編譯 Apple Silicon 與 Intel 版本、打包 Universal `.app`，並於推送 `macos-v*` 標籤時自動建立 GitHub Release。

---

## 專案結構

```text
mcu_student_system_fix-upgrade/
├── Assets/                    # 應用程式圖示 (.ico / .png)
├── Models/                    # Windows 設定與 Dashboard 資料模型
├── Services/
│   ├── PortalScripts.cs       # 學生系統 / 考勤主題、自動登入與資料解析腳本
│   └── SettingsService.cs     # Windows DPAPI 加密設定與雙 Profile 路徑管理
├── Views/
│   ├── DashboardView.xaml*    # WinUI 3 原生首頁概覽
│   └── SettingsDialog.xaml*   # 帳密與偏好設定對話框
├── installer/
│   └── McuPortalHelper.iss    # Inno Setup 安裝檔腳本
├── macOS/
│   ├── Package.swift          # Swift Package 定義
│   ├── Sources/               # SwiftUI、WebKit、Keychain 與同步服務實作
│   └── Tests/                 # 資料解析單元測試
├── .github/workflows/
│   └── macos-release.yml      # Universal macOS 建置與發版流程
├── App.xaml*                  # Windows 應用程式進入點
├── MainWindow.xaml*           # 主視窗殼層與 WebView2 分頁管理
└── McuPortalHelper.csproj     # WinUI 3 (.NET 10) 專案檔
```

---

## 隱私與免責聲明

- 本程式為純本機桌面工具，**不會**將使用者的帳號、密碼、課表、成績或任何個人資料傳送至第三方伺服器。
- Windows 憑證透過 DPAPI 加密、macOS 憑證存放於系統鑰匙圈，僅限本機目前使用者帳號存取。
- 本專案為學生自主開發之非官方輔助工具，與銘傳大學無隸屬關係。
