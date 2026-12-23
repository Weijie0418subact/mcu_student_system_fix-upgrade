import AppKit
import SwiftUI
import WebKit

struct ContentView: View {
    @EnvironmentObject private var model: AppModel
    @State private var isAttendanceExpanded = false

    var body: some View {
        NavigationSplitView {
            List(selection: $model.selection) {
                Section("總覽與系統") {
                    navigationRow(.dashboard)
                    navigationRow(.student)
                    navigationRow(.moodle)
                }

                Section("學習資料") {
                    navigationRow(.schedule)
                    navigationRow(.grades)
                }

                Section("點名考勤", isExpanded: $isAttendanceExpanded) {
                    navigationRow(.attendance)
                    navigationRow(.regularLeave)
                    navigationRow(.advanceLeave)
                    navigationRow(.examLeave)
                    navigationRow(.weeklySummary)
                    navigationRow(.weeklyDetails)
                    navigationRow(.courseLeave)
                    navigationRow(.attendanceInput)
                    navigationRow(.attendanceNotices)
                }
            }
            .listStyle(.sidebar)
            .navigationTitle("銘傳校務")
            .navigationSplitViewColumnWidth(min: 200, ideal: 225, max: 270)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 0) {
                    Divider()
                    VStack(alignment: .leading, spacing: 6) {
                        PortalStatusRow(title: "學生系統", session: model.studentSession)
                        PortalStatusRow(title: "Moodle", session: model.moodleSession)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                }
                .background(.bar)
            }
        } detail: {
            VStack(spacing: 0) {
                BrowserTabStrip(model: model)
                Divider()
                ZStack {
                    DashboardView(model: model)
                        .opacity(model.activeSession == nil ? 1 : 0)
                        .allowsHitTesting(model.activeSession == nil)
                        .accessibilityHidden(model.activeSession != nil)
                        .zIndex(model.activeSession == nil ? 1 : 0)

                    PortalBrowser(session: model.studentSession)
                        .opacity(isActive(model.studentSession) ? 1 : 0)
                        .allowsHitTesting(isActive(model.studentSession))
                        .accessibilityHidden(!isActive(model.studentSession))
                        .zIndex(isActive(model.studentSession) ? 1 : 0)

                    PortalBrowser(session: model.moodleSession)
                        .opacity(isActive(model.moodleSession) ? 1 : 0)
                        .allowsHitTesting(isActive(model.moodleSession))
                        .accessibilityHidden(!isActive(model.moodleSession))
                        .zIndex(isActive(model.moodleSession) ? 1 : 0)

                    ForEach(model.additionalTabs) { tab in
                        PortalBrowser(session: tab.session)
                            .opacity(isActive(tab.session) ? 1 : 0)
                            .allowsHitTesting(isActive(tab.session))
                            .accessibilityHidden(!isActive(tab.session))
                            .zIndex(isActive(tab.session) ? 1 : 0)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    if model.activeSession == nil {
                        Button {
                            model.syncDashboard()
                        } label: {
                            Label("同步概覽", systemImage: "arrow.clockwise")
                        }
                        .disabled(model.dashboardSync.isSyncing)
                    }
                    SettingsLink {
                        Label("設定", systemImage: "gearshape")
                    }
                }
            }
        }
        .navigationSplitViewStyle(.balanced)
        .onChange(of: model.selection) { _, destination in
            guard let destination else { return }
            model.selectionDidChange(destination)
        }
        .overlay(alignment: .bottomTrailing) {
            if let notice = model.notice {
                NoticeToast(notice: notice) {
                    withAnimation(.snappy) { model.notice = nil }
                }
                .padding(20)
                .transition(.move(edge: .trailing).combined(with: .opacity))
                .task(id: notice.id) {
                    try? await Task.sleep(for: .seconds(7))
                    guard !Task.isCancelled, model.notice?.id == notice.id else { return }
                    withAnimation(.snappy) { model.notice = nil }
                }
            }
        }
    }

    private func navigationRow(_ destination: AppDestination) -> some View {
        Label {
            Text(destination.title)
                .lineLimit(1)
        } icon: {
            Image(systemName: destination.symbol)
                .symbolRenderingMode(.hierarchical)
        }
        .tag(destination)
        .accessibilityLabel(destination.title)
    }

    private func isActive(_ session: PortalSession) -> Bool {
        model.activeSession === session
    }
}

