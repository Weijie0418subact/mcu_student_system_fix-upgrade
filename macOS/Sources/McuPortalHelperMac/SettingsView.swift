import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage("student.username") private var studentUsername = ""
    @AppStorage("moodle.username") private var moodleUsername = ""
    @AppStorage("credentials.useSameForMoodle") private var useSameCredentials = true
    @AppStorage("student.autoFill") private var studentAutoFill = true
    @AppStorage("student.autoLogin") private var studentAutoLogin = true
    @AppStorage("moodle.autoFill") private var moodleAutoFill = true
    @AppStorage("moodle.autoLogin") private var moodleAutoLogin = true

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
                Toggle("自動填入帳密", isOn: $moodleAutoFill)
                Toggle("啟動時自動登入", isOn: $moodleAutoLogin)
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
            saveError = nil
            model.showNotice(title: "設定已儲存", message: "密碼已安全儲存於 macOS 鑰匙圈。")
        } catch {
            saveError = error.localizedDescription
        }
    }
}
