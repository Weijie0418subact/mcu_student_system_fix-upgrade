import AppKit
import SwiftUI

struct DashboardView: View {
    @ObservedObject var model: AppModel

    private var snapshot: DashboardSnapshot { model.dashboardSync.snapshot }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                summary
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 16) {
                        todayCard
                        courseSection
                    }
                    .frame(maxWidth: .infinity, alignment: .topLeading)

                    attendanceSection
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                scheduleSection
                scoreSection
                footer
            }
            .padding(24)
            .frame(maxWidth: 1020, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(DashboardPalette.canvas)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 18) {
            VStack(alignment: .leading, spacing: 5) {
                Text(Date.now.formatted(.dateTime.weekday(.wide).month().day()))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(DashboardPalette.muted)
                Text(snapshot.greeting.isEmpty ? "歡迎回來" : snapshot.greeting)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(DashboardPalette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text("今天的校務與學習進度")
                    .font(.callout)
                    .foregroundStyle(DashboardPalette.muted)
            }
            Spacer(minLength: 12)
            Button {
                model.syncDashboard()
            } label: {
                Label(model.dashboardSync.isSyncing ? "同步中…" : "同步資料", systemImage: "arrow.clockwise")
                    .font(.callout.weight(.semibold))
                    .padding(.horizontal, 15)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
            .tint(DashboardPalette.green)
            .disabled(model.dashboardSync.isSyncing)
            .help("同步本學期課程、週課表與成績")
        }
        .padding(.bottom, 2)
    }

    private var summary: some View {
        HStack(spacing: 14) {
            SummaryMetric(
                title: "本學期課程",
                value: "\(snapshot.courses.count)",
                detail: "門修課",
                symbol: "books.vertical",
                tint: DashboardPalette.green
            )
            SummaryMetric(
                title: "本週課表",
                value: "\(snapshot.schedule.count)",
                detail: "個課程節次",
                symbol: "calendar",
                tint: DashboardPalette.blue
            )
            SummaryMetric(
                title: "已公告成績",
                value: "\(snapshot.scores.count)",
                detail: "筆資料",
                symbol: "chart.bar",
                tint: DashboardPalette.amber
            )
            VStack(alignment: .leading, spacing: 8) {
                Label("資料同步", systemImage: "clock.arrow.circlepath")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DashboardPalette.ink)
                Text(model.dashboardSync.status)
                    .font(.callout)
                    .foregroundStyle(DashboardPalette.muted)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: 74, alignment: .leading)
            .dashboardCard()
        }
    }

    private var todayCard: some View {
        let day = (Calendar.current.component(.weekday, from: .now) + 5) % 7
        let lessons = snapshot.schedule
            .filter { $0.dayIndex == day }
            .sorted { periodIndex($0.periodCode) < periodIndex($1.periodCode) }
        return HStack(spacing: 18) {
            Image(systemName: "sun.max.fill")
                .font(.system(size: 24))
                .foregroundStyle(DashboardPalette.green)
                .frame(width: 50, height: 50)
                .background(DashboardPalette.green.opacity(0.1), in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text("今日課程")
                    .font(.headline)
                    .foregroundStyle(DashboardPalette.ink)
                Text(lessons.first.map {
                    [SchedulePeriod.title(for: $0.periodCode), $0.courseName, $0.room]
                        .filter { !$0.isEmpty }
                        .joined(separator: "・")
                }
                     ?? (snapshot.schedule.isEmpty ? "同步課表後會顯示今日課程" : "今日沒有排定課程"))
                    .font(.callout)
                    .foregroundStyle(DashboardPalette.muted)
                    .lineLimit(1)
            }
            Spacer()
            Text(lessons.isEmpty ? "—" : "\(lessons.count) 節")
                .font(.title3.weight(.bold))
                .foregroundStyle(DashboardPalette.green)
        }
        .padding(16)
        .background(DashboardPalette.mint, in: RoundedRectangle(cornerRadius: 18))
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(DashboardPalette.green.opacity(0.12), lineWidth: 1)
        }
    }

    private var scheduleSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeading("本週課表", subtitle: snapshot.scheduleSource.isEmpty ? "學生資訊系統同步" : snapshot.scheduleSource)
            if snapshot.schedule.isEmpty {
                EmptyDashboardCard(
                    symbol: "calendar.badge.clock",
                    title: "尚無課表資料",
                    detail: "登入學生資訊系統後同步，或使用左側「選課課表」查看完整課表。"
                )
            } else {
                ScheduleBoard(slots: snapshot.schedule)
            }
        }
    }

    private var courseSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeading("本學期課程", subtitle: "點選課程可直接開啟教學大綱")
            if snapshot.courses.isEmpty {
                EmptyDashboardCard(
                    symbol: "books.vertical",
                    title: "尚無課程資料",
                    detail: "完成學生系統登入後，課程列表與缺課狀態會自動同步。"
                )
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(snapshot.courses.sorted { $0.classCode < $1.classCode }) { course in
                        Button {
                            model.openSyllabus(course)
                        } label: {
                            HStack(spacing: 12) {
                                Text(course.statusEmoji)
                                    .font(.title3)
                                    .accessibilityLabel(course.statusDescription)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(course.courseName)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(DashboardPalette.ink)
                                        .lineLimit(1)
                                    Text(course.classCode)
                                        .font(.caption)
                                        .foregroundStyle(DashboardPalette.muted)
                                }
                                Spacer(minLength: 4)
                                Image(systemName: "arrow.up.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(DashboardPalette.green)
                            }
                            .padding(13)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(DashboardPalette.surface, in: RoundedRectangle(cornerRadius: 14))
                            .overlay {
                                RoundedRectangle(cornerRadius: 14)
                                    .strokeBorder(DashboardPalette.border, lineWidth: 1)
                            }
                        }
                        .buttonStyle(.plain)
                        .help(course.statusDescription)
                    }
                }
                .padding(14)
                .background(DashboardPalette.surface, in: RoundedRectangle(cornerRadius: 18))
                .overlay {
                    RoundedRectangle(cornerRadius: 18).strokeBorder(DashboardPalette.border, lineWidth: 1)
                }
            }
            HStack(spacing: 14) {
                Text("🟢 缺課低於 1/4")
                Text("🟡 缺課達 1/4")
                Text("🔴 缺課達 1/3")
            }
            .font(.caption)
            .foregroundStyle(DashboardPalette.muted)
            .padding(.horizontal, 4)
        }
    }

    private var scoreSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeading("成績查詢速覽", subtitle: "同步成績表中的完整欄位")
            if snapshot.scores.isEmpty {
                EmptyDashboardCard(
                    symbol: "chart.bar.xaxis",
                    title: "目前沒有已公告成績",
                    detail: "如需查看歷年成績，請使用左側「成績查詢」開啟完整系統。"
                )
            } else {
                ScrollView(.horizontal) {
                    VStack(spacing: 0) {
                        scoreRow(["科目名稱", "選別", "學分", "平時", "期中", "期末", "學期", "等級", "缺課"])
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(DashboardPalette.deepGreen)
                            .background(DashboardPalette.mint)
                        ForEach(snapshot.scores) { score in
                            scoreRow([
                                score.courseName,
                                score.category,
                                score.credits,
                                score.regular.isEmpty ? "—" : score.regular,
                                score.midterm.isEmpty ? "—" : score.midterm,
                                score.finalScore.isEmpty ? "—" : score.finalScore,
                                score.semester.isEmpty ? "—" : score.semester,
                                score.grade.isEmpty ? "—" : score.grade,
                                score.overAbsence.isEmpty ? "—" : score.overAbsence
                            ])
                            Divider().overlay(DashboardPalette.border)
                        }
                    }
                    .frame(minWidth: 840)
                }
                .dashboardCard()
            }
        }
    }

    private var attendanceSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeading("點名考勤快速入口", subtitle: "八項考勤功能")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(AttendanceAction.allCases) { action in
                    Button {
                        model.select(action.destination)
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            Image(systemName: action.symbol)
                                .font(.title3)
                                .foregroundStyle(DashboardPalette.green)
                            Text(action.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(DashboardPalette.ink)
                                .lineLimit(1)
                            Text(action.subtitle)
                                .font(.caption)
                                .foregroundStyle(DashboardPalette.muted)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, minHeight: 82, alignment: .leading)
                        .padding(12)
                        .background(DashboardPalette.surface, in: RoundedRectangle(cornerRadius: 14))
                        .overlay {
                            RoundedRectangle(cornerRadius: 14).strokeBorder(DashboardPalette.border, lineWidth: 1)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Image(systemName: "lock.shield")
            Text("學生系統與 Moodle 使用獨立網站資料；帳密存放於 macOS 鑰匙圈，概覽快取只保存在這台 Mac。")
        }
        .font(.caption)
        .foregroundStyle(DashboardPalette.muted)
        .padding(.horizontal, 3)
        .padding(.bottom, 8)
    }

    private func sectionHeading(_ title: String, subtitle: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.title2.weight(.bold))
                .foregroundStyle(DashboardPalette.ink)
            Spacer()
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(DashboardPalette.muted)
        }
    }

    private func scoreRow(_ values: [String]) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                Text(value.isEmpty ? "—" : value)
                    .font(index == 0 ? .subheadline.weight(.medium) : .caption)
                    .foregroundStyle(DashboardPalette.ink)
                    .lineLimit(1)
                    .frame(width: index == 0 ? 190 : (index == 6 ? 92 : 72), alignment: index == 0 ? .leading : .center)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 10)
            }
        }
        .padding(.horizontal, 8)
    }

    private func periodIndex(_ code: String) -> Int {
        SchedulePeriod.order.firstIndex(of: code) ?? .max
    }
}