private struct BrowserTabStrip: View {
    @ObservedObject var model: AppModel

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 5) {
                tab(id: "dashboard", title: "首頁概覽", symbol: "square.grid.2x2")
                tab(id: PortalKind.student.rawValue, title: PortalKind.student.title, symbol: "graduationcap")
                tab(id: PortalKind.moodle.rawValue, title: PortalKind.moodle.title, symbol: "books.vertical")
                ForEach(model.additionalTabs) { item in
                    HStack(spacing: 2) {
                        Button {
                            model.openBrowserTab(item.id)
                        } label: {
                            Label(
                                item.title,
                                systemImage: item.kind.symbol
                            )
                            .lineLimit(1)
                        }
                        .buttonStyle(.plain)
                        Button {
                            model.closeBrowserTab(item.id)
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 9, weight: .semibold))
                                .frame(width: 19, height: 19)
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("關閉分頁")
                    }
                    .padding(.leading, 9)
                    .padding(.trailing, 5)
                    .frame(height: 32)
                    .background { tabBackground(selected: isSelected(item.id)) }
                    .overlay {
                        RoundedRectangle(cornerRadius: 9)
                            .strokeBorder(isSelected(item.id) ? Color.primary.opacity(0.08) : .clear, lineWidth: 1)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
        }
        .scrollIndicators(.hidden)
        .background(DashboardPalette.canvas)
    }

    private func tab(id: String, title: String, symbol: String) -> some View {
        Button {
            model.openBrowserTab(id)
        } label: {
            Label(title, systemImage: symbol)
                .lineLimit(1)
                .padding(.horizontal, 10)
                .frame(height: 32)
                .background { tabBackground(selected: isSelected(id)) }
                .overlay {
                    RoundedRectangle(cornerRadius: 9)
                        .strokeBorder(isSelected(id) ? Color.primary.opacity(0.08) : .clear, lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
    }

    private func isSelected(_ id: String) -> Bool {
        if let active = model.activeBrowserTabID { return active == id }
        return model.selection?.portal?.rawValue == id || (id == "dashboard" && model.selection == .dashboard)
    }

    @ViewBuilder
    private func tabBackground(selected: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 9)
        if selected {
            if #available(macOS 26.0, *) {
                shape.fill(.clear).glassEffect(.regular.interactive(), in: shape)
            } else {
                shape.fill(DashboardPalette.surface)
            }
        } else {
            Color.clear
        }
    }
}

private struct PortalStatusRow: View {
    let title: String
    @ObservedObject var session: PortalSession

    var body: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(session.loginStatus == "已登入" ? Color.green : Color.secondary.opacity(0.55))
                .frame(width: 7, height: 7)
            Text(title)
                .font(.caption.weight(.medium))
            Spacer(minLength: 4)
            Text(session.loginStatus)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct PortalBrowser: View {
    @ObservedObject var session: PortalSession
    @State private var address = ""

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button { session.goBack() } label: {
                    Image(systemName: "chevron.left")
                }
                .disabled(!session.webView.canGoBack)
                .help("上一頁")

                Button { session.goForward() } label: {
                    Image(systemName: "chevron.right")
                }
                .disabled(!session.webView.canGoForward)
                .help("下一頁")

                Button { session.reload() } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .help("重新載入")

                Button { session.goHome() } label: {
                    Image(systemName: "house")
                }
                .help("回到\(session.kind.title)首頁")

                TextField("輸入 HTTPS 網址", text: $address)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(openAddress)
                    .accessibilityLabel("網址列")

                Button(action: openAddress) {
                    Image(systemName: "arrow.right.circle.fill")
                }
                .help("前往網址")

                Button { session.signInManually() } label: {
                    Label("自動登入", systemImage: "person.badge.key")
                }
                .help("依設定填入已儲存的帳密")

                Button { session.clearWebsiteData() } label: {
                    Label("清除 Cookie", systemImage: "trash")
                }
                .help("只清除目前系統的網站資料")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(DashboardPalette.surface)

            Divider()
            if session.isLoading {
                ProgressView()
                    .controlSize(.small)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            WebView(session: session)
                .accessibilityLabel(session.kind.title)
        }
        .background(Color.white)
        .onAppear { address = session.currentURL }
        .onChange(of: session.currentURL) { _, newValue in address = newValue }
    }

    private func openAddress() {
        let value = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        let candidate = value.contains("://") ? value : "https://\(value)"
        guard let url = URL(string: candidate), url.scheme?.lowercased() == "https", url.host != nil else {
            session.onNotice?("網址無效", "請輸入有效的 HTTPS 網址。", true)
            return
        }
        session.navigate(to: url)
    }
}

private struct WebView: NSViewRepresentable {
    let session: PortalSession

    func makeNSView(context: Context) -> WKWebView {
        session.webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {}
}

private struct NoticeToast: View {
    let notice: AppNotice
    let close: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: notice.isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(notice.isError ? .orange : .green)
            VStack(alignment: .leading, spacing: 3) {
                Text(notice.title).font(.headline)
                Text(notice.message)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button(action: close) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("關閉通知")
        }
        .padding(16)
        .frame(maxWidth: 420, alignment: .leading)
        .background {
            let shape = RoundedRectangle(cornerRadius: 18)
            if #available(macOS 26.0, *) {
                shape.fill(.clear).glassEffect(.regular, in: shape)
            } else {
                shape.fill(.regularMaterial)
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 18).strokeBorder(.primary.opacity(0.08), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.1), radius: 16, y: 7)
        .accessibilityElement(children: .combine)
    }
}
