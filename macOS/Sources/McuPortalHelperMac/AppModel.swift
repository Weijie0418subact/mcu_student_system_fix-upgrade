import Foundation
import Security
import SwiftUI

enum PortalKind: String, CaseIterable, Identifiable {
    case student
    case moodle

    var id: String { rawValue }

    var title: String {
        switch self {
        case .student: "學生資訊系統"
        case .moodle: "Moodle 課程"
        }
    }

    var symbol: String {
        switch self {
        case .student: "graduationcap"
        case .moodle: "books.vertical"
        }
    }

    var homeURL: URL {
        switch self {
        case .student:
            URL(string: "https://www.mcu.edu.tw/student/new-query/default.asp")!
        case .moodle:
            URL(string: "https://moodle.mcu.edu.tw/mcu/mysemmnetcourses.php")!
        }
    }

    var profileID: UUID {
        let key = "web-profile.\(rawValue)"
        if let value = UserDefaults.standard.string(forKey: key),
           let id = UUID(uuidString: value) {
            return id
        }
        let id = UUID()
        UserDefaults.standard.set(id.uuidString, forKey: key)
        return id
    }
}

enum AppDestination: String, CaseIterable, Identifiable, Hashable {
    case dashboard
    case student
    case moodle
    case attendance
    case grades
    case schedule

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: "首頁概覽"
        case .student: PortalKind.student.title
        case .moodle: PortalKind.moodle.title
        case .attendance: "點名考勤"
        case .grades: "成績查詢"
        case .schedule: "選課課表"
        }
    }

    var symbol: String {
        switch self {
        case .dashboard: "square.grid.2x2"
        case .student: PortalKind.student.symbol
        case .moodle: PortalKind.moodle.symbol
        case .attendance: "checklist"
        case .grades: "chart.bar.xaxis"
        case .schedule: "calendar"
        }
    }

    var portal: PortalKind? {
        switch self {
        case .moodle: .moodle
        case .student, .attendance, .grades, .schedule: .student
        case .dashboard: nil
        }
    }

    var url: URL? {
        switch self {
        case .dashboard: nil
        case .student: PortalKind.student.homeURL
        case .moodle: PortalKind.moodle.homeURL
        case .attendance:
            URL(string: "https://www.mcu.edu.tw/student/new-query/att_abs/index.asp?data=1")
        case .grades:
            URL(string: "https://www.mcu.edu.tw/student/new-query/Default_AspNet.asp?n=webmcu221")
        case .schedule:
            URL(string: "https://www.mcu.edu.tw/student/new-query/Default_AspNet.asp?n=SEL_QUERY_M")
        }
    }
}

struct AppNotice: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let message: String
    let isError: Bool
}

@MainActor
final class AppModel: ObservableObject {
    @Published var selection: AppDestination? = .dashboard
    @Published var notice: AppNotice?
    @Published var studentSession = PortalSession(kind: .student)
    @Published var moodleSession = PortalSession(kind: .moodle)

    init() {
        UserDefaults.standard.register(defaults: [
            "student.autoFill": true,
            "student.autoLogin": true,
            "moodle.autoFill": true,
            "moodle.autoLogin": true,
            "credentials.useSameForMoodle": true
        ])
        studentSession.onNotice = { [weak self] title, message, isError in
            self?.showNotice(title: title, message: message, isError: isError)
        }
        moodleSession.onNotice = { [weak self] title, message, isError in
            self?.showNotice(title: title, message: message, isError: isError)
        }
        studentSession.loadIfNeeded()
        moodleSession.loadIfNeeded()
    }

    var activeSession: PortalSession? {
        guard let portal = selection?.portal else { return nil }
        switch portal {
        case .student: return studentSession
        case .moodle: return moodleSession
        }
    }

    func select(_ destination: AppDestination) {
        selection = destination
    }

    func openSelection(_ destination: AppDestination) {
        guard let session = activeSession, let url = destination.url else { return }
        session.navigate(to: url)
    }

    func session(for portal: PortalKind) -> PortalSession {
        portal == .student ? studentSession : moodleSession
    }

    func showNotice(title: String, message: String, isError: Bool = false) {
        notice = AppNotice(title: title, message: message, isError: isError)
    }

    func clearCookies(for portal: PortalKind) {
        session(for: portal).clearWebsiteData()
    }
}

enum CredentialStore {
    static func password(for portal: PortalKind) -> String? {
        let account = portal.rawValue
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "tw.edu.mcu.McuPortalHelperMac",
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    static func save(password: String, for portal: PortalKind) throws {
        let account = portal.rawValue
        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "tw.edu.mcu.McuPortalHelperMac",
            kSecAttrAccount as String: account
        ]
        let data = Data(password.utf8)

        if password.isEmpty {
            let status = SecItemDelete(baseQuery as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else {
                throw KeychainError(status: status)
            }
            return
        }

        let update: [String: Any] = [kSecValueData as String: data]
        let status = SecItemUpdate(baseQuery as CFDictionary, update as CFDictionary)
        if status == errSecItemNotFound {
            var insert = baseQuery
            insert[kSecValueData as String] = data
            let insertStatus = SecItemAdd(insert as CFDictionary, nil)
            guard insertStatus == errSecSuccess else {
                throw KeychainError(status: insertStatus)
            }
        } else if status != errSecSuccess {
            throw KeychainError(status: status)
        }
    }
}

struct KeychainError: LocalizedError {
    let status: OSStatus
    var errorDescription: String? {
        SecCopyErrorMessageString(status, nil) as String? ?? "無法安全儲存密碼。"
    }
}
