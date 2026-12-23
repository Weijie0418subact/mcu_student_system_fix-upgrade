import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(ThemeManager.self) private var themeManager

    @AppStorage("student.username") private var studentUsername = ""
    @AppStorage("moodle.username") private var moodleUsername = ""
    @AppStorage("credentials.useSameForMoodle") private var useSameCredentials = true
    @AppStorage("student.autoFill") private var studentAutoFill = true
    @AppStorage("student.autoLogin") private var studentAutoLogin = true
    @AppStorage("moodle.autoFill") private var moodleAutoFill = true
    @AppStorage("moodle.autoFillPassword") private var moodleAutoFillPassword = false
    @AppStorage("moodle.autoLogin") private var moodleAutoLogin = true
    @AppStorage("student.autoFixCookieErrors") private var autoFixCookieErrors = true

    @State private var studentPassword = ""
    @State private var moodlePassword = ""
    @State private var saveError: String?

    var body: some View {
        @Bindable var theme = themeManager

        NavigationStack {
            Form {
                Section("學生資訊系統") {
                    TextField("學號", text: $studentUsername)
                        .textContentType(.username)
                        .keyboardType(.asciiCapable)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)

                    SecureField("密碼（儲存於鑰匙圈）", text: $studentPassword)
                        .textContentType(.password)

                    Toggle("自動填入帳密", isOn: $studentAutoFill)
                        .tint(themeManager.buttonColor)

                    Toggle("啟動時自動登入", isOn: $studentAutoLogin)
                        .tint(themeManager.buttonColor)
                }

                Section {
                    Toggle("使用學生系統相同帳密", isOn: $useSameCredentials)
                        .tint(themeManager.buttonColor)

                    if !useSameCredentials {
                        TextField("Moodle 帳號", text: $moodleUsername)
                            .textContentType(.username)
                            .keyboardType(.asciiCapable)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)

                        SecureField("Moodle 密碼（儲存於鑰匙圈）", text: $moodlePassword)
                            .textContentType(.password)
                    }

                    Toggle("自動填入學號", isOn: $moodleAutoFill)
                        .tint(themeManager.buttonColor)

                    Toggle("自動填入密碼", isOn: $moodleAutoFillPassword)
                        .tint(themeManager.buttonColor)

                    Toggle("啟動時自動登入", isOn: $moodleAutoLogin)
                        .tint(themeManager.buttonColor)
                        .disabled(!moodleAutoFillPassword)
                } header: {
                    Text("Moodle 課程")
                } footer: {
                    if !moodleAutoFillPassword {
                        Text("目前僅自動填入學號，密碼留給你手動輸入；若 Moodle 密碼與學生系統相同，可開啟自動填入密碼與自動登入。")
                    }
                }

                Section {
                    Button {
                        save()
                    } label: {
                        Label("儲存帳密並重新連線", systemImage: "checkmark.shield.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                    .tint(themeManager.buttonColor)
                } footer: {
                    Text("帳密僅加密儲存於本機鑰匙圈，絕不上傳任何第三方伺服器。")
                }

                if let saveError {
                    Section {
                        Label(saveError, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                    }
                }

                Section("外觀與主題設定") {
                    Picker("介面外觀", selection: $theme.appearanceMode) {
                        ForEach(AppAppearanceMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }

                    NavigationLink {
                        ThemeSettingsView()
                    } label: {
                        HStack {
                            Label("主題色與元件配色", systemImage: "paintpalette.fill")
                            Spacer()
                            Circle()
                                .fill(themeManager.primaryColor)
                                .frame(width: 16, height: 16)
                        }
                    }
                }

                Section("系統與修復") {
                    Toggle("自動修復學生系統 Cookie 錯誤", isOn: $autoFixCookieErrors)
                        .tint(themeManager.buttonColor)

                    Button {
                        model.studentSession.clearWebsiteData()
                    } label: {
                        Label("清除學生系統 Cookie", systemImage: "trash")
                    }
                    .tint(.orange)

                    Button {
                        model.moodleSession.clearWebsiteData()
                    } label: {
                        Label("清除 Moodle Cookie", systemImage: "trash")
                    }
                    .tint(.orange)

                    Button {
                        model.dashboardSync.clearCache()
                        model.showNotice(title: "快取已清除", message: "本機課表與成績快取已移除。")
                    } label: {
                        Label("清除首頁同步快取", systemImage: "arrow.counterclockwise")
                    }
                    .tint(themeManager.buttonColor)

                    Button {
                        themeManager.isShowingReplaySplash = true
                    } label: {
                        Label("重播開機 Logo 載入動畫", systemImage: "play.circle.fill")
                    }
                    .tint(themeManager.buttonColor)
                }

                Section {
                    LabeledContent("App 版本") {
                        AppVersionBadgeView(badgeTint: themeManager.primaryColor)
                    }
                    LabeledContent("執行環境") {
                        Text("LiveContainer / iOS 原生相容")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("關於銘傳校務助手")
                } footer: {
                    Text("本版本為純單一執行目標（無小工具擴充套件），專為 LiveContainer 與側載環境最佳化。")
                }
            }
            .navigationTitle("設定")
            .task {
                studentPassword = CredentialStore.password(for: .student) ?? ""
                moodlePassword = CredentialStore.password(for: .moodle) ?? ""
            }
        }
    }

    private func save() {
        do {
            try CredentialStore.save(password: studentPassword, for: .student)
            if !useSameCredentials {
                try CredentialStore.save(password: moodlePassword, for: .moodle)
            }
            model.credentialsDidChange()
            saveError = nil
            model.showNotice(title: "設定已儲存", message: "密碼已安全儲存，並已依新設定重新連線校務系統。")
        } catch {
            saveError = error.localizedDescription
        }
    }
}