private struct ScheduleBoard: View {
    let slots: [ScheduleSlot]

    private let dayNames = ["週一", "週二", "週三", "週四", "週五", "週六", "週日"]

    private var days: [Int] {
        let validDays = slots.map(\.dayIndex).filter { (0...6).contains($0) }
        let latestDay = max(4, validDays.max() ?? 4)
        return Array(0...min(6, latestDay))
    }

    private var periods: [String] {
        let present = Set(slots.map(\.periodCode))
        return SchedulePeriod.order.enumerated()
            .filter { $0.offset <= 9 || present.contains($0.element) }
            .map(\.element)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Text("時間")
                    .frame(width: 64)
                ForEach(days, id: \.self) { day in
                    Text(dayNames[day])
                        .frame(maxWidth: .infinity)
                }
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(DashboardPalette.deepGreen)
            .padding(.vertical, 10)
            .background(DashboardPalette.mint)

            ForEach(periods, id: \.self) { period in
                HStack(alignment: .top, spacing: 6) {
                    Text(SchedulePeriod.title(for: period))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(DashboardPalette.muted)
                        .frame(width: 64)
                        .frame(minHeight: 52)
                    ForEach(days, id: \.self) { day in
                        let matches = slots.filter { $0.dayIndex == day && $0.periodCode == period }
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(matches) { slot in
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(slot.courseName)
                                        .font(.caption.weight(.semibold))
                                        .lineLimit(2)
                                    if !slot.room.isEmpty {
                                        Text("📍 \(slot.room)")
                                            .font(.system(size: 10))
                                            .lineLimit(1)
                                            .foregroundStyle(DashboardPalette.muted)
                                    }
                                }
                                .frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(DashboardPalette.mint, in: RoundedRectangle(cornerRadius: 9))
                                .help("\(slot.courseCode) \(slot.courseName)\n教室：\(slot.room)\n\(SchedulePeriod.title(for: period))・\(dayNames[day])")
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .top)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                Divider().overlay(DashboardPalette.border)
            }
        }
        .background(DashboardPalette.surface, in: RoundedRectangle(cornerRadius: 16))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16).strokeBorder(DashboardPalette.border, lineWidth: 1)
        }
    }
}

