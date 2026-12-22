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

    static let attendanceEntryURL = URL(string: "https://www.mcu.edu.tw/student/new-query/att_abs/index.asp?data=1")!
    static let attendanceBaseURL = URL(string: "https://www.mcu.edu.tw/student/new-query/att_abs/")!
    static let fallbackScheduleURL = URL(string: "https://www.mcu.edu.tw/student/new-query/sel-5-2.asp")!

    var destination: AppDestination {
        self == .student ? .student : .moodle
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
    case regularLeave
    case advanceLeave
    case examLeave
    case weeklySummary
    case weeklyDetails
    case courseLeave
    case attendanceInput
    case attendanceNotices
    case grades
    case schedule

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: "首頁概覽"
        case .student: PortalKind.student.title
        case .moodle: PortalKind.moodle.title
        case .attendance: "點名考勤"
        case .regularLeave: AttendanceAction.regularLeave.title
        case .advanceLeave: AttendanceAction.advanceLeave.title
        case .examLeave: AttendanceAction.examLeave.title
        case .weeklySummary: AttendanceAction.weeklySummary.title
        case .weeklyDetails: AttendanceAction.weeklyDetails.title
        case .courseLeave: AttendanceAction.courseLeave.title
        case .attendanceInput: AttendanceAction.attendanceInput.title
        case .attendanceNotices: AttendanceAction.notices.title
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
        case .regularLeave: AttendanceAction.regularLeave.symbol
        case .advanceLeave: AttendanceAction.advanceLeave.symbol
        case .examLeave: AttendanceAction.examLeave.symbol
        case .weeklySummary: AttendanceAction.weeklySummary.symbol
        case .weeklyDetails: AttendanceAction.weeklyDetails.symbol
        case .courseLeave: AttendanceAction.courseLeave.symbol
        case .attendanceInput: AttendanceAction.attendanceInput.symbol
        case .attendanceNotices: AttendanceAction.notices.symbol
        case .grades: "chart.bar.xaxis"
        case .schedule: "calendar"
        }
    }

    var portal: PortalKind? {
        switch self {
        case .moodle: .moodle
        case .student, .attendance, .regularLeave, .advanceLeave, .examLeave,
             .weeklySummary, .weeklyDetails, .courseLeave, .attendanceInput,
             .attendanceNotices, .grades, .schedule: .student
        case .dashboard: nil
        }
    }

    var url: URL? {
        switch self {
        case .dashboard: nil
        case .student: PortalKind.student.homeURL
        case .moodle: PortalKind.moodle.homeURL
        case .attendance, .regularLeave, .advanceLeave, .examLeave, .weeklySummary,
             .weeklyDetails, .courseLeave, .attendanceInput, .attendanceNotices:
            PortalKind.attendanceEntryURL
        case .grades:
            URL(string: "https://www.mcu.edu.tw/student/new-query/Default_AspNet.asp?n=webmcu221")
        case .schedule:
            URL(string: "https://www.mcu.edu.tw/student/new-query/Default_AspNet.asp?n=SEL_QUERY_M")
        }
    }

    var attendanceAction: AttendanceAction? {
        switch self {
        case .regularLeave: .regularLeave
        case .advanceLeave: .advanceLeave
        case .examLeave: .examLeave
        case .weeklySummary: .weeklySummary
        case .weeklyDetails: .weeklyDetails
        case .courseLeave: .courseLeave
        case .attendanceInput: .attendanceInput
        case .attendanceNotices: .notices
        default: nil
        }
    }
}

struct AppNotice: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let message: String
    let isError: Bool
}

struct BrowserTab: Identifiable {
    let id: String
    let title: String
    let session: PortalSession
    let kind: PortalKind
}

@MainActor
final class AppModel: ObservableObject {
    @Published var selection: AppDestination? = .dashboard
    @Published var notice: AppNotice?
    @Published var studentSession: PortalSession
    @Published var moodleSession: PortalSession
    @Published private(set) var additionalTabs: [BrowserTab] = []
    @Published private(set) var activeBrowserTabID: String?
    let dashboardSync: DashboardSyncService
    private var lastOpenedSelection: AppDestination = .dashboard

