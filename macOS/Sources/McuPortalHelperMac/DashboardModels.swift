import Foundation

struct CourseListItem: Codable, Identifiable, Hashable {
    let classCode: String
    let courseName: String
    let syllabusUrl: String
    let statusLevel: Int

    var id: String { "\(classCode)-\(courseName)" }

    var statusEmoji: String {
        switch statusLevel {
        case 3: "🔴"
        case 2: "🟡"
        default: "🟢"
        }
    }

    var statusDescription: String {
        switch statusLevel {
        case 3: "缺課已達 1/3 以上"
        case 2: "缺課已達 1/4 以上"
        default: "缺課低於 1/4"
        }
    }
}

struct ScheduleSlot: Codable, Identifiable, Hashable {
    let periodCode: String
    let dayIndex: Int
    let courseCode: String
    let courseName: String
    let room: String

    var id: String {
        "\(dayIndex)-\(periodCode)-\(courseCode)-\(courseName)-\(room)"
    }
}

struct ScoreRow: Codable, Identifiable, Hashable {
    let category: String
    let courseCode: String
    let courseName: String
    let credits: String
    let regular: String
    let midterm: String
    let finalScore: String
    let overAbsence: String
    let semester: String
    let grade: String

    var id: String { "\(semester)-\(courseCode)-\(courseName)" }
}

struct CourseExtraction: Decodable {
    let loggedIn: Bool
    let greeting: String
    let courses: [CourseListItem]
}

struct ScheduleExtraction: Decodable {
    let ready: Bool
    let slots: [ScheduleSlot]
}

struct ScoreExtraction: Decodable {
    let found: Bool
    let rows: [ScoreRow]
}

struct DashboardSnapshot: Codable {
    var greeting = ""
    var courses: [CourseListItem] = []
    var schedule: [ScheduleSlot] = []
    var scheduleSource = ""
    var scores: [ScoreRow] = []
    var lastSyncedAt: Date?

    static let empty = DashboardSnapshot()
}

enum DashboardParser {
    static func decode<T: Decodable>(_ value: Any, as type: T.Type) throws -> T {
        let data = try JSONSerialization.data(withJSONObject: value, options: [.fragmentsAllowed])
        return try JSONDecoder().decode(type, from: data)
    }
}

enum DashboardSyncError: LocalizedError {
    case notLoggedIn
    case navigationTimedOut(String)
    case invalidPage(String)

    var errorDescription: String? {
        switch self {
        case .notLoggedIn:
            "請先登入學生資訊系統，再同步課程、課表與成績。"
        case .navigationTimedOut(let page):
            "\(page)載入逾時，請確認登入狀態與網路連線後重試。"
        case .invalidPage(let page):
            "無法從\(page)讀取資料，校務網站版面可能已更新。"
        }
    }
}

enum AttendanceAction: String, CaseIterable, Identifiable {
    case regularLeave = "abs_w1.asp"
    case advanceLeave = "ABS_W4.asp"
    case examLeave = "ABS_W2.asp"
    case weeklySummary = "AbsWk_Qry1.asp"
    case weeklyDetails = "AbsWk_Qry2.asp"
    case courseLeave = "AbsWk_Qry3.asp"
    case attendanceInput = "ATTW_2.asp?proc=0"
    case notices = "ABS_W6.asp"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .regularLeave: "一般假請假"
        case .advanceLeave: "預先請假"
        case .examLeave: "考試請假"
        case .weeklySummary: "週累計查詢"
        case .weeklyDetails: "週明細查詢"
        case .courseLeave: "單科請假查詢"
        case .attendanceInput: "點名資料輸入"
        case .notices: "注意事項"
        }
    }

    var symbol: String {
        switch self {
        case .regularLeave: "doc.text"
        case .advanceLeave: "calendar.badge.clock"
        case .examLeave: "pencil.and.list.clipboard"
        case .weeklySummary: "chart.bar"
        case .weeklyDetails: "list.bullet.rectangle"
        case .courseLeave: "magnifyingglass"
        case .attendanceInput: "checkmark.circle"
        case .notices: "info.circle"
        }
    }

    var subtitle: String {
        switch self {
        case .regularLeave: "申請一般缺課與假別"
        case .advanceLeave: "預先安排請假申請"
        case .examLeave: "辦理考試請假"
        case .weeklySummary: "查看每週缺課累計"
        case .weeklyDetails: "檢視逐週點名明細"
        case .courseLeave: "查詢單科請假資料"
        case .attendanceInput: "查看或輸入點名資料"
        case .notices: "閱讀考勤相關規定"
        }
    }

    var destination: AppDestination {
        switch self {
        case .regularLeave: .regularLeave
        case .advanceLeave: .advanceLeave
        case .examLeave: .examLeave
        case .weeklySummary: .weeklySummary
        case .weeklyDetails: .weeklyDetails
        case .courseLeave: .courseLeave
        case .attendanceInput: .attendanceInput
        case .notices: .attendanceNotices
        }
    }

    var icon: String {
        switch self {
        case .regularLeave: "📄"
        case .advanceLeave: "📅"
        case .examLeave: "📝"
        case .weeklySummary: "📊"
        case .weeklyDetails: "📑"
        case .courseLeave: "🔍"
        case .attendanceInput: "✅"
        case .notices: "ℹ️"
        }
    }
}

enum SchedulePeriod {
    static let order = ["01", "02", "03", "04", "20", "05", "06", "07", "08", "09", "40", "50", "60", "70"]
    private static let times = [
        "01": "08:10", "02": "09:10", "03": "10:10", "04": "11:10",
        "20": "12:00", "05": "12:50", "06": "13:50", "07": "14:50",
        "08": "15:50", "09": "16:50", "40": "17:40", "50": "18:30",
        "60": "19:25", "70": "20:20"
    ]

    static func title(for code: String) -> String {
        times[code] ?? code
    }
}
