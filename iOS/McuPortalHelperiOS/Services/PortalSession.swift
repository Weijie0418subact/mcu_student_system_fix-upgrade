import Foundation
import SwiftUI
import UIKit
@preconcurrency import WebKit

@MainActor
final class PortalSession: NSObject, ObservableObject {
    let kind: PortalKind
    let isPinned: Bool
    let webView: WKWebView
    let websiteDataStore: WKWebsiteDataStore

    @Published private(set) var isLoading = false
    @Published private(set) var estimatedProgress: Double = 0
    @Published private(set) var pageTitle = ""
    @Published private(set) var loginStatus = "尚未連線"
    @Published private(set) var currentURL = ""
    @Published private(set) var canGoBack = false
    @Published private(set) var canGoForward = false

    var onNotice: ((String, String, Bool) -> Void)?
    var onAuthenticated: (() -> Void)?
    var onOpenNewTab: ((URL) -> Void)?
    var onAlert: ((String, String) -> Void)?

    private var didAttemptAutomaticLogin = false
    private var loginFailed = false
    private var didNotifyAuthentication = false
    private var didLoadHome = false
    private var didRedirectMoodle = false
    private var pendingAttendanceTarget: String?
    private var cookieRecoveryWindowStart = Date.distantPast
    private var cookieRecoveryCount = 0
    private var progressObservation: NSKeyValueObservation?
    private var canGoBackObservation: NSKeyValueObservation?
    private var canGoForwardObservation: NSKeyValueObservation?
    private var titleObservation: NSKeyValueObservation?

    init(kind: PortalKind, isPinned: Bool = true) {
        self.kind = kind
        self.isPinned = isPinned
        let configuration = WKWebViewConfiguration()
        websiteDataStore = WKWebsiteDataStore(forIdentifier: kind.profileID)
        configuration.websiteDataStore = websiteDataStore
        configuration.allowsInlineMediaPlayback = true
        configuration.userContentController.addUserScript(
            WKUserScript(
                source: LightPageScript.source,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: false
            )
        )
        configuration.userContentController.addUserScript(
            WKUserScript(
                source: StudentThemeScript.source,
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: false
            )
        )
        webView = WKWebView(frame: .zero, configuration: configuration)
        webView.overrideUserInterfaceStyle = .light
        webView.isOpaque = true
        webView.backgroundColor = .white
        webView.scrollView.backgroundColor = .white
        webView.allowsBackForwardNavigationGestures = true
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
        pageTitle = kind.title

        progressObservation = webView.observe(\.estimatedProgress, options: [.new]) { [weak self] _, change in
            let value = change.newValue ?? 0
            Task { @MainActor [weak self] in
                self?.estimatedProgress = value
            }
        }
        canGoBackObservation = webView.observe(\.canGoBack, options: [.new]) { [weak self] _, change in
            let value = change.newValue ?? false
            Task { @MainActor [weak self] in
                self?.canGoBack = value
            }
        }
        canGoForwardObservation = webView.observe(\.canGoForward, options: [.new]) { [weak self] _, change in
            let value = change.newValue ?? false
            Task { @MainActor [weak self] in
                self?.canGoForward = value
            }
        }
        titleObservation = webView.observe(\.title, options: [.new]) { [weak self] _, change in
            let title = change.newValue ?? nil
            Task { @MainActor [weak self] in
                if let title, !title.isEmpty {
                    self?.pageTitle = title
                }
            }
        }
    }

    func loadIfNeeded() {
        guard !didLoadHome else { return }
        didLoadHome = true
        navigate(to: kind.homeURL)
    }

    func navigate(to url: URL) {
        guard url.scheme?.lowercased() == "https" else {
            onNotice?("已封鎖不安全網址", "校務網站僅允許使用 HTTPS 連線。", true)
            return
        }
        currentURL = url.absoluteString
        webView.load(URLRequest(url: url))
    }

    func navigateAttendance(_ action: AttendanceAction) {
        pendingAttendanceTarget = action.rawValue
        navigate(to: PortalKind.attendanceEntryURL)
    }

    func goBack() {
        guard webView.canGoBack else { return }
        webView.goBack()
    }

    func goForward() {
        guard webView.canGoForward else { return }
        webView.goForward()
    }

    func goHome() {
        navigate(to: kind.homeURL)
    }

