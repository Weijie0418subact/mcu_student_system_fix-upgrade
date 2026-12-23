package tw.edu.mcu.portalhelper.model

import java.util.Calendar

enum class PortalKind(
    val title: String,
    val shortTitle: String,
    val homeUrl: String
) {
    STUDENT("學生資訊系統", "學生系統", "https://www.mcu.edu.tw/student/new-query/default.asp"),
    MOODLE("Moodle 課程", "Moodle", "https://moodle.mcu.edu.tw/mcu/mysemmnetcourses.php");

    companion object {
        const val ATTENDANCE_ENTRY_URL = "https://www.mcu.edu.tw/student/new-query/att_abs/index.asp?data=1"
        const val ATTENDANCE_BASE_URL = "https://www.mcu.edu.tw/student/new-query/att_abs/"
        const val GRADES_ENTRY_URL = "https://www.mcu.edu.tw/student/new-query/Default_AspNet.asp?n=webmcu221"
        const val SCHEDULE_ENTRY_URL = "https://www.mcu.edu.tw/student/new-query/Default_AspNet.asp?n=SEL_QUERY_M"
        const val FALLBACK_SCHEDULE_URL = "https://www.mcu.edu.tw/student/new-query/sel-5-2.asp"
    }
}

enum class MainTab(val label: String) {
    DASHBOARD("總覽"),
    SCHEDULE("課表"),
    STUDENT("學生系統"),
    MOODLE("Moodle"),
    SETTINGS("設定")
}

data class CourseListItem(
    val classCode: String,
    val courseName: String,
    val syllabusUrl: String,
    val statusLevel: Int
) {
    val statusEmoji: String
        get() = when (statusLevel) {
            3 -> "🔴"
            2 -> "🟡"
            else -> "🟢"
        }
}

data class ScheduleSlot(
    val periodCode: String,
    val dayIndex: Int,
    val courseCode: String,
    val courseName: String,
    val room: String
)

data class ScoreRow(
    val category: String,
    val courseCode: String,
    val courseName: String,
    val credits: String,
    val regular: String,
    val midterm: String,
    val finalScore: String,
    val overAbsence: String,
    val semester: String,
    val grade: String
)

data class DashboardSnapshot(
    val greeting: String = "",
    val courses: List<CourseListItem> = emptyList(),
    val schedule: List<ScheduleSlot> = emptyList(),
    val scheduleSource: String = "",
    val scores: List<ScoreRow> = emptyList(),
    val lastSyncedLabel: String = "尚未同步"
)

enum class AttendanceAction(val path: String, val title: String, val subtitle: String) {
    REGULAR_LEAVE("abs_w1.asp", "一般假請假", "申請一般缺課與假別"),
    ADVANCE_LEAVE("ABS_W4.asp", "預先請假", "預先安排請假申請"),
    EXAM_LEAVE("ABS_W2.asp", "考試請假", "辦理考試請假"),
    WEEKLY_SUMMARY("AbsWk_Qry1.asp", "週累計查詢", "查看每週缺課累計"),
    WEEKLY_DETAILS("AbsWk_Qry2.asp", "週明細查詢", "檢視逐週點名明細"),
    COURSE_LEAVE("AbsWk_Qry3.asp", "單科請假查詢", "查詢單科請假資料"),
    ATTENDANCE_INPUT("ATTW_2.asp?proc=0", "點名資料輸入", "查看或輸入點名資料"),
    NOTICES("ABS_W6.asp", "注意事項", "閱讀考勤相關規定")
}

object SchedulePeriod {
    val order = listOf("01", "02", "03", "04", "20", "05", "06", "07", "08", "09", "40", "50", "60", "70")
    val dayNames = listOf("週一", "週二", "週三", "週四", "週五", "週六", "週日")

    private val startTimes = mapOf(
        "01" to "08:10", "02" to "09:10", "03" to "10:10", "04" to "11:10",
        "20" to "12:00", "05" to "12:50", "06" to "13:50", "07" to "14:50",
        "08" to "15:50", "09" to "16:50", "40" to "17:40", "50" to "18:30",
        "60" to "19:25", "70" to "20:20"
    )

    private val endTimes = mapOf(
        "01" to "09:00", "02" to "10:00", "03" to "11:00", "04" to "12:00",
        "20" to "12:50", "05" to "13:40", "06" to "14:40", "07" to "15:40",
        "08" to "16:40", "09" to "17:40", "40" to "18:30", "50" to "19:20",
        "60" to "20:15", "70" to "21:10"
    )

    fun startTime(code: String): String = startTimes[code] ?: code
    fun timeRange(code: String): String {
        val s = startTimes[code]
        val e = endTimes[code]
        return if (s != null && e != null) "$s – $e" else code
    }

    fun sortIndex(code: String): Int = order.indexOf(code).let { if (it < 0) Int.MAX_VALUE else it }

    fun todayDayIndex(): Int {
        val dow = Calendar.getInstance().get(Calendar.DAY_OF_WEEK)
        return (dow + 5) % 7
    }
}
