import Foundation
import SwiftUI
import UIKit
@preconcurrency import WebKit

@MainActor
final class DashboardSyncService: NSObject, ObservableObject {
    @Published private(set) var snapshot: DashboardSnapshot
    @Published private(set) var isSyncing = false
    @Published private(set) var status = "尚未同步"

    var onNotice: ((String, String, Bool) -> Void)?

    private let webView: WKWebView
    private weak var primaryWebView: WKWebView?
    private let cacheURL: URL
    private var navigationContinuation: CheckedContinuation<Bool, Never>?
    private var navigationTimeoutTask: Task<Void, Never>?

    init(websiteDataStore: WKWebsiteDataStore, primaryWebView: WKWebView? = nil) {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = websiteDataStore
        webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 1280, height: 900), configuration: configuration)
        self.primaryWebView = primaryWebView

        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("McuPortalHelper", isDirectory: true)
        cacheURL = support.appendingPathComponent("dashboard.json")

        if let data = try? Data(contentsOf: cacheURL),
           let cached = try? JSONDecoder().decode(DashboardSnapshot.self, from: data) {
            snapshot = cached
            status = cached.lastSyncedAt.map(Self.formatDate) ?? "已載入本機快取"
        } else {
            snapshot = .empty
        }

        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
    }

    func syncNow() async {
        guard !isSyncing else { return }
        isSyncing = true
        status = "正在同步課程、課表與成績…"
        defer { isSyncing = false }

        do {
            let courseResponse = try await fetchCourses()
            guard courseResponse.loggedIn else {
                throw DashboardSyncError.notLoggedIn
            }

            var updated = snapshot
            updated.greeting = courseResponse.greeting
            updated.courses = courseResponse.courses
            var errors: [String] = []

            do {
                let (slots, source) = try await fetchSchedule()
                updated.schedule = slots
                updated.scheduleSource = source
            } catch {
                errors.append("課表：\(error.localizedDescription)")
            }

            do {
                updated.scores = try await fetchScores()
            } catch {
                errors.append("成績：\(error.localizedDescription)")
            }

            let syncedAt = Date()
            updated.lastSyncedAt = syncedAt
            snapshot = updated
            try saveSnapshot(updated)
            status = errors.isEmpty
                ? "同步完成・\(Self.formatDate(syncedAt))"
                : "部分同步完成"

            if errors.isEmpty {
                onNotice?("概覽資料已更新", "課程、課表與成績同步完成。", false)
            } else {
                onNotice?("概覽資料部分更新", errors.joined(separator: "\n"), true)
            }
        } catch {
            status = error.localizedDescription
            onNotice?("同步失敗", error.localizedDescription, true)
        }
    }

    func clearCache() {
        try? FileManager.default.removeItem(at: cacheURL)
        snapshot = .empty
        status = "快取已清除"
    }

    private func fetchCourses() async throws -> CourseExtraction {
        if let primaryWebView,
           primaryWebView.url?.lastPathComponent.localizedCaseInsensitiveCompare("default.asp") == .orderedSame,
           let extracted: CourseExtraction = try? await evaluate(DashboardScripts.extractCourses, in: primaryWebView),
           extracted.loggedIn {
            return extracted
        }

        guard await navigateAndWait(PortalKind.student.homeURL, timeout: 25) else {
            throw DashboardSyncError.navigationTimedOut("學生系統首頁")
        }
        return try await evaluate(DashboardScripts.extractCourses)
    }

    private func fetchSchedule() async throws -> ([ScheduleSlot], String) {
        if await navigateAndWait(PortalKind.scheduleEntryURL, timeout: 25),
           webView.url?.absoluteString.localizedCaseInsensitiveContains("sel2_CourseSchedule") == true {
            let _: [String: Bool]? = try? await evaluate(DashboardScripts.switchToBlockSchedule)
            for _ in 0..<18 {
                try? await Task.sleep(for: .milliseconds(450))
                if let result: ScheduleExtraction = try? await evaluate(DashboardScripts.extractBlockSchedule),
                   result.ready, !result.slots.isEmpty {
                    return (Self.uniqueSlots(result.slots), "選課課表")
                }
            }
        }

        guard await navigateAndWait(PortalKind.fallbackScheduleURL, timeout: 20) else {
            throw DashboardSyncError.navigationTimedOut("本學期上課課程表")
        }
        let fallback: ScheduleExtraction = try await evaluate(DashboardScripts.extractFallbackSchedule)
        guard fallback.ready else {
            throw DashboardSyncError.invalidPage("本學期上課課程表")
        }
        return (Self.uniqueSlots(fallback.slots), "本學期上課課程表")
    }

    private func fetchScores() async throws -> [ScoreRow] {
        guard await navigateAndWait(PortalKind.gradesEntryURL, timeout: 25),
              webView.url?.absoluteString.localizedCaseInsensitiveContains("mcu221") == true else {
            throw DashboardSyncError.navigationTimedOut("成績查詢")
        }
        for _ in 0..<18 {
            try? await Task.sleep(for: .milliseconds(450))
            let result: ScoreExtraction = try await evaluate(DashboardScripts.extractScores)
            if result.found {
                return result.rows
            }
        }
        throw DashboardSyncError.invalidPage("成績查詢")
    }

    private func navigateAndWait(_ url: URL, timeout: Double) async -> Bool {
        webView.stopLoading()
        return await withCheckedContinuation { continuation in
            navigationContinuation = continuation
            guard webView.load(URLRequest(url: url)) != nil else {
                finishNavigation(success: false)
                return
            }
            navigationTimeoutTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(timeout))
                guard let self, self.navigationContinuation != nil else { return }
                self.finishNavigation(success: false)
            }
        }
    }

    private func finishNavigation(success: Bool) {
        navigationTimeoutTask?.cancel()
        navigationTimeoutTask = nil
        let continuation = navigationContinuation
        navigationContinuation = nil
        continuation?.resume(returning: success)
    }

    private func evaluate<T: Decodable>(_ script: String, in targetWebView: WKWebView? = nil) async throws -> T {
        let activeWebView = targetWebView ?? webView
        let value: Any = try await withCheckedThrowingContinuation { continuation in
            activeWebView.evaluateJavaScript(script) { result, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if let result {
                    continuation.resume(returning: result)
                } else {
                    continuation.resume(throwing: DashboardSyncError.invalidPage("校務系統"))
                }
            }
        }
        return try DashboardParser.decode(value, as: T.self)
    }

    private func saveSnapshot(_ snapshot: DashboardSnapshot) throws {
        let directory = cacheURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(snapshot)
        try data.write(to: cacheURL, options: .atomic)
    }

    private static func uniqueSlots(_ slots: [ScheduleSlot]) -> [ScheduleSlot] {
        Array(Set(slots))
            .filter { SchedulePeriod.order.contains($0.periodCode) && (0...6).contains($0.dayIndex) }
            .sorted {
                let lhs = SchedulePeriod.order.firstIndex(of: $0.periodCode) ?? .max
                let rhs = SchedulePeriod.order.firstIndex(of: $1.periodCode) ?? .max
                return lhs == rhs ? $0.dayIndex < $1.dayIndex : lhs < rhs
            }
    }

    private static func formatDate(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }
}

