import AppKit
import Foundation
import SwiftUI
@preconcurrency import WebKit

@MainActor
final class PortalSession: NSObject, ObservableObject {
    let kind: PortalKind
    let webView: WKWebView

    @Published private(set) var isLoading = false
    @Published private(set) var pageTitle = ""
    @Published private(set) var loginStatus = "尚未連線"

    var onNotice: ((String, String, Bool) -> Void)?

    private var didAttemptAutomaticLogin = false
    private var loginFailed = false
    private var didLoadHome = false

    init(kind: PortalKind) {
        self.kind = kind
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = WKWebsiteDataStore(forIdentifier: kind.profileID)
        configuration.userContentController.addUserScript(
            WKUserScript(
                source: Self.lightThemeScript,
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: false
            )
        )
        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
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
        webView.load(URLRequest(url: url))
    }

    func goBack() {
        guard webView.canGoBack else { return }
        webView.goBack()
    }

    func reload() {
        webView.reload()
    }

    func signInManually() {
        didAttemptAutomaticLogin = false
        loginFailed = false
        performLogin(force: true)
    }

    func clearWebsiteData() {
        let store = webView.configuration.websiteDataStore
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        store.fetchDataRecords(ofTypes: types) { [weak self] records in
            store.removeData(ofTypes: types, for: records) {
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.didAttemptAutomaticLogin = false
                    self.loginFailed = false
                    self.onNotice?("已清除 Cookie", "\(self.kind.title) 的網站資料已清除。", false)
                    self.navigate(to: self.kind.homeURL)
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
        let autoFill = force || defaults.bool(forKey: "\(kind.rawValue).autoFill")
        let autoLogin = force || defaults.bool(forKey: "\(kind.rawValue).autoLogin")

        guard !username.isEmpty, !password.isEmpty else {
            loginStatus = "尚未設定帳密"
            return
        }
        guard force || (!loginFailed && !didAttemptAutomaticLogin) else { return }
        guard isTrustedPortal(webView.url) else { return }

        let userJSON = Self.javascriptLiteral(username)
        let passwordJSON = Self.javascriptLiteral(password)
        let script = """
        (() => {
          const logout = document.querySelector('a[href*="Default_LogOut.asp" i], a[href*="logout.php"]');
          if (logout || document.querySelector('.usermenu .userbutton')) return {status: 'loggedIn'};
          const form = document.querySelector('form[name="f"], form#login');
          const user = document.getElementById('id1') ||
            document.querySelector('input[name="t_tea_no"], form#login input[name="username"]');
          const pass = document.getElementById('id2') ||
            document.querySelector('input[name="t_tea_pass"], form#login input[name="password"]');
          if (!form || !user || !pass) return {status: 'notLoginPage'};
          user.value = \(userJSON);
          pass.value = \(passwordJSON);
          for (const input of [user, pass]) {
            input.dispatchEvent(new Event('input', {bubbles: true}));
            input.dispatchEvent(new Event('change', {bubbles: true}));
          }
          if (\(autoLogin ? "true" : "false")) {
            setTimeout(() => {
              if (typeof window.gosubmit === 'function') window.gosubmit();
              else form.requestSubmit ? form.requestSubmit() : form.submit();
            }, 120);
            return {status: 'submitted'};
          }
          return {status: 'filled'};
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
                case "submitted":
                    self.didAttemptAutomaticLogin = true
                    self.loginStatus = "正在登入…"
                case "filled":
                    self.loginStatus = "帳密已填入"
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

    private static func javascriptLiteral(_ value: String) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: [value]),
              let array = String(data: data, encoding: .utf8),
              let start = array.firstIndex(of: "\""),
              let end = array.lastIndex(of: "\"") else {
            return "\"\""
        }
        return String(array[start...end])
    }

    private static let lightThemeScript = #"""
    (() => {
      const host = location.hostname.toLowerCase();
      if (!(host === 'mcu.edu.tw' || host.endsWith('.mcu.edu.tw')) ||
          host === 'moodle.mcu.edu.tw') return;
      if (!document.documentElement) return;
      const id = 'mcu-mac-light-theme';
      if (!document.getElementById(id)) {
        const style = document.createElement('style');
        style.id = id;
        style.textContent = `
          :root { color-scheme: light; --mcu-bg:#f3f6f5; --mcu-surface:#fff;
            --mcu-text:#172b35; --mcu-accent:#087e8b; --mcu-border:#dce7e5; }
          body { background:var(--mcu-bg)!important; color:var(--mcu-text)!important;
            font-family:-apple-system,BlinkMacSystemFont,"Helvetica Neue",sans-serif!important; }
          body.mcu-mac-att td[bgcolor], body.mcu-mac-att { background-color:var(--mcu-bg)!important; }
          body.mcu-mac-att table, body.mcu-mac-grades table {
            background:var(--mcu-surface)!important; border-color:var(--mcu-border)!important;
            border-radius:12px; }
          body.mcu-mac-att td, body.mcu-mac-att th, body.mcu-mac-grades td {
            color:var(--mcu-text)!important; border-color:var(--mcu-border)!important; }
          body.mcu-mac-att a, body.mcu-mac-grades a { color:var(--mcu-accent)!important; }
          .mcu-mac-user-identity { color:#0284c7!important; font-weight:700!important; }
          input, select, textarea { accent-color:var(--mcu-accent); }
        `;
        (document.head || document.documentElement).appendChild(style);
      }
      const path = location.pathname.toLowerCase();
      if (path.includes('/att_abs/')) {
        document.body?.classList.add('mcu-mac-att');
        const walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
        let node;
        while ((node = walker.nextNode())) {
          if (/\d{8}|同學|YANG/i.test(node.nodeValue || '')) {
            node.parentElement?.classList.add('mcu-mac-user-identity');
          }
        }
      }
      if (path.includes('mcu221')) document.body?.classList.add('mcu-mac-grades');
    })();
    """#
}

extension PortalSession: WKNavigationDelegate, WKUIDelegate {
    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        isLoading = true
        loginStatus = "正在連線…"
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoading = false
        pageTitle = webView.title ?? kind.title
        if isTrustedPortal(webView.url) {
            performLogin()
        } else {
            loginStatus = "外部網站"
        }
    }

    func webView(
        _ webView: WKWebView,
        didFail navigation: WKNavigation!,
        withError error: Error
    ) {
        isLoading = false
        onNotice?("網頁載入失敗", error.localizedDescription, true)
    }

    func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: Error
    ) {
        isLoading = false
        onNotice?("無法連線", error.localizedDescription, true)
    }

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if navigationAction.targetFrame == nil,
           let url = navigationAction.request.url {
            webView.load(URLRequest(url: url))
        }
        return nil
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping () -> Void
    ) {
        guard let window = webView.window else {
            completionHandler()
            return
        }
        let alert = NSAlert()
        alert.messageText = kind.title
        alert.informativeText = message
        alert.addButton(withTitle: "好")
        alert.beginSheetModal(for: window) { _ in completionHandler() }
    }
}
