import SwiftUI

struct MainTabView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(ThemeManager.self) private var themeManager

    var body: some View {
        ZStack(alignment: .top) {
            TabView(selection: $model.selectedTab) {
                DashboardView()
                    .tabItem {
                        Label("總覽", systemImage: "square.grid.2x2.fill")
                    }
                    .tag(MainTab.dashboard)

                ScheduleView()
                    .tabItem {
                        Label("課表", systemImage: "calendar")
                    }
                    .tag(MainTab.schedule)

                PortalBrowserView(kind: .student)
                    .tabItem {
                        Label("學生系統", systemImage: "graduationcap.fill")
                    }
                    .tag(MainTab.student)

                PortalBrowserView(kind: .moodle)
                    .tabItem {
                        Label("Moodle", systemImage: "books.vertical.fill")
                    }
                    .tag(MainTab.moodle)

                SettingsView()
                    .tabItem {
                        Label("設定", systemImage: "gearshape.fill")
                    }
                    .tag(MainTab.settings)
            }
            .tint(themeManager.primaryColor)

            if let notice = model.notice {
                NoticeBannerView(notice: notice) {
                    withAnimation(.snappy) { model.notice = nil }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(20)
                .task(id: notice.id) {
                    try? await Task.sleep(for: .seconds(4.5))
                    guard !Task.isCancelled, model.notice?.id == notice.id else { return }
                    withAnimation(.snappy) { model.notice = nil }
                }
            }
        }
    }
}

private struct NoticeBannerView: View {
    let notice: AppNotice
    let dismiss: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: notice.isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .font(.title3)
                .foregroundStyle(notice.isError ? Color.orange : Color.green)

            VStack(alignment: .leading, spacing: 2) {
                Text(notice.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                Text(notice.message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 4)

            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
                    .padding(6)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.12), radius: 12, y: 6)
    }
}
