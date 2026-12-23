import Foundation

enum PortalKind: String, CaseIterable, Identifiable {
    case student
    case moodle

    var id: String { rawValue }

    var title: String {
        switch self {
        case .student: return "學生資訊系統"
        case .moodle: return "Moodle 課程"
        }
    }

    var shortTitle: String {
        switch self {
        case .student: return "學生系統"
        case .moodle: return "Moodle"
        }
    }

    var symbol: String {
        switch self {
        case .student: return "graduationcap.fill"
        case .moodle: return "books.vertical.fill"
        }
    }

    var homeURL: URL {
        switch self {
        case .student:
            return URL(string: "https://www.mcu.edu.tw/student/new-query/default.asp")!
        case .moodle:
            return URL(string: "https://moodle.mcu.edu.tw/mcu/mysemmnetcourses.php")!
        }
    }

    static let attendanceEntryURL = URL(string: "https://www.mcu.edu.tw/student/new-query/att_abs/index.asp?data=1")!
    static let attendanceBaseURL = URL(string: "https://www.mcu.edu.tw/student/new-query/att_abs/")!
    static let gradesEntryURL = URL(string: "https://www.mcu.edu.tw/student/new-query/Default_AspNet.asp?n=webmcu221")!
    static let scheduleEntryURL = URL(string: "https://www.mcu.edu.tw/student/new-query/Default_AspNet.asp?n=SEL_QUERY_M")!
    static let fallbackScheduleURL = URL(string: "https://www.mcu.edu.tw/student/new-query/sel-5-2.asp")!

    var profileID: UUID {
        let key = "ios.web-profile.\(rawValue)"
        if let value = UserDefaults.standard.string(forKey: key),
           let id = UUID(uuidString: value) {
            return id
        }
        let id = UUID()
        UserDefaults.standard.set(id.uuidString, forKey: key)
        return id
    }
}

enum MainTab: String, CaseIterable, Identifiable {
    case dashboard
    case schedule
    case student
    case moodle
    case settings

    var id: String { rawValue }
}

struct CourseListItem: Codable, Identifiable, Hashable {
    let classCode: String
    let courseName: String
    let syllabusUrl: String
    let statusLevel: Int

    var id: String { "\(classCode)-\(courseName)" }

    var statusEmoji: String {
        switch statusLevel {
        case 3: return "🔴"
        case 2: return "🟡"
        default: return "🟢"
        }
    }

    var statusDescription: String {
        switch statusLevel {
        case 3: return "缺課已達 1/3 以上"
        case 2: return "缺課已達 1/4 以上"
        default: return "缺課低於 1/4"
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
            return "請先登入學生資訊系統，再同步課程、課表與成績。"
        case .navigationTimedOut(let page):
            return "\(page)載入逾時，請確認登入狀態與網路連線後重試。"
        case .invalidPage(let page):
            return "無法從\(page)讀取資料，校務網站版面可能已更新。"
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
        case .regularLeave: return "一般假請假"
        case .advanceLeave: return "預先請假"
        case .examLeave: return "考試請假"
        case .weeklySummary: return "週累計查詢"
        case .weeklyDetails: return "週明細查詢"
        case .courseLeave: return "單科請假查詢"
        case .attendanceInput: return "點名資料輸入"
        case .notices: return "注意事項"
        }
    }

    var symbol: String {
        switch self {
        case .regularLeave: return "doc.text.fill"
        case .advanceLeave: return "calendar.badge.clock"
        case .examLeave: return "pencil.and.list.clipboard"
        case .weeklySummary: return "chart.bar.fill"
        case .weeklyDetails: return "list.bullet.rectangle.fill"
        case .courseLeave: return "magnifyingglass"
        case .attendanceInput: return "checkmark.circle.fill"
        case .notices: return "info.circle.fill"
        }
    }

    var subtitle: String {
        switch self {
        case .regularLeave: return "申請一般缺課與假別"
        case .advanceLeave: return "預先安排請假申請"
        case .examLeave: return "辦理考試請假"
        case .weeklySummary: return "查看每週缺課累計"
        case .weeklyDetails: return "檢視逐週點名明細"
        case .courseLeave: return "查詢單科請假資料"
        case .attendanceInput: return "查看或輸入點名資料"
        case .notices: return "閱讀考勤相關規定"
        }
    }
}

enum SchedulePeriod {
    static let order = ["01", "02", "03", "04", "20", "05", "06", "07", "08", "09", "40", "50", "60", "70"]
    static let dayNames = ["週一", "週二", "週三", "週四", "週五", "週六", "週日"]

    private static let times = [
        "01": "08:10", "02": "09:10", "03": "10:10", "04": "11:10",
        "20": "12:00", "05": "12:50", "06": "13:50", "07": "14:50",
        "08": "15:50", "09": "16:50", "40": "17:40", "50": "18:30",
        "60": "19:25", "70": "20:20"
    ]

    private static let endTimes = [
        "01": "09:00", "02": "10:00", "03": "11:00", "04": "12:00",
        "20": "12:50", "05": "13:40", "06": "14:40", "07": "15:40",
        "08": "16:40", "09": "17:40", "40": "18:30", "50": "19:20",
        "60": "20:15", "70": "21:10"
    ]

    static func title(for code: String) -> String {
        times[code] ?? code
    }

    static func timeRange(for code: String) -> String {
        if let start = times[code], let end = endTimes[code] {
            return "\(start) – \(end)"
        }
        return code
    }

    static func sortIndex(for code: String) -> Int {
        order.firstIndex(of: code) ?? .max
    }

    static var todayDayIndex: Int {
        (Calendar.current.component(.weekday, from: .now) + 5) % 7
    }
}

struct AppNotice: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let message: String
    let isError: Bool
}
