import AppKit
import SwiftUI
import WebKit

struct ContentView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        NavigationSplitView {
            List(selection: $model.selection) {
                Section("校務") {
                    navigationRow(.dashboard)
                    navigationRow(.student)
                    navigationRow(.moodle)
                }

                Section("快速前往") {
                    navigationRow(.attendance)
                    navigationRow(.grades)
                    navigationRow(.schedule)
                }
            }
            .listStyle(.sidebar)
            .navigationTitle("銘傳校務")
            .safeAreaInset(edge: .bottom) {
                if let session = model.activeSession {
                    Label(session.loginStatus, systemImage: "circle.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        } detail: {
            Group {
                if let session = model.activeSession {
                    PortalBrowser(session: session)
                } else {
                    DashboardView { model.select($0) }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .toolbar {
                ToolbarItemGroup {
                    if let session = model.activeSession {
                        Button {
                            session.goBack()
                        } label: {
                            Label("上一頁", systemImage: "chevron.left")
                        }
                        .disabled(!session.webView.canGoBack)
                        .help("上一頁")

                        Button {
                            session.reload()
                        } label: {
                            Label("重新載入", systemImage: "arrow.clockwise")
                        }
                        .help("重新載入目前頁面")

                        Button {
                            session.signInManually()
                        } label: {
                            Label("自動登入", systemImage: "person.badge.key")
                        }
                        .help("填入已儲存的帳密")

                        Button {
                            model.clearCookies(for: session.kind)
                        } label: {
                            Label("清除 Cookie", systemImage: "trash")
                        }
                        .help("只清除目前校務系統的 Cookie")
                    }

                    SettingsLink {
                        Label("設定", systemImage: "gearshape")
                    }
                    .help("帳號與自動登入設定")
                }
            }
        }
        .navigationSplitViewStyle(.balanced)
        .onChange(of: model.selection) { _, destination in
            guard let destination else { return }
            model.openSelection(destination)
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
        Label(destination.title, systemImage: destination.symbol)
            .tag(destination)
            .accessibilityLabel(destination.title)
    }
}

private struct PortalBrowser: View {
    @ObservedObject var session: PortalSession

    var body: some View {
        VStack(spacing: 0) {
            if session.isLoading {
                ProgressView()
                    .controlSize(.small)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            WebView(session: session)
                .accessibilityLabel(session.kind.title)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

private struct WebView: NSViewRepresentable {
    let session: PortalSession

    func makeNSView(context: Context) -> WKWebView {
        session.webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {}
}

private struct DashboardView: View {
    let open: (AppDestination) -> Void

    private let quickLinks: [AppDestination] = [.attendance, .grades, .schedule]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                VStack(alignment: .leading, spacing: 8) {
                    Label("銘傳校務助手", systemImage: "graduationcap.fill")
                        .font(.largeTitle.bold())
                    Text("以原生 macOS 介面安全開啟學生資訊系統與 Moodle。")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 28)

                portalCards

                VStack(alignment: .leading, spacing: 14) {
                    Text("快速前往")
                        .font(.title2.weight(.semibold))
                    HStack(spacing: 12) {
                        ForEach(quickLinks) { item in
                            Button {
                                open(item)
                            } label: {
                                Label(item.title, systemImage: item.symbol)
                                    .frame(maxWidth: .infinity, minHeight: 48)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.large)
                            .accessibilityHint("在內建瀏覽器開啟\(item.title)")
                        }
                    }
                }

                Label("學生系統與 Moodle 使用獨立的網站資料與 Cookie。密碼儲存在 macOS 鑰匙圈。", systemImage: "lock.shield")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(28)
            .frame(maxWidth: 940, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    private func portalCard(_ kind: PortalKind, subtitle: String) -> some View {
        Button {
            open(kind == .student ? .student : .moodle)
        } label: {
            VStack(alignment: .leading, spacing: 14) {
                Image(systemName: kind.symbol)
                    .font(.system(size: 28, weight: .medium))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.tint)
                Text(kind.title)
                    .font(.title2.weight(.semibold))
                Text(subtitle)
                    .foregroundStyle(.secondary)
                Label("開啟", systemImage: "arrow.up.right")
                    .font(.callout.weight(.medium))
                    .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, minHeight: 178, alignment: .leading)
            .padding(22)
            .contentShape(RoundedRectangle(cornerRadius: 24))
        }
        .buttonStyle(.plain)
        .glassCard(cornerRadius: 24)
        .accessibilityHint("在內建瀏覽器開啟\(kind.title)")
    }

    @ViewBuilder
    private var portalCards: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: 18) {
                portalCardRow
            }
        } else {
            portalCardRow
        }
    }

    private var portalCardRow: some View {
        HStack(spacing: 18) {
            portalCard(.student, subtitle: "課程、成績與校務服務")
            portalCard(.moodle, subtitle: "前往本學期 Moodle 課程")
        }
    }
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
        .glassCard(cornerRadius: 18)
        .accessibilityElement(children: .combine)
    }
}

private struct GlassCardModifier: ViewModifier {
    let cornerRadius: CGFloat

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content.glassEffect(.regular, in: RoundedRectangle(cornerRadius: cornerRadius))
        } else {
            content
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: cornerRadius))
                .overlay {
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .strokeBorder(.primary.opacity(0.08), lineWidth: 1)
                }
        }
    }
}

private extension View {
    func glassCard(cornerRadius: CGFloat) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius))
    }
}
