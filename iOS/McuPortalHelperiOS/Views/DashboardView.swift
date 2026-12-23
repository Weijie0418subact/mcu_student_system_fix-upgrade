import SwiftUI
import UIKit

struct DashboardView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(ThemeManager.self) private var themeManager

    private var snapshot: DashboardSnapshot { model.dashboardSync.snapshot }

    private var todayLessons: [ScheduleSlot] {
        let today = SchedulePeriod.todayDayIndex
        return snapshot.schedule
            .filter { $0.dayIndex == today }
            .sorted { SchedulePeriod.sortIndex(for: $0.periodCode) < SchedulePeriod.sortIndex(for: $1.periodCode) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    heroCard
                    portalQuickSwitchRow
                    todaySection
                    courseSection
                    scoreSection
                    attendanceSection
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("銘傳校務助手")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        model.syncDashboard()
                    } label: {
                        if model.dashboardSync.isSyncing {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Image(systemName: "arrow.clockwise.circle.fill")
                                .font(.title3)
                                .foregroundStyle(themeManager.buttonColor)
                        }
                    }
                    .disabled(model.dashboardSync.isSyncing)
                }
            }
            .refreshable {
                await model.dashboardSync.syncNow()
            }
        }
    }

    // MARK: - PostLedger-style Gradient Hero Card

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                Label(
                    Date.now.formatted(.dateTime.month().day().weekday(.abbreviated)),
                    systemImage: "sparkles"
                )
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.9))

                Spacer()

                Text(model.dashboardSync.status)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1)
            }

            Text(snapshot.greeting.isEmpty ? "歡迎回來" : snapshot.greeting)
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            HStack(spacing: 12) {
                heroMiniColumn(title: "本學期課程", value: "\(snapshot.courses.count) 門")
                Divider()
                    .background(Color.white.opacity(0.32))
                    .frame(height: 26)
                heroMiniColumn(title: "本週課表", value: "\(snapshot.schedule.count) 節")
                Divider()
                    .background(Color.white.opacity(0.32))
                    .frame(height: 26)
                heroMiniColumn(title: "已公告成績", value: "\(snapshot.scores.count) 筆")
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [themeManager.primaryColor, themeManager.primaryColor.opacity(0.78)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: themeManager.primaryColor.opacity(0.24), radius: 10, y: 4)
    }

    private func heroMiniColumn(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.8))
            Text(value)
                .font(.subheadline.weight(.bold).monospacedDigit())
                .foregroundStyle(.white)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Portal Connection Status & Quick Switch

    private var portalQuickSwitchRow: some View {
        HStack(spacing: 12) {
            portalStatusPill(
                title: "學生系統",
                symbol: "graduationcap.fill",
                status: model.studentSession.loginStatus,
                tint: themeManager.primaryColor
            ) {
                model.selectedTab = .student
            }

            portalStatusPill(
                title: "Moodle",
                symbol: "books.vertical.fill",
                status: model.moodleSession.loginStatus,
                tint: themeManager.scheduleColor
            ) {
                model.selectedTab = .moodle
            }
        }
    }

    private func portalStatusPill(
        title: String,
        symbol: String,
        status: String,
        tint: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(tint)
                    .frame(width: 34, height: 34)
                    .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    HStack(spacing: 4) {
                        Circle()
                            .fill(status == "已登入" ? Color.green : Color.secondary.opacity(0.5))
                            .frame(width: 6, height: 6)
                        Text(status)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Today's Classes

    private var todaySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("今日課程", systemImage: "sun.max.fill")
                    .font(.headline)
                    .foregroundStyle(.primary)
                Spacer()
                Button("完整課表") {
                    model.selectedTab = .schedule
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(themeManager.buttonColor)
            }

            if todayLessons.isEmpty {
                HStack(spacing: 12) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.title2)
                        .foregroundStyle(themeManager.scheduleColor)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(snapshot.schedule.isEmpty ? "尚未同步課表" : "今日沒有排定課程")
                            .font(.subheadline.weight(.semibold))
                        Text(snapshot.schedule.isEmpty ? "下拉更新或登入學生系統後自動同步" : "好好休息或安排自主學習吧")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(14)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            } else {
                VStack(spacing: 8) {
                    ForEach(todayLessons) { slot in
                        HStack(spacing: 12) {
                            Text(SchedulePeriod.title(for: slot.periodCode))
                                .font(.caption.weight(.bold).monospacedDigit())
                                .foregroundStyle(themeManager.scheduleColor)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                                .background(themeManager.scheduleColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(slot.courseName)
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                if !slot.room.isEmpty {
                                    Text("教室 \(slot.room)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                        }
                        .padding(12)
                        .background(Color(.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
            }
        }
    }

    // MARK: - Courses Grid

    private var courseSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("本學期課程", systemImage: "books.vertical.fill")
                    .font(.headline)
                Spacer()
                Text("🟢正常 🟡1/4 🔴1/3")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            if snapshot.courses.isEmpty {
                emptyCard(
                    symbol: "book.closed.fill",
                    title: "尚無課程資料",
                    detail: "完成學生系統登入後，本學期修課清單與缺課燈號會自動同步。"
                )
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(snapshot.courses.sorted { $0.classCode < $1.classCode }) { course in
                        Button {
                            model.openSyllabus(course)
                        } label: {
                            HStack(spacing: 8) {
                                Text(course.statusEmoji)
                                    .font(.body)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(course.courseName)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Text(course.classCode)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(11)
                            .background(Color(.secondarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: - Scores

    private var scoreSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("成績查詢速覽", systemImage: "chart.bar.xaxis")
                    .font(.headline)
                Spacer()
                Button("完整成績") {
                    model.openFullGrades()
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(themeManager.buttonColor)
            }

            if snapshot.scores.isEmpty {
                emptyCard(
                    symbol: "chart.bar.doc.horizontal",
                    title: "目前沒有已公告成績",
                    detail: "如需查詢歷年成績，可點右上角「完整成績」。"
                )
            } else {
                VStack(spacing: 10) {
                    ForEach(snapshot.scores) { score in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(score.courseName)
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                Spacer()
                                if !score.category.isEmpty {
                                    Text(score.category)
                                        .font(.caption2.weight(.semibold))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(themeManager.scoreColor.opacity(0.15), in: Capsule())
                                        .foregroundStyle(themeManager.scoreColor)
                                }
                                if !score.credits.isEmpty {
                                    Text("\(score.credits) 學分")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }

                            HStack(spacing: 0) {
                                scorePill(label: "平時", value: score.regular)
                                scorePill(label: "期中", value: score.midterm)
                                scorePill(label: "期末", value: score.finalScore)
                                scorePill(label: "學期", value: score.semester, highlight: true)
                                scorePill(label: "等級", value: score.grade, highlight: true)
                            }
                        }
                        .padding(13)
                        .background(Color(.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }
            }
        }
    }

    private func scorePill(label: String, value: String, highlight: Bool = false) -> some View {
        VStack(spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value.isEmpty ? "—" : value)
                .font(.caption.weight(highlight ? .bold : .medium).monospacedDigit())
                .foregroundStyle(highlight && !value.isEmpty ? themeManager.scoreColor : Color.primary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Attendance Shortcuts

    private var attendanceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("點名考勤快速入口", systemImage: "checklist")
                .font(.headline)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(AttendanceAction.allCases) { action in
                    Button {
                        model.openAttendance(action)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: action.symbol)
                                .font(.body)
                                .foregroundStyle(themeManager.attendanceColor)
                                .frame(width: 32, height: 32)
                                .background(themeManager.attendanceColor.opacity(0.13), in: RoundedRectangle(cornerRadius: 9, style: .continuous))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(action.title)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Text(action.subtitle)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(11)
                        .background(Color(.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func emptyCard(symbol: String, title: String, detail: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(themeManager.primaryColor)
                .frame(width: 38, height: 38)
                .background(themeManager.primaryColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
