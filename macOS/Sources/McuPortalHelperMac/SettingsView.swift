import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage("student.username") private var studentUsername = ""
    @AppStorage("moodle.username") private var moodleUsername = ""
    @AppStorage("credentials.useSameForMoodle") private var useSameCredentials = true
    @AppStorage("student.autoFill") private var studentAutoFill = true
    @AppStorage("student.autoLogin") private var studentAutoLogin = true
    @AppStorage("moodle.autoFill") private var moodleAutoFill = true
    @AppStorage("moodle.autoFillPassword") private var moodleAutoFillPassword = false
    @AppStorage("moodle.autoLogin") private var moodleAutoLogin = true
    @AppStorage("student.autoFixCookieErrors") private var autoFixCookieErrors = true
    @AppStorage("default.destination") private var defaultDestination = AppDestination.dashboard.rawValue

    @State private var studentPassword = ""
    @State private var moodlePassword = ""
    @State private var saveError: String?

    var body: some View {
        Form {
            Section("學生資訊系統") {
                TextField("學號", text: $studentUsername)
                    .textContentType(.username)
                    .autocorrectionDisabled()
                SecureField("密碼（儲存於鑰匙圈）", text: $studentPassword)
                    .textContentType(.password)
                Toggle("自動填入帳密", isOn: $studentAutoFill)
                Toggle("啟動時自動登入", isOn: $studentAutoLogin)
            }

            Section("Moodle") {
                Toggle("使用學生系統相同帳密", isOn: $useSameCredentials)
                if !useSameCredentials {
                    TextField("Moodle 帳號", text: $moodleUsername)
                        .textContentType(.username)
                        .autocorrectionDisabled()
                    SecureField("Moodle 密碼（儲存於鑰匙圈）", text: $moodlePassword)
                        .textContentType(.password)
                }
                Toggle("自動填入學號", isOn: $moodleAutoFill)
                Toggle("自動填入密碼", isOn: $moodleAutoFillPassword)
                if !moodleAutoFillPassword {
                    Text("Moodle 會自動填入學號，密碼留給你手動輸入。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Toggle("啟動時自動登入", isOn: $moodleAutoLogin)
                    .disabled(!moodleAutoFillPassword)
            }

            Section("啟動與修復") {
                Picker("啟動時開啟", selection: $defaultDestination) {
                    Text("首頁概覽").tag(AppDestination.dashboard.rawValue)
                    Text("學生資訊系統").tag(AppDestination.student.rawValue)
                    Text("Moodle 課程").tag(AppDestination.moodle.rawValue)
                }
                Toggle("自動修復學生系統 Cookie 錯誤", isOn: $autoFixCookieErrors)
                Label("App 介面使用深色外觀；所有校務與 Moodle 網頁固定使用淺色模式。", systemImage: "moon.fill")
                    .foregroundStyle(.secondary)
            }

            Section {
                Button("儲存設定") {
                    save()
                }
                .keyboardShortcut(.defaultAction)
            } footer: {
                Text("密碼只儲存在這台 Mac 的鑰匙圈；學生系統與 Moodle 的 Cookie 和網站資料彼此隔離。")
                    .foregroundStyle(.secondary)
            }

            if let saveError {
                Section {
                    Label(saveError, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red)
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("帳號與自動登入")
        .task {
            studentPassword = CredentialStore.password(for: .student) ?? ""
            moodlePassword = CredentialStore.password(for: .moodle) ?? ""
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
            model.showNotice(title: "設定已儲存", message: "密碼已安全儲存，並已依新設定重新載入校務系統。")
        } catch {
            saveError = error.localizedDescription
        }
    }
}
