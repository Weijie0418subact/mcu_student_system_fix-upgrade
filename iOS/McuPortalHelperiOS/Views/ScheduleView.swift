import SwiftUI
import UIKit

struct ScheduleView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(ThemeManager.self) private var themeManager

    private enum DisplayMode: String, CaseIterable {
        case daily = "單日課表"
        case weekly = "整週總覽"
    }

    @State private var displayMode: DisplayMode = .daily
    @State private var selectedDay: Int = min(SchedulePeriod.todayDayIndex, 4)
    @State private var hapticCounter = 0

    private var slots: [ScheduleSlot] { model.dashboardSync.snapshot.schedule }

    private var visibleDays: [Int] {
        let validDays = slots.map(\.dayIndex).filter { (0...6).contains($0) }
        let latestDay = max(4, validDays.max() ?? 4)
        return Array(0...min(6, latestDay))
    }

    private var visiblePeriods: [String] {
        let present = Set(slots.map(\.periodCode))
        return SchedulePeriod.order.enumerated()
            .filter { $0.offset <= 9 || present.contains($0.element) }
            .map(\.element)
    }

    private var selectedDaySlots: [ScheduleSlot] {
        slots
            .filter { $0.dayIndex == selectedDay }
            .sorted { SchedulePeriod.sortIndex(for: $0.periodCode) < SchedulePeriod.sortIndex(for: $1.periodCode) }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("課表檢視", selection: $displayMode) {
                    ForEach(DisplayMode.allCases, id: \.self) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.top, 8)
                .padding(.bottom, 10)

                if slots.isEmpty {
                    emptyScheduleView
                } else if displayMode == .daily {
                    dailyScheduleView
                } else {
                    weeklyGridView
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("本週課表")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button {
                            model.syncDashboard()
                        } label: {
                            Label("重新同步課表", systemImage: "arrow.clockwise")
                        }
                        Button {
                            model.openFullSchedule()
                        } label: {
                            Label("開啟網頁版選課課表", systemImage: "safari")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle.fill")
                            .font(.title3)
                            .foregroundStyle(themeManager.buttonColor)
                    }
                }
            }
            .sensoryFeedback(.selection, trigger: hapticCounter)
            .onAppear {
                let today = SchedulePeriod.todayDayIndex
                if visibleDays.contains(today) {
                    selectedDay = today
                }
            }
        }
    }

    private var emptyScheduleView: some View {
        ScrollView {
            VStack(spacing: 14) {
                Image(systemName: "calendar.badge.clock")
                    .font(.system(size: 44))
                    .foregroundStyle(themeManager.scheduleColor)
                Text("尚無課表資料")
                    .font(.headline)
                Text("請先在「設定」輸入學生系統帳密並登入，系統會自動抓取本學期課表。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button {
                    model.syncDashboard()
                } label: {
                    Label(model.dashboardSync.isSyncing ? "同步中…" : "立即同步", systemImage: "arrow.clockwise")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(themeManager.buttonColor)
                .disabled(model.dashboardSync.isSyncing)
            }
            .padding(32)
            .frame(maxWidth: .infinity)
        }
    }

    private var dailyScheduleView: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                ForEach(visibleDays, id: \.self) { day in
                    let isSelected = selectedDay == day
                    let isToday = day == SchedulePeriod.todayDayIndex
                    Button {
                        selectedDay = day
                        hapticCounter += 1
                    } label: {
                        VStack(spacing: 4) {
                            Text(SchedulePeriod.dayNames[day])
                                .font(.caption.weight(.semibold))
                            Circle()
                                .fill(isToday ? (isSelected ? Color.white : themeManager.scheduleColor) : Color.clear)
                                .frame(width: 5, height: 5)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            isSelected
                            ? themeManager.scheduleColor
                            : Color(.secondarySystemGroupedBackground),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)

            ScrollView {
                if selectedDaySlots.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "cup.and.saucer.fill")
                            .font(.title)
                            .foregroundStyle(themeManager.scheduleColor.opacity(0.75))
                        Text("\(SchedulePeriod.dayNames[selectedDay])沒有排定課程")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(40)
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .padding(.horizontal)
                } else {
                    VStack(spacing: 10) {
                        ForEach(selectedDaySlots) { slot in
                            HStack(spacing: 14) {
                                VStack(alignment: .center, spacing: 2) {
                                    Text("第 \(slot.periodCode) 節")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(themeManager.scheduleColor)
                                    Text(SchedulePeriod.title(for: slot.periodCode))
                                        .font(.subheadline.weight(.bold).monospacedDigit())
                                        .foregroundStyle(.primary)
                                }
                                .frame(width: 68)
                                .padding(.vertical, 10)
                                .background(themeManager.scheduleColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(slot.courseName)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    HStack(spacing: 10) {
                                        if !slot.room.isEmpty {
                                            Label(slot.room, systemImage: "mappin.and.ellipse")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                        if !slot.courseCode.isEmpty {
                                            Text(slot.courseCode)
                                                .font(.caption2.monospaced())
                                                .foregroundStyle(.tertiary)
                                        }
                                    }
                                    Text(SchedulePeriod.timeRange(for: slot.periodCode))
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(12)
                            .background(Color(.secondarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 16)
                }
            }
            .refreshable {
                await model.dashboardSync.syncNow()
            }
        }
    }

    private var weeklyGridView: some View {
        GeometryReader { geo in
            let dayCount = max(1, visibleDays.count)
            let horizontalInset: CGFloat = 10
            let timeColWidth: CGFloat = dayCount >= 6 ? 32 : 36
            let spacing: CGFloat = 3
            let innerPadding: CGFloat = 6
            let availableForDays = max(
                160,
                geo.size.width - (horizontalInset * 2) - (innerPadding * 2) - timeColWidth - (spacing * CGFloat(dayCount))
            )
            let dayColWidth = floor(availableForDays / CGFloat(dayCount))
            let rowMinHeight: CGFloat = dayCount >= 6 ? 44 : 48

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 0) {
                    HStack(spacing: spacing) {
                        Text("節")
                            .frame(width: timeColWidth)
                        ForEach(visibleDays, id: \.self) { day in
                            Text(SchedulePeriod.dayNames[day])
                                .frame(width: dayColWidth)
                        }
                    }
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(themeManager.scheduleColor)
                    .padding(.horizontal, innerPadding)
                    .padding(.vertical, 9)
                    .background(themeManager.scheduleColor.opacity(0.14))

                    ForEach(visiblePeriods, id: \.self) { period in
                        HStack(alignment: .top, spacing: spacing) {
                            VStack(spacing: 1) {
                                Text(period)
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(.primary)
                                Text(SchedulePeriod.title(for: period))
                                    .font(.system(size: 8.5).monospacedDigit())
                                    .foregroundStyle(.secondary)
                                    .minimumScaleFactor(0.75)
                                    .lineLimit(1)
                            }
                            .frame(width: timeColWidth)
                            .frame(minHeight: rowMinHeight)

                            ForEach(visibleDays, id: \.self) { day in
                                let matches = slots.filter { $0.dayIndex == day && $0.periodCode == period }
                                VStack(spacing: 2) {
                                    ForEach(matches) { slot in
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(slot.courseName)
                                                .font(.system(size: dayCount >= 6 ? 9.5 : 10.5, weight: .semibold))
                                                .foregroundStyle(.primary)
                                                .lineLimit(2)
                                                .minimumScaleFactor(0.75)
                                            if !slot.room.isEmpty {
                                                Text(slot.room)
                                                    .font(.system(size: 8.5))
                                                    .foregroundStyle(.secondary)
                                                    .lineLimit(1)
                                                    .minimumScaleFactor(0.75)
                                            }
                                        }
                                        .frame(maxWidth: .infinity, minHeight: rowMinHeight - 4, alignment: .topLeading)
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 4)
                                        .background(
                                            themeManager.scheduleColor.opacity(0.15),
                                            in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        )
                                    }
                                }
                                .frame(width: dayColWidth)
                                .frame(minHeight: rowMinHeight, alignment: .top)
                            }
                        }
                        .padding(.horizontal, innerPadding)
                        .padding(.vertical, 3)
                        Divider()
                    }
                }
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .padding(.horizontal, horizontalInset)
                .padding(.bottom, 16)
            }
            .refreshable {
                await model.dashboardSync.syncNow()
            }
        }
    }
}
