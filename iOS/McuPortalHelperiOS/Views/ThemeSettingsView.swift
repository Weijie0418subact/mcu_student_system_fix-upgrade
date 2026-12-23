import SwiftUI
import UIKit

/// PostLedger-inspired theme customization view allowing 8 vibrant presets,
/// a full primary ColorPicker, and independent color overrides for buttons,
/// schedule tiles, score badges, and attendance shortcuts.
struct ThemeSettingsView: View {
    @Environment(ThemeManager.self) private var themeManager

    var body: some View {
        let primaryBinding = Binding<Color>(
            get: { themeManager.primaryColor },
            set: { themeManager.primaryHex = $0.toHex() }
        )

        Form {
            Section("年輕活潑預設主題色") {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(ThemeManager.presets) { preset in
                        let isSelected = themeManager.primaryHex.uppercased() == preset.hex.uppercased()
                        Button {
                            themeManager.applyPreset(preset)
                        } label: {
                            HStack(spacing: 10) {
                                Circle()
                                    .fill(Color(hex: preset.hex))
                                    .frame(width: 24, height: 24)
                                    .overlay(
                                        Circle()
                                            .stroke(Color.white.opacity(0.6), lineWidth: 1.5)
                                    )
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(preset.name)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Text(preset.subtitle)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if isSelected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(Color(hex: preset.hex))
                                }
                            }
                            .padding(10)
                            .background(
                                isSelected
                                ? Color(hex: preset.hex).opacity(0.14)
                                : Color(.tertiarySystemGroupedBackground)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(isSelected ? Color(hex: preset.hex) : Color.clear, lineWidth: 1.5)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
            }

            Section("App 主顏色調色盤") {
                ColorPicker("主色調（底部導覽列、總覽 Hero 卡片）", selection: primaryBinding, supportsOpacity: false)
            }

            Section {
                customZoneRow(
                    title: "主要按鈕顏色",
                    isEnabled: Binding(
                        get: { themeManager.useCustomButtonColor },
                        set: { themeManager.useCustomButtonColor = $0 }
                    ),
                    color: Binding(
                        get: { Color(hex: themeManager.buttonHex) },
                        set: { themeManager.buttonHex = $0.toHex() }
                    )
                )

                customZoneRow(
                    title: "課表卡片代表色",
                    isEnabled: Binding(
                        get: { themeManager.useCustomScheduleColor },
                        set: { themeManager.useCustomScheduleColor = $0 }
                    ),
                    color: Binding(
                        get: { Color(hex: themeManager.scheduleHex) },
                        set: { themeManager.scheduleHex = $0.toHex() }
                    )
                )

                customZoneRow(
                    title: "成績標章代表色",
                    isEnabled: Binding(
                        get: { themeManager.useCustomScoreColor },
                        set: { themeManager.useCustomScoreColor = $0 }
                    ),
                    color: Binding(
                        get: { Color(hex: themeManager.scoreHex) },
                        set: { themeManager.scoreHex = $0.toHex() }
                    )
                )

                customZoneRow(
                    title: "點名考勤代表色",
                    isEnabled: Binding(
                        get: { themeManager.useCustomAttendanceColor },
                        set: { themeManager.useCustomAttendanceColor = $0 }
                    ),
                    color: Binding(
                        get: { Color(hex: themeManager.attendanceHex) },
                        set: { themeManager.attendanceHex = $0.toHex() }
                    )
                )
            } header: {
                Text("細部元件獨立配色")
            } footer: {
                Text("未開啟獨立自訂的元件會自動跟隨「App 主顏色」；所有危險／清除按鈕維持固定警示色以確保操作辨識。")
            }

            Section("即時配色預覽") {
                VStack(spacing: 12) {
                    HStack(spacing: 10) {
                        Button("同步資料") {}
                            .buttonStyle(.borderedProminent)
                            .tint(themeManager.buttonColor)

                        Label("課表", systemImage: "calendar")
                            .font(.caption.bold())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(themeManager.scheduleColor.opacity(0.16))
                            .foregroundStyle(themeManager.scheduleColor)
                            .clipShape(Capsule())

                        Label("成績", systemImage: "chart.bar.fill")
                            .font(.caption.bold())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(themeManager.scoreColor.opacity(0.16))
                            .foregroundStyle(themeManager.scoreColor)
                            .clipShape(Capsule())

                        Spacer()

                        Image(systemName: "checklist")
                            .font(.subheadline.bold())
                            .foregroundStyle(themeManager.attendanceColor)
                    }
                }
                .padding(.vertical, 4)
            }

            Section {
                Button(role: .destructive) {
                    themeManager.resetAllToDefault()
                } label: {
                    Label("恢復原廠預設配色", systemImage: "arrow.counterclockwise")
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
                .tint(.red)
            }
        }
        .navigationTitle("主題色與元件配色")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func customZoneRow(
        title: String,
        isEnabled: Binding<Bool>,
        color: Binding<Color>
    ) -> some View {
        VStack(spacing: 8) {
            Toggle(title, isOn: isEnabled)
                .tint(themeManager.primaryColor)
            if isEnabled.wrappedValue {
                ColorPicker("選擇「\(title)」", selection: color, supportsOpacity: false)
            }
        }
    }
}
