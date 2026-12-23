<div align="center">

<img src="Assets/AppIcon.png" alt="McuPortalHelper Icon" width="128" height="128" />

# 銘傳大學校園系統小幫手 McuPortalHelper

**專為銘傳大學學生打造的 Windows · macOS · iOS · Android 四平台原生校務輔助工具**

*學生系統與 Moodle 雙環境隔離 · `Error_Msg.asp` 自動修復 · 本機安全自動登入 · 課表 / 成績 / 課程狀態即時同步 · 八項點名考勤捷徑 · PostLedger 風格主題配色*

![Windows](https://img.shields.io/badge/Windows-v1.0.7_%5Bbuild10%5D-0078d4?style=flat&logo=windows&logoColor=white)
![macOS](https://img.shields.io/badge/macOS-1.0.1_%5Bbuild8%5D-2ea043?style=flat&logo=apple&logoColor=white)
![iOS](https://img.shields.io/badge/iOS_(LiveContainer)-1.0.0_%5Bbuild3%5D-0969da?style=flat&logo=apple&logoColor=white)
![Android](https://img.shields.io/badge/Android-1.0.0_%5Bbuild1%5D_%7C_Compose-3ddc84?style=flat&logo=android&logoColor=white)

[快速下載](#-安裝方式) · [核心特色](#-核心特色) · [各平台亮點](#-各平台亮點) · [從原始碼建置](#-從原始碼建置) · [專案結構](#-專案結構) · [隱私聲明](#-隱私與免責聲明)

</div>

---

| 平台 | 最新版本 | 技術架構 | 系統需求 | 下載 |
| :--- | :--- | :--- | :--- | :--- |
| **Windows** | `v1.0.7 [build10]` | WinUI 3 · .NET 10 · WebView2 | Windows 10 (19041+) / 11 (x64) | [前往 Release](https://github.com/Weijie0418subact/mcu_student_system_fix-upgrade/releases/tag/v1.0.7) |
| **macOS** | `1.0.1 [build8]` | Swift · SwiftUI · WebKit | macOS 14 Sonoma+ (Universal) | [前往 Release](https://github.com/Weijie0418subact/mcu_student_system_fix-upgrade/releases/tag/macos-v1.0.1-build8) |
| **iOS** | `1.0.0 [build3]` | Swift · SwiftUI · WebKit | iOS 17.0+ (LiveContainer / 側載 `.ipa`) | [前往 Release](https://github.com/Weijie0418subact/mcu_student_system_fix-upgrade/releases/tag/ios-v1.0.0-build3) |
| **Android (AOS)** | `1.0.0 [build1]` | Kotlin · Jetpack Compose · Material 3 | Android 8.0+ (API 26+) `.apk` | [前往 Release](https://github.com/Weijie0418subact/mcu_student_system_fix-upgrade/releases/tag/aos-v1.0.0-build1) |

---

## 核心特色

- **雙系統獨立運作與 Cookie 自動修復**：學生資訊系統與 Moodle 獨立管理，自動偵測 `Error_Msg.asp` 與常見 Session 逾時並自動清除重連。
- **穩定自動登入（含 Moodle 密碼防清空修正）**：支援本機安全儲存憑證與啟動自動登入，並針對 Moodle `core/togglesensitive` 非同步替換 DOM 的行為進行 `MutationObserver` 防護，確保自動填入密碼與自動登入穩定生效。
- **原生首頁概覽 Dashboard**：
  - 即時同步本學期修課清單與缺課燈號（`🟢`／`🟡`／`🔴`），點擊課程即可檢視教學大綱。
  - 背景解析選課課表（`sel2_CourseSchedule.aspx`）與學期課表備援（`sel-5-2.asp`）。
  - 自動同步 `mcu221.aspx` 成績查詢速覽。
  - 內建 8 項點名考勤快速入口（一般假、預先請假、考試請假、週累計、週明細、單科請假、點名資料輸入、注意事項）。
- **PostLedger 風格行動端主題與自動縮放課表**：iOS 與 Android 版內建 8 組年輕活潑主題色、淺色／深色／跟隨系統模式，並提供自動依螢幕寬度縮放、免左右滑動的完整一週課表。

---

## 各平台亮點

### Windows（WinUI 3 + WebView2）
- 三層式視窗導覽列、釘選分頁與獨立雙 Profile 隔離（`Profiles\Student` / `Profiles\Moodle`）。
- Windows DPAPI 本機加密儲存憑證，不儲存明文。

### macOS（SwiftUI + WebKit）
- 遵循 Apple HIG 設計可摺疊點名考勤側欄、網址列 Home 首頁鍵，點擊釘選分頁連結自動開啟獨立新分頁。
- 密碼存放於 macOS 鑰匙圈；提供 Apple Silicon + Intel 通用版 `.dmg` / `.zip`。

### iOS（LiveContainer 專用，SwiftUI + WebKit）
- **純單一 App Target（無小工具擴充套件、無特殊 Entitlements）**，專為 **LiveContainer** 與側載環境最佳化。
- 參考 PostLedger 打造的漸層 Hero 總覽卡、8 組主題色＋細部元件獨立配色、開機動畫與單日／整週自動縮放課表。
- 學生系統網頁注入手機端 `viewport` 與單欄大字體直式排版，閱讀與點擊更舒適。

### Android / AOS（Jetpack Compose + Material 3）
- 原生 Material 3 介面搭配 8 組主題色與跟隨系統／淺色／深色切換。
- 內建單日課表與免左右滑動自動縮放整週課表、手機版單欄學生系統主題、Moodle 密碼防清空自動登入與 `Error_Msg.asp` 自動修復。

---

## 安裝方式

- **Windows**：下載 `McuPortalHelper-Setup-v1.0.7-build10.exe` 執行安裝（無需系統管理員權限）。
- **macOS**：下載 `McuPortalHelper-macOS-1.0.1-build8-universal.dmg` 拖入「應用程式」；首次開啟若遇 Gatekeeper 提示，請在 Finder 按住 Control 點擊選擇「打開」。
- **iOS**：下載 `McuPortalHelper-iOS-1.0.0-build3.ipa`，直接匯入 **LiveContainer**（或 SideStore / AltStore）安裝即可。
- **Android**：下載 `McuPortalHelper-AOS-1.0.0-build1.apk`，直接於手機點擊安裝即可。

---

## 從原始碼建置

```powershell
# Windows (WinUI 3 / .NET 10)
dotnet restore
dotnet build -c Release -p:Platform=x64
```

```bash
# macOS (Swift Package)
swift test --package-path macOS
swift build --package-path macOS --configuration release

# iOS (XcodeGen + xcodebuild)
(cd iOS && xcodegen generate --spec project.yml)
xcodebuild -project iOS/McuPortalHelperiOS.xcodeproj -scheme McuPortalHelperiOS -configuration Release -sdk iphoneos CODE_SIGNING_ALLOWED=NO

# Android (Gradle 8.9 / JDK 17)
gradle -p android assembleRelease
```

---

## 專案結構

```text
mcu_student_system_fix-upgrade/
├── Assets/                    # 共用 App Icon (.ico / .png)
├── Models/ Services/ Views/   # Windows WinUI 3 (.NET 10) 原始碼
├── installer/                 # Windows Inno Setup 安裝檔腳本
├── macOS/                     # macOS SwiftUI + WebKit 原生 App
├── iOS/                       # iOS SwiftUI + WebKit (LiveContainer 專用)
├── android/                   # Android Jetpack Compose + Material 3 App
└── .github/workflows/
    ├── macos-release.yml      # macOS Universal .dmg/.zip 自動發版
    ├── ios-release.yml        # iOS Unsigned .ipa 自動發版
    └── android-release.yml    # Android Signed .apk 自動發版
```

---

## 隱私與免責聲明

- 本程式四個平台皆為純本機客戶端工具，**不會**將使用者的帳號、密碼、課表、成績或任何個人資料上傳至第三方伺服器。
- 本專案為學生自主開發之非官方輔助工具，與銘傳大學官方無隸屬關係。