    func reload() {
        didAttemptAutomaticLogin = false
        loginFailed = false
        didNotifyAuthentication = false
        if kind == .moodle,
           webView.url?.absoluteString.localizedCaseInsensitiveContains("/login/") == true {
            navigate(to: kind.homeURL)
            return
        }
        webView.reload()
    }

    func signInManually() {
        didAttemptAutomaticLogin = false
        loginFailed = false
        performLogin(force: true)
    }

    func clearWebsiteData() {
        clearWebsiteData(reloadToHome: true, notice: ("已清除 Cookie", "\(kind.title) 的網站資料已清除。", false))
    }

    private func clearWebsiteData(
        reloadToHome: Bool,
        notice: (String, String, Bool)?
    ) {
        let store = webView.configuration.websiteDataStore
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        store.fetchDataRecords(ofTypes: types) { [weak self] records in
            store.removeData(ofTypes: types, for: records) {
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.didAttemptAutomaticLogin = false
                    self.loginFailed = false
                    self.didNotifyAuthentication = false
                    self.cookieRecoveryCount = 0
                    self.cookieRecoveryWindowStart = .distantPast
                    if let notice {
                        self.onNotice?(notice.0, notice.1, notice.2)
                    }
                    if reloadToHome {
                        self.navigate(to: self.kind.homeURL)
                    }
                }
            }
        }
    }

    private func performLogin(force: Bool = false) {
        let defaults = UserDefaults.standard
        let shared = defaults.bool(forKey: "credentials.useSameForMoodle")
        let usernameKey = kind == .student || shared ? "student.username" : "moodle.username"
        let credentialPortal: PortalKind = kind == .moodle && !shared ? .moodle : .student
        let username = defaults.string(forKey: usernameKey)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let password = CredentialStore.password(for: credentialPortal) ?? ""
        let hasUsername = !username.isEmpty
        let hasPassword = !password.isEmpty
        let autoFill = force || defaults.bool(forKey: "\(kind.rawValue).autoFill")
        let autoFillPassword = kind == .moodle
            ? (force || defaults.bool(forKey: "moodle.autoFillPassword"))
            : autoFill
        let autoLogin = (force || defaults.bool(forKey: "\(kind.rawValue).autoLogin")) &&
            (!autoFillPassword || hasPassword)
        let canFillCredentials = hasUsername &&
            (kind == .moodle && !autoFillPassword || hasPassword)

        if !canFillCredentials && force {
            loginStatus = "尚未設定帳密"
            onNotice?("尚未設定帳密", "請先在設定中輸入\(kind.title)帳號與密碼。", true)
            return
        }
        guard isTrustedPortal(webView.url) else { return }

        let userJSON = Self.javascriptLiteral(username)
        let passwordJSON = Self.javascriptLiteral(password)
        let script = kind == .moodle
            ? Self.buildMoodleLoginScript(
                userJSON: userJSON,
                passwordJSON: passwordJSON,
                loginFailed: loginFailed && !force,
                canFillCredentials: canFillCredentials,
                autoFill: autoFill,
                autoFillPassword: autoFillPassword,
                autoLogin: autoLogin,
                didAttemptAutomaticLogin: didAttemptAutomaticLogin
            )
            : """
        (() => {
          const errorText = (document.body?.innerText || '').slice(0, 2500);
          const credentialError = errorText.match(/帳號錯誤|密碼錯誤|密碼有誤|帳號有誤|帳號或密碼.{0,8}(錯誤|有誤)|查無此帳號|驗證失敗|登入失敗|登入無效|Invalid login/i);
          if (credentialError) return {status: 'invalidCredentials', message: credentialError[0]};
          const logout = document.querySelector('a[href*="Default_LogOut.asp" i], a[href*="logout.php"]');
          if (logout || document.querySelector('.usermenu .userbutton')) return {status: 'loggedIn'};
          if (\(loginFailed && !force ? "true" : "false")) return {status: 'loginFailed'};
          if (!\(canFillCredentials ? "true" : "false")) return {status: 'missingCredentials'};
          if (!\(autoFill ? "true" : "false")) return {status: 'autoFillDisabled'};
          const form = document.querySelector('form[name="f"], form#login');
          const user = document.getElementById('id1') ||
            document.querySelector('input[name="t_tea_no"], form#login input[name="username"]');
          const pass = document.getElementById('id2') ||
            document.querySelector('input[name="t_tea_pass"], form#login input[name="password"]');
          if (!form || !user || !pass) return {status: 'notLoginPage'};
          if (\(didAttemptAutomaticLogin ? "true" : "false")) return {status: 'pending'};
          user.value = \(userJSON);
          user.dispatchEvent(new Event('input', {bubbles: true}));
          user.dispatchEvent(new Event('change', {bubbles: true}));
          if (\(autoFillPassword ? "true" : "false")) {
            pass.value = \(passwordJSON);
            pass.dispatchEvent(new Event('input', {bubbles: true}));
            pass.dispatchEvent(new Event('change', {bubbles: true}));
          }
          if (\(autoLogin ? "true" : "false") && \(autoFillPassword ? "true" : "false")) {
            setTimeout(() => {
              const submitButton = form.querySelector('#loginbtn, button[type="submit"], input[type="submit"]');
              if (typeof window.gosubmit === 'function') window.gosubmit();
              else if (submitButton) submitButton.click();
              else if (form.requestSubmit) form.requestSubmit();
              else form.submit();
            }, 150);
            return {status: 'submitted'};
          }
          return {status: \(autoFillPassword ? "'filled'" : "'usernameFilled'")};
        })()
        """

        webView.evaluateJavaScript(script) { [weak self] result, error in
            DispatchQueue.main.async {
                guard let self else { return }
                if let error {
                    self.onNotice?("自動登入檢查失敗", error.localizedDescription, true)
                    return
                }
                let status = (result as? [String: Any])?["status"] as? String
                switch status {
                case "loggedIn":
                    self.didAttemptAutomaticLogin = false
                    self.loginFailed = false
                    self.loginStatus = "已登入"
                    if !self.didNotifyAuthentication {
                        self.didNotifyAuthentication = true
                        self.onAuthenticated?()
                    }
                    if self.kind == .moodle && !self.didRedirectMoodle {
                        let current = self.webView.url?.absoluteString.lowercased() ?? ""
                        if current == "https://moodle.mcu.edu.tw/" || current.hasSuffix("/my/") {
                            self.didRedirectMoodle = true
                            self.navigate(to: self.kind.homeURL)
                        }
                    }
                case "submitted":
                    self.didAttemptAutomaticLogin = true
                    self.loginStatus = "正在登入…"
                case "pending":
                    self.loginStatus = "正在確認登入…"
                case "missingCredentials":
                    self.loginStatus = "尚未設定帳密"
                case "autoFillDisabled":
                    self.loginStatus = "自動填入已停用"
                case "loginFailed":
                    break
                case "usernameFilled":
                    self.didNotifyAuthentication = false
                    self.loginStatus = "已填入學號，請手動輸入密碼"
                case "filled":
                    self.didNotifyAuthentication = false
                    self.loginStatus = "帳密已填入"
                case "invalidCredentials":
                    let message = (result as? [String: Any])?["message"] as? String ?? "帳號或密碼驗證失敗。"
                    self.loginFailed = true
                    self.didAttemptAutomaticLogin = false
                    self.didNotifyAuthentication = false
                    self.loginStatus = "登入失敗"
                    self.onNotice?("\(self.kind.title)登入失敗", message, true)
                case "notLoginPage":
                    if self.didAttemptAutomaticLogin {
                        self.loginFailed = true
                        self.didAttemptAutomaticLogin = false
                        self.loginStatus = "登入未確認"
                        self.onNotice?(
                            "尚未確認登入狀態",
                            "請檢查校務網站的登入結果；為避免重複提交，已停止自動重試。",
                            true
                        )
                    }
                default:
                    break
                }
            }
        }
    }

    private func isTrustedPortal(_ url: URL?) -> Bool {
        guard let host = url?.host?.lowercased() else { return false }
        switch kind {
        case .student:
            return host != "moodle.mcu.edu.tw" &&
                (host == "mcu.edu.tw" || host.hasSuffix(".mcu.edu.tw"))
        case .moodle:
            return host == "moodle.mcu.edu.tw"
        }
    }

    private static func buildMoodleLoginScript(
        userJSON: String,
        passwordJSON: String,
        loginFailed: Bool,
        canFillCredentials: Bool,
        autoFill: Bool,
        autoFillPassword: Bool,
        autoLogin: Bool,
        didAttemptAutomaticLogin: Bool
    ) -> String {
        """
        (() => {
          const errEl = document.querySelector('.loginerrors .alert-danger, .loginerrors, #loginerrormessage');
          if (errEl && errEl.textContent && errEl.textContent.trim().length > 0) {
            return {status: 'invalidCredentials', message: errEl.textContent.trim().slice(0, 120)};
          }

          const queryFields = () => {
            let userInput = document.querySelector('form#login input#username, form#login input[name="username"]');
            let passInput = document.querySelector('form#login input#password, form#login input[name="password"]');
            let submitBtn = document.querySelector('form#login button#loginbtn, form#login button[type="submit"]');
            if (!userInput || !passInput) {
              userInput = document.querySelector('form.navbar-form input#inputName, input#inputName[name="username"]');
              passInput = document.querySelector('form.navbar-form input#inputPassword, input#inputPassword[name="password"]');
              submitBtn = document.querySelector('form.navbar-form button#submit, form.navbar-form button[type="submit"]');
            }
            return {userInput, passInput, submitBtn};
          };

          const initial = queryFields();
          if (!initial.userInput || !initial.passInput) {
            const loggedInMarker = document.querySelector('.usermenu .userbutton, a[href*="logout.php"], .usermenu');
            return {status: loggedInMarker ? 'loggedIn' : 'notLoginPage'};
          }

          if (\(loginFailed ? "true" : "false")) return {status: 'loginFailed'};
          if (!\(canFillCredentials ? "true" : "false")) return {status: 'missingCredentials'};
          if (!\(autoFill ? "true" : "false")) return {status: 'autoFillDisabled'};
          if (\(didAttemptAutomaticLogin ? "true" : "false")) return {status: 'pending'};

          const userValue = \(userJSON);
          const passValue = \(passwordJSON);
          const shouldFillPass = \(autoFillPassword ? "true" : "false");
          const shouldSubmit = \(autoLogin ? "true" : "false") && shouldFillPass;
          const nativeSetter = Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype, 'value')?.set;

          const setInputValue = (el, val) => {
            if (!el) return;
            if (nativeSetter) nativeSetter.call(el, val);
            else el.value = val;
            el.dispatchEvent(new Event('input', {bubbles: true}));
            el.dispatchEvent(new Event('change', {bubbles: true}));
          };

          let userEditedPass = false;
          const fillAll = () => {
            const {userInput, passInput} = queryFields();
            if (userInput && userInput.value !== userValue) {
              setInputValue(userInput, userValue);
            }
            if (shouldFillPass && passInput && !userEditedPass && passInput.value !== passValue) {
              setInputValue(passInput, passValue);
              passInput.addEventListener('keydown', () => { userEditedPass = true; }, {once: true});
            }
            return queryFields();
          };

          // Moodle's core/togglesensitive asynchronously replaces #password via outerHTML,
          // wiping any JS-assigned .value. Re-apply whenever the login form DOM mutates.
          fillAll();
          const form = initial.userInput.form || document.querySelector('form#login');
          if (shouldFillPass && form && typeof MutationObserver !== 'undefined') {
            const observer = new MutationObserver(() => { fillAll(); });
            observer.observe(form, {childList: true, subtree: true});
            setTimeout(() => observer.disconnect(), 4000);
          }
          if (shouldFillPass) {
            [180, 450, 900, 1500].forEach(ms => setTimeout(() => fillAll(), ms));
          }

          if (shouldSubmit) {
            let submitted = false;
            const trySubmit = (attempt) => {
              if (submitted) return;
              const {userInput, passInput, submitBtn} = fillAll();
              const toggleReady = !!document.querySelector('.toggle-sensitive-btn');
              if (!toggleReady && attempt < 6) {
                setTimeout(() => trySubmit(attempt + 1), 150);
                return;
              }
              if (!passInput || !passInput.value) {
                if (attempt < 10) {
                  setTimeout(() => trySubmit(attempt + 1), 150);
                  return;
                }
              }
              submitted = true;
              if (submitBtn) submitBtn.click();
              else if (userInput && userInput.form) userInput.form.submit();
            };
            setTimeout(() => trySubmit(0), 220);
            return {status: 'submitted'};
          }

          return {status: shouldFillPass ? 'filled' : 'usernameFilled'};
        })()
        """
    }

    private static func javascriptLiteral(_ value: String) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: [value]),
              let array = String(data: data, encoding: .utf8),
              let start = array.firstIndex(of: "\""),
              let end = array.lastIndex(of: "\"") else {
            return "\"\""
        }
        return String(array[start...end])
    }
}

