import SwiftUI
import UIKit
import WebKit

struct PortalBrowserView: View {
    let kind: PortalKind

    @EnvironmentObject private var model: AppModel
    @Environment(ThemeManager.self) private var themeManager

    private var pinnedSession: PortalSession {
        kind == .student ? model.studentSession : model.moodleSession
    }

    private var subTabs: [BrowserSubTab] {
        kind == .student ? model.studentSubTabs : model.moodleSubTabs
    }

    private var activeTabID: String? {
        kind == .student ? model.activeStudentTabID : model.activeMoodleTabID
    }

    private var activeSession: PortalSession {
        if let id = activeTabID, let tab = subTabs.first(where: { $0.id == id }) {
            return tab.session
        }
        return pinnedSession
    }

    var body: some View {
        VStack(spacing: 0) {
            // Sub-tab strip (shown when additional tabs are open)
            if !subTabs.isEmpty {
                subTabBar
                Divider()
            }

            // Active WebView container
            ZStack {
                WebViewContainer(session: pinnedSession)
                    .opacity(activeSession === pinnedSession ? 1 : 0)
                    .allowsHitTesting(activeSession === pinnedSession)

                ForEach(subTabs) { tab in
                    WebViewContainer(session: tab.session)
                        .opacity(activeSession === tab.session ? 1 : 0)
                        .allowsHitTesting(activeSession === tab.session)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color(.systemBackground))
    }

    private var subTabBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button {
                    setActiveTabID(nil)
                } label: {
                    Label(kind.shortTitle, systemImage: kind.symbol)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(
                            activeTabID == nil
                            ? themeManager.primaryColor.opacity(0.16)
                            : Color(.secondarySystemGroupedBackground),
                            in: Capsule()
                        )
                        .foregroundStyle(activeTabID == nil ? themeManager.primaryColor : Color.primary)
                }
                .buttonStyle(.plain)

                ForEach(subTabs) { tab in
                    let isSelected = activeTabID == tab.id
                    HStack(spacing: 4) {
                        Button {
                            setActiveTabID(tab.id)
                        } label: {
                            Text(tab.title)
                                .font(.caption.weight(.medium))
                                .lineLimit(1)
                                .frame(maxWidth: 130)
                        }
                        .buttonStyle(.plain)

                        Button {
                            model.closeSubTab(id: tab.id, kind: kind)
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.leading, 12)
                    .padding(.trailing, 8)
                    .padding(.vertical, 7)
                    .background(
                        isSelected
                        ? themeManager.primaryColor.opacity(0.16)
                        : Color(.secondarySystemGroupedBackground),
                        in: Capsule()
                    )
                    .foregroundStyle(isSelected ? themeManager.primaryColor : Color.primary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .background(Color(.systemGroupedBackground))
    }

    private func setActiveTabID(_ id: String?) {
        if kind == .student {
            model.activeStudentTabID = id
        } else {
            model.activeMoodleTabID = id
        }
    }
}

private struct WebViewContainer: View {
    @ObservedObject var session: PortalSession
    @Environment(ThemeManager.self) private var themeManager

    var body: some View {
        VStack(spacing: 0) {
            // Compact top bar with page title, status & browser actions
            HStack(spacing: 10) {
                Button { session.goBack() } label: {
                    Image(systemName: "chevron.left")
                        .font(.body.weight(.semibold))
                }
                .disabled(!session.canGoBack)

                Button { session.goForward() } label: {
                    Image(systemName: "chevron.right")
                        .font(.body.weight(.semibold))
                }
                .disabled(!session.canGoForward)

                Button { session.goHome() } label: {
                    Image(systemName: "house.fill")
                        .font(.subheadline)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(session.pageTitle.isEmpty ? session.kind.title : session.pageTitle)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                    Text(session.loginStatus)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Button { session.reload() } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.subheadline.weight(.semibold))
                }

                Menu {
                    Button {
                        session.signInManually()
                    } label: {
                        Label("自動登入", systemImage: "person.badge.key")
                    }
                    Button(role: .destructive) {
                        session.clearWebsiteData()
                    } label: {
                        Label("清除 \(session.kind.shortTitle) Cookie", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.body.weight(.semibold))
                }
            }
            .foregroundStyle(themeManager.buttonColor)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color(.secondarySystemGroupedBackground))

            if session.isLoading && session.estimatedProgress < 1.0 {
                ProgressView(value: max(0.08, session.estimatedProgress))
                    .progressViewStyle(.linear)
                    .tint(themeManager.primaryColor)
            } else {
                Divider()
            }

            IOSWebView(webView: session.webView)
                .ignoresSafeArea(edges: .bottom)
        }
    }
}

private struct IOSWebView: UIViewRepresentable {
    let webView: WKWebView

    func makeUIView(context: Context) -> WKWebView {
        webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