    init() {
        let studentSession = PortalSession(kind: .student)
        let moodleSession = PortalSession(kind: .moodle)
        self.studentSession = studentSession
        self.moodleSession = moodleSession
        UserDefaults.standard.register(defaults: [
            "student.autoFill": true,
            "student.autoLogin": true,
            "moodle.autoFill": true,
            "moodle.autoFillPassword": false,
            "moodle.autoLogin": true,
            "credentials.useSameForMoodle": true,
            "student.autoFixCookieErrors": true
        ])
        if let saved = UserDefaults.standard.string(forKey: "default.destination"),
           let destination = AppDestination(rawValue: saved) {
            let launchDestination = destination.portal?.destination ?? destination
            selection = launchDestination
            lastOpenedSelection = launchDestination
        }
        dashboardSync = DashboardSyncService(
            websiteDataStore: studentSession.websiteDataStore,
            primaryWebView: studentSession.webView
        )
        dashboardSync.onNotice = { [weak self] title, message, isError in
            self?.showNotice(title: title, message: message, isError: isError)
        }
        studentSession.onNotice = { [weak self] title, message, isError in
            self?.showNotice(title: title, message: message, isError: isError)
        }
        moodleSession.onNotice = { [weak self] title, message, isError in
            self?.showNotice(title: title, message: message, isError: isError)
        }
        studentSession.onOpenNewTab = { [weak self] url in
            self?.openNewBrowserTab(url, kind: .student)
        }
        moodleSession.onOpenNewTab = { [weak self] url in
            self?.openNewBrowserTab(url, kind: .moodle)
        }
        studentSession.onAuthenticated = { [weak self] in
            Task { await self?.dashboardSync.syncNow() }
        }
        studentSession.loadIfNeeded()
        moodleSession.loadIfNeeded()
    }

    var activeSession: PortalSession? {
        if let activeBrowserTabID {
            switch activeBrowserTabID {
            case PortalKind.student.rawValue: return studentSession
            case PortalKind.moodle.rawValue: return moodleSession
            default: return additionalTabs.first { $0.id == activeBrowserTabID }?.session
            }
        }
        guard let portal = selection?.portal else { return nil }
        switch portal {
        case .student: return studentSession
        case .moodle: return moodleSession
        }
    }

    func select(_ destination: AppDestination) {
        selection = destination
        activeBrowserTabID = destination.portal?.rawValue
        UserDefaults.standard.set(destination.rawValue, forKey: "default.destination")
    }

    func selectionDidChange(_ destination: AppDestination) {
        guard lastOpenedSelection != destination else { return }
        lastOpenedSelection = destination
        select(destination)
        openSelection(destination)
    }

    func openBrowserTab(_ id: String) {
        if id == "dashboard" {
            selection = .dashboard
            activeBrowserTabID = nil
            lastOpenedSelection = .dashboard
            UserDefaults.standard.set(AppDestination.dashboard.rawValue, forKey: "default.destination")
            return
        }
        let destination: AppDestination
        if id == PortalKind.student.rawValue {
            destination = .student
        } else if id == PortalKind.moodle.rawValue {
            destination = .moodle
        } else if let tab = additionalTabs.first(where: { $0.id == id }) {
            destination = tab.kind.destination
        } else {
            return
        }
        activeBrowserTabID = id
        selection = destination
        lastOpenedSelection = destination
        UserDefaults.standard.set(destination.rawValue, forKey: "default.destination")
    }

    func closeBrowserTab(_ id: String) {
        guard let tab = additionalTabs.first(where: { $0.id == id }) else { return }
        additionalTabs.removeAll { $0.id == id }
        guard activeBrowserTabID == id else { return }
        openBrowserTab(tab.kind.rawValue)
    }

    private func openNewBrowserTab(_ url: URL, kind: PortalKind) {
        guard url.scheme?.lowercased() == "https" else {
            showNotice(title: "已封鎖不安全網址", message: "新分頁僅允許使用 HTTPS 連線。", isError: true)
            return
        }
        let session = PortalSession(kind: kind)
        session.onNotice = { [weak self] title, message, isError in
            self?.showNotice(title: title, message: message, isError: isError)
        }
        session.onOpenNewTab = { [weak self] url in
            self?.openNewBrowserTab(url, kind: kind)
        }
        let tab = BrowserTab(
            id: UUID().uuidString,
            title: url.host ?? kind.title,
            session: session,
            kind: kind
        )
        additionalTabs.append(tab)
        openBrowserTab(tab.id)
        session.navigate(to: url)
    }

    func openSelection(_ destination: AppDestination) {
        guard let session = activeSession, let url = destination.url else { return }
        if let action = destination.attendanceAction {
            session.navigateAttendance(action)
            return
        }
        session.navigate(to: url)
    }

    func openSyllabus(_ course: CourseListItem) {
        guard let url = URL(string: course.syllabusUrl),
              url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased(),
              host == "mcu.edu.tw" || host.hasSuffix(".mcu.edu.tw") else {
            showNotice(title: "無法開啟課程大綱", message: "課程連結不是受信任的銘傳校務網址。", isError: true)
            return
        }
        select(.student)
        lastOpenedSelection = .student
        studentSession.navigate(to: url)
    }

    func syncDashboard() {
        Task { await dashboardSync.syncNow() }
    }

    func credentialsDidChange() {
        studentSession.reload()
        moodleSession.reload()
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