extension PortalSession: WKNavigationDelegate, WKUIDelegate {
    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        let url = navigationAction.request.url
        if kind == .student,
           UserDefaults.standard.bool(forKey: "student.autoFixCookieErrors"),
           url?.absoluteString.localizedCaseInsensitiveContains("Error_Msg.asp") == true {
            if consumeCookieRecoveryBudget() {
                decisionHandler(.cancel)
                clearWebsiteData(
                    reloadToHome: true,
                    notice: (
                        "已自動修復學生系統連線",
                        "偵測到 Error_Msg.asp，已清除學生系統網站資料並重新連線。",
                        false
                    )
                )
            } else {
                decisionHandler(.allow)
                onNotice?(
                    "學生系統持續回報伺服器錯誤",
                    "短時間內已自動清除 Cookie 重試兩次仍失敗，請稍後再手動清除 Cookie。",
                    true
                )
            }
            return
        }
        if isPinned,
           navigationAction.navigationType == .linkActivated,
           let url,
           url.scheme?.lowercased() == "https",
           Self.shouldOpenClickedLinkInNewTab(url, currentURL: webView.url) {
            decisionHandler(.cancel)
            onOpenNewTab?(url)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        isLoading = true
        loginStatus = "正在連線…"
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoading = false
        if let title = webView.title, !title.isEmpty {
            pageTitle = title
        } else {
            pageTitle = kind.title
        }
        currentURL = webView.url?.absoluteString ?? currentURL
        if let target = pendingAttendanceTarget,
           webView.url?.path.localizedCaseInsensitiveContains("/att_abs/index.asp") == true {
            pendingAttendanceTarget = nil
            if let destination = URL(string: target, relativeTo: PortalKind.attendanceBaseURL)?.absoluteURL {
                navigate(to: destination)
            } else {
                onNotice?("無法開啟考勤頁面", "考勤系統提供的頁面網址無效。", true)
            }
            return
        }
        if isTrustedPortal(webView.url) {
            performLogin()
        } else {
            loginStatus = "外部網站"
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        isLoading = false
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled { return }
        onNotice?("網頁載入失敗", error.localizedDescription, true)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        isLoading = false
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled { return }
        onNotice?("無法連線", error.localizedDescription, true)
    }

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
            onOpenNewTab?(url)
        }
        return nil
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping () -> Void
    ) {
        if kind == .student,
           UserDefaults.standard.bool(forKey: "student.autoFixCookieErrors"),
           Self.isCookieOrSessionError(message),
           consumeCookieRecoveryBudget() {
            completionHandler()
            clearWebsiteData(
                reloadToHome: true,
                notice: ("已自動修復學生系統連線", "偵測到 Cookie 或 Session 錯誤，已清除學生系統網站資料並重新連線。", false)
            )
            return
        }
        if Self.isWrongCredentialMessage(message) {
            loginFailed = true
            didAttemptAutomaticLogin = false
            loginStatus = "登入失敗"
            onNotice?("\(kind.title)登入失敗", message, true)
            completionHandler()
            return
        }
        onAlert?(kind.title, message)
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

    private func consumeCookieRecoveryBudget() -> Bool {
        let now = Date()
        if now.timeIntervalSince(cookieRecoveryWindowStart) > 30 {
            cookieRecoveryWindowStart = now
            cookieRecoveryCount = 0
        }
        guard cookieRecoveryCount < 2 else { return false }
        cookieRecoveryCount += 1
        return true
    }

    private static func isCookieOrSessionError(_ message: String) -> Bool {
        ["處理 URL 伺服器發生錯誤", "資料遺失", "遺失", "session", "逾時", "請重新登入"]
            .contains { message.localizedCaseInsensitiveContains($0) }
    }

    private static func isWrongCredentialMessage(_ message: String) -> Bool {
        ["密碼錯誤", "帳號錯誤", "密碼有誤", "帳號有誤", "帳號或密碼",
         "查無此", "登入失敗", "登入無效", "驗證失敗", "鎖定", "Invalid login"]
            .contains { message.localizedCaseInsensitiveContains($0) }
    }

    private static func shouldOpenClickedLinkInNewTab(_ url: URL, currentURL: URL?) -> Bool {
        let absolute = url.absoluteString
        if ["Default_LogOut.asp", "logout.php", "login/index.php"]
            .contains(where: { absolute.localizedCaseInsensitiveContains($0) }) {
            return false
        }
        if let currentURL,
           url.host == currentURL.host,
           url.path == currentURL.path,
           url.query == currentURL.query {
            return false
        }
        return true
    }
}