private struct SummaryMetric: View {
    let title: String
    let value: String
    let detail: String
    let symbol: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: symbol)
                .font(.caption.weight(.medium))
                .foregroundStyle(DashboardPalette.muted)
                .lineLimit(1)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(value)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(tint)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(DashboardPalette.muted)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 74, alignment: .leading)
        .dashboardCard()
    }
}

private struct EmptyDashboardCard: View {
    let symbol: String
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(DashboardPalette.green)
                .frame(width: 38, height: 38)
                .background(DashboardPalette.mint, in: RoundedRectangle(cornerRadius: 11))
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(DashboardPalette.ink)
                Text(detail).font(.caption).foregroundStyle(DashboardPalette.muted)
            }
            Spacer()
        }
        .padding(16)
        .dashboardCard()
    }
}

enum DashboardPalette {
    static let canvas = Color(nsColor: .windowBackgroundColor)
    static let surface = Color(nsColor: .controlBackgroundColor)
    static let ink = Color(nsColor: .labelColor)
    static let muted = Color(nsColor: .secondaryLabelColor)
    static let green = Color(nsColor: .systemGreen)
    static let deepGreen = Color(nsColor: .systemGreen)
    static let mint = Color(nsColor: .unemphasizedSelectedContentBackgroundColor)
    static let blue = Color(nsColor: .systemBlue)
    static let amber = Color(nsColor: .systemOrange)
    static let border = Color(nsColor: .separatorColor)
}

private struct DashboardCardModifier: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16)
        if #available(macOS 26.0, *) {
            content
                .padding(14)
                .glassEffect(.regular, in: shape)
                .overlay {
                    shape.strokeBorder(DashboardPalette.border.opacity(0.7), lineWidth: 1)
                }
        } else {
            content
                .padding(14)
                .background(DashboardPalette.surface, in: shape)
                .overlay {
                    shape.strokeBorder(DashboardPalette.border, lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.025), radius: 8, y: 3)
            }
    }
}

private extension View {
    func dashboardCard() -> some View {
        modifier(DashboardCardModifier())
    }
}