extension DashboardSyncService: WKNavigationDelegate, WKUIDelegate {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard navigationContinuation != nil else { return }
        guard let url = webView.url else {
            finishNavigation(success: false)
            return
        }
        if url.absoluteString.localizedCaseInsensitiveContains("Default_AspNet.asp") {
            return
        }
        let failedPage = url.absoluteString.localizedCaseInsensitiveContains("Error_Msg.asp")
        finishNavigation(success: !failedPage)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        guard navigationContinuation != nil else { return }
        if Self.isIgnorableRedirectError(error) { return }
        finishNavigation(success: false)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        guard navigationContinuation != nil else { return }
        if Self.isIgnorableRedirectError(error) { return }
        finishNavigation(success: false)
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping () -> Void
    ) {
        completionHandler()
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (Bool) -> Void
    ) {
        completionHandler(true)
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (String?) -> Void
    ) {
        completionHandler(defaultText)
    }

    private static func isIgnorableRedirectError(_ error: Error) -> Bool {
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled { return true }
        if nsError.domain == "WebKitErrorDomain" && nsError.code == 102 { return true }
        return false
    }
}

private enum DashboardScripts {
    static let extractCourses = #"""
    (() => {
      const outer = document.querySelector('table#___01');
      const logout = document.querySelector('a[href*="Default_LogOut.asp" i]');
      const clean = value => (value || '').replace(/[\u00A0\u3000\s]+/g, ' ').trim();
      const loginCell = outer?.querySelector('td[background*="login_bg" i]');
      const greetingLines = (loginCell?.textContent || '').split(/\r?\n/).map(clean).filter(Boolean);
      const courses = [];
      outer?.querySelectorAll('table[width="184"] table[width="160"] tr').forEach(row => {
        const cells = row.querySelectorAll('td');
        if (cells.length < 3) return;
        const codeLink = cells[0].querySelector('a');
        const nameLink = cells[1].querySelector('a');
        const status = cells[2].querySelector('img[src*="cour_att_" i]');
        const classCode = clean(codeLink?.textContent || cells[0].textContent);
        const courseName = clean(nameLink?.textContent || cells[1].textContent);
        if (!classCode || !courseName) return;
        const image = (status?.getAttribute('src') || '').toLowerCase();
        const statusLevel = image.includes('_3_') ? 3 : (image.includes('_2_') ? 2 : 1);
        courses.push({
          classCode,
          courseName,
          syllabusUrl: nameLink?.href || codeLink?.href || '',
          statusLevel
        });
      });
      return {
        loggedIn: !!logout,
        greeting: greetingLines.find(line => line.includes('您好') || line.includes('同學')) || '歡迎回來',
        courses
      };
    })()
    """#

    static let switchToBlockSchedule = #"""
    (() => {
      const radio = document.getElementById('RadioButtonList2_1');
      if (radio && !radio.checked) radio.click();
      return {ready: !!radio};
    })()
    """#

    static let extractBlockSchedule = #"""
    (() => {
      const frame = document.getElementById('ASPxDocumentViewer3_Splitter_Viewer_ContentFrame')
        || document.querySelector('iframe[id*="ASPxDocumentViewer3"][id*="ContentFrame"]');
      if (!frame) return {ready: false, slots: []};
      let doc;
      try { doc = frame.contentDocument || frame.contentWindow.document; }
      catch (_) { return {ready: false, slots: []}; }
      if (!doc?.body) return {ready: false, slots: []};
      const periods = new Set(['01','02','03','04','20','05','06','07','08','09','40','50','60','70']);
      const table = Array.from(doc.querySelectorAll('table')).find(candidate => {
        const text = candidate.innerText || '';
        return text.includes('星期一') && (text.includes('01') || text.includes('02'));
      });
      if (!table) return {ready: false, slots: []};
      const slots = [];
      table.querySelectorAll('tr').forEach(row => {
        const cells = Array.from(row.children).filter(el => ['TD','TH'].includes(el.tagName));
        if (cells.length < 8) return;
        let periodIndex = -1;
        let periodCode = '';
        for (let index = 0; index < Math.min(3, cells.length); index++) {
          const value = (cells[index].innerText || '').trim().replace(/\s+/g, '');
          if (periods.has(value)) { periodIndex = index; periodCode = value; break; }
        }
        if (periodIndex < 0) return;
        for (let dayIndex = 0; dayIndex < 7; dayIndex++) {
          const cell = cells[periodIndex + 1 + dayIndex];
          if (!cell) continue;
          let lines = Array.from(cell.querySelectorAll('nobr'))
            .map(node => (node.innerText || '').trim()).filter(Boolean);
          if (!lines.length) lines = (cell.innerText || '').split(/\r?\n/).map(s => s.trim()).filter(Boolean);
          if (!lines.length) continue;
          let courseCode = '', courseName = '', room = '';
          if (lines.length >= 3) {
            courseCode = lines[0];
            courseName = lines.slice(1, -1).join(' ');
            room = lines[lines.length - 1];
          } else if (lines.length === 2) {
            courseName = lines[0];
            room = lines[1];
          } else {
            courseName = lines[0];
          }
          if (courseName && courseName !== '-' && courseName !== '　') {
            slots.push({periodCode, dayIndex, courseCode, courseName, room});
          }
        }
      });
      return {ready: true, slots};
    })()
    """#

    static let extractFallbackSchedule = #"""
    (() => {
      const periodOrder = ['01','02','03','04','20','05','06','07','08','09','40','50','60','70'];
      const dayMap = {'一':0,'二':1,'三':2,'四':3,'五':4,'六':5,'日':6,'1':0,'2':1,'3':2,'4':3,'5':4,'6':5,'7':6};
      const table = document.querySelector('table[border="1"], table[bordercolor]');
      if (!table) return {ready: false, slots: []};
      const slots = [];
      Array.from(table.querySelectorAll('tr')).slice(1).forEach(row => {
        const cells = Array.from(row.querySelectorAll('td')).map(cell => (cell.innerText || '').trim());
        if (cells.length < 9) return;
        const parts = (cells[1] || '').split(/[／/\s]+/).filter(Boolean);
        const courseCode = parts.length > 1 ? parts[0] : (cells[0] || '');
        const courseName = parts.length > 1 ? parts.slice(1).join(' ') : (cells[1] || '');
        const room = cells[3] || '';
        const dayIndex = dayMap[(cells[6] || '').replace('星期', '').trim()];
        const start = (cells[7] || '').padStart(2, '0');
        const end = (cells[8] || '').padStart(2, '0');
        const first = periodOrder.indexOf(start), last = periodOrder.indexOf(end);
        if (dayIndex === undefined || !courseName || first < 0 || last < first) return;
        for (let index = first; index <= last; index++) {
          slots.push({periodCode: periodOrder[index], dayIndex, courseCode, courseName, room});
        }
      });
      return {ready: true, slots};
    })()
    """#

    static let extractScores = #"""
    (() => {
      const table = document.getElementById('ctl00_ContentPlaceHolder1_grvShow');
      if (!table) return {found: false, rows: []};
      const rows = [];
      Array.from(table.querySelectorAll('tr')).slice(1).forEach(row => {
        const cells = Array.from(row.querySelectorAll('td')).map(cell => (cell.innerText || '').trim());
        if (cells.length < 5) return;
        const value = index => cells[index] || '';
        rows.push({
          category: value(0),
          courseCode: value(1),
          courseName: value(2),
          credits: value(4),
          regular: value(5),
          midterm: value(7),
          finalScore: value(9),
          overAbsence: value(11),
          semester: value(12),
          grade: value(13)
        });
      });
      return {found: true, rows};
    })()
    """#
}
