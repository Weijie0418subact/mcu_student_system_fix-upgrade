import XCTest
@testable import McuPortalHelperMac

final class DashboardParserTests: XCTestCase {
    func testCourseExtractionPreservesAttendanceStatusAndSyllabus() throws {
        let payload: [String: Any] = [
            "loggedIn": true,
            "greeting": "15361031 楊同學您好",
            "courses": [
                [
                    "classCode": "CS101",
                    "courseName": "程式設計",
                    "syllabusUrl": "https://www.mcu.edu.tw/course/CS101",
                    "statusLevel": 3
                ]
            ]
        ]

        let result = try DashboardParser.decode(payload, as: CourseExtraction.self)

        XCTAssertTrue(result.loggedIn)
        XCTAssertEqual(result.greeting, "15361031 楊同學您好")
        XCTAssertEqual(result.courses.first?.statusLevel, 3)
        XCTAssertEqual(result.courses.first?.statusDescription, "缺課已達 1/3 以上")
        XCTAssertEqual(result.courses.first?.syllabusUrl, "https://www.mcu.edu.tw/course/CS101")
    }

    func testScoreExtractionPreservesWindowsScoreFields() throws {
        let payload: [String: Any] = [
            "found": true,
            "rows": [
                [
                    "category": "必修",
                    "courseCode": "CS101",
                    "courseName": "程式設計",
                    "credits": "3",
                    "regular": "88",
                    "midterm": "90",
                    "finalScore": "92",
                    "overAbsence": "否",
                    "semester": "1141",
                    "grade": "A"
                ]
            ]
        ]

        let result = try DashboardParser.decode(payload, as: ScoreExtraction.self)

        XCTAssertTrue(result.found)
        XCTAssertEqual(result.rows.first?.finalScore, "92")
        XCTAssertEqual(result.rows.first?.semester, "1141")
        XCTAssertEqual(result.rows.first?.overAbsence, "否")
    }

    func testAllEightAttendanceActionsHaveDirectDestinations() {
        XCTAssertEqual(AttendanceAction.allCases.count, 8)
        XCTAssertEqual(AttendanceAction.attendanceInput.rawValue, "ATTW_2.asp?proc=0")
        XCTAssertEqual(AttendanceAction.attendanceInput.destination, .attendanceInput)
    }

    func testSchedulePeriodCodesUseCampusTimeLabels() {
        XCTAssertEqual(SchedulePeriod.title(for: "01"), "08:10")
        XCTAssertEqual(SchedulePeriod.title(for: "20"), "12:00")
        XCTAssertEqual(SchedulePeriod.title(for: "70"), "20:20")
        XCTAssertEqual(SchedulePeriod.title(for: "unknown"), "unknown")
    }
}
