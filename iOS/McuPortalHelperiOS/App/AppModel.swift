import Combine
import Foundation
import SwiftUI

struct BrowserSubTab: Identifiable {
    let id: String
    let title: String
    let session: PortalSession
    let kind: PortalKind
}

struct WebAlertItem: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

@MainActor
final class AppModel: ObservableObject {
    @Published var selectedTab: MainTab = .dashboard
    @Published var notice: AppNotice?
    @Published var webAlert: WebAlertItem?

    @Published var studentSession: PortalSession
    @Published var moodleSession: PortalSession

    @Published private(set) var studentSubTabs: [BrowserSubTab] = []
    @Published private(set) var moodleSubTabs: [BrowserSubTab] = []
    @Published var activeStudentTabID: String?
    @Published var activeMoodleTabID: String?

    let dashboardSync: DashboardSyncService
    private var cancellables: Set<AnyCancellable> = []

    init() {
        UserDefaults.standard.register(defaults: [
            "student.autoFill": true,
            "student.autoLogin": true,
            "moodle.autoFill": true,
            "moodle.autoFillPassword": false,
            "moodle.autoLogin": true,
            "credentials.useSameForMoodle": true,
            "student.autoFixCookieErrors": true
        ])

        let student = PortalSession(kind: .student, isPinned: true)
        let moodle = PortalSession(kind: .moodle, isPinned: true)
        self.studentSession = student
        self.moodleSession = moodle
        self.dashboardSync = DashboardSyncService(
            websiteDataStore: student.websiteDataStore,
            primaryWebView: student.webView
        )

        dashboardSync.onNotice = { [weak self] title, message, isError in
            self?.showNotice(title: title, message: message, isError: isError)
        }
        wireCallbacks(for: student, kind: .student)
        wireCallbacks(for: moodle, kind: .moodle)

        student.onAuthenticated = { [weak self] in
            Task { await self?.dashboardSync.syncNow() }
        }

        dashboardSync.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
        student.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
        moodle.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        student.loadIfNeeded()
        moodle.loadIfNeeded()
    }

    private func wireCallbacks(for session: PortalSession, kind: PortalKind) {
        session.onNotice = { [weak self] title, message, isError in
            self?.showNotice(title: title, message: message, isError: isError)
        }
        session.onOpenNewTab = { [weak self] url in
            self?.openSubTab(url: url, kind: kind)
        }
        session.onAlert = { [weak self] title, message in
            self?.webAlert = WebAlertItem(title: title, message: message)
        }
    }

    func openSubTab(url: URL, kind: PortalKind, title: String? = nil) {
        guard url.scheme?.lowercased() == "https" else {
            showNotice(title: "已封鎖不安全網址", message: "新分頁僅允許使用 HTTPS 連線。", isError: true)
            return
        }
        let session = PortalSession(kind: kind, isPinned: false)
        wireCallbacks(for: session, kind: kind)
        let subTab = BrowserSubTab(
            id: UUID().uuidString,
            title: title ?? (url.host ?? kind.shortTitle),
            session: session,
            kind: kind
        )
        switch kind {
        case .student:
            studentSubTabs.append(subTab)
            activeStudentTabID = subTab.id
            selectedTab = .student
        case .moodle:
            moodleSubTabs.append(subTab)
            activeMoodleTabID = subTab.id
            selectedTab = .moodle
        }
        session.navigate(to: url)
    }

    func closeSubTab(id: String, kind: PortalKind) {
        switch kind {
        case .student:
            studentSubTabs.removeAll { $0.id == id }
            if activeStudentTabID == id {
                activeStudentTabID = studentSubTabs.last?.id
            }
        case .moodle:
            moodleSubTabs.removeAll { $0.id == id }
            if activeMoodleTabID == id {
                activeMoodleTabID = moodleSubTabs.last?.id
            }
        }
    }

    func openAttendance(_ action: AttendanceAction) {
        let session = PortalSession(kind: .student, isPinned: false)
        wireCallbacks(for: session, kind: .student)
        let subTab = BrowserSubTab(
            id: UUID().uuidString,
            title: action.title,
            session: session,
            kind: .student
        )
        studentSubTabs.append(subTab)
        activeStudentTabID = subTab.id
        selectedTab = .student
        session.navigateAttendance(action)
    }

    func openFullGrades() {
        openSubTab(url: PortalKind.gradesEntryURL, kind: .student, title: "成績查詢")
    }

    func openFullSchedule() {
        openSubTab(url: PortalKind.scheduleEntryURL, kind: .student, title: "選課課表")
    }

    func openSyllabus(_ course: CourseListItem) {
        guard let url = URL(string: course.syllabusUrl),
              url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased(),
              host == "mcu.edu.tw" || host.hasSuffix(".mcu.edu.tw") else {
            showNotice(title: "無法開啟課程大綱", message: "課程連結不是受信任的銘傳校務網址。", isError: true)
            return
        }
        openSubTab(url: url, kind: .student, title: course.courseName)
    }

    func syncDashboard() {
        Task { await dashboardSync.syncNow() }
    }

    func credentialsDidChange() {
        studentSession.reload()
        moodleSession.reload()
    }

    func showNotice(title: String, message: String, isError: Bool = false) {
        withAnimation(.snappy) {
            notice = AppNotice(title: title, message: message, isError: isError)
        }
    }
}
