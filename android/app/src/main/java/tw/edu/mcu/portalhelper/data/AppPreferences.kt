package tw.edu.mcu.portalhelper.data

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import tw.edu.mcu.portalhelper.model.CourseListItem
import tw.edu.mcu.portalhelper.model.DashboardSnapshot
import tw.edu.mcu.portalhelper.model.ScheduleSlot
import tw.edu.mcu.portalhelper.model.ScoreRow

class AppPreferences(context: Context) {
    private val prefs = context.getSharedPreferences("mcu_portal_helper_prefs", Context.MODE_PRIVATE)

    var studentUsername: String
        get() = prefs.getString("student.username", "") ?: ""
        set(value) = prefs.edit().putString("student.username", value).apply()

    var studentPassword: String
        get() = prefs.getString("student.password", "") ?: ""
        set(value) = prefs.edit().putString("student.password", value).apply()

    var useSameForMoodle: Boolean
        get() = prefs.getBoolean("credentials.useSameForMoodle", true)
        set(value) = prefs.edit().putBoolean("credentials.useSameForMoodle", value).apply()

    var moodleUsername: String
        get() = prefs.getString("moodle.username", "") ?: ""
        set(value) = prefs.edit().putString("moodle.username", value).apply()

    var moodlePassword: String
        get() = prefs.getString("moodle.password", "") ?: ""
        set(value) = prefs.edit().putString("moodle.password", value).apply()

    var studentAutoFill: Boolean
        get() = prefs.getBoolean("student.autoFill", true)
        set(value) = prefs.edit().putBoolean("student.autoFill", value).apply()

    var studentAutoLogin: Boolean
        get() = prefs.getBoolean("student.autoLogin", true)
        set(value) = prefs.edit().putBoolean("student.autoLogin", value).apply()

    var moodleAutoFill: Boolean
        get() = prefs.getBoolean("moodle.autoFill", true)
        set(value) = prefs.edit().putBoolean("moodle.autoFill", value).apply()

    var moodleAutoFillPassword: Boolean
        get() = prefs.getBoolean("moodle.autoFillPassword", false)
        set(value) = prefs.edit().putBoolean("moodle.autoFillPassword", value).apply()

    var moodleAutoLogin: Boolean
        get() = prefs.getBoolean("moodle.autoLogin", true)
        set(value) = prefs.edit().putBoolean("moodle.autoLogin", value).apply()

    var autoFixCookieErrors: Boolean
        get() = prefs.getBoolean("student.autoFixCookieErrors", true)
        set(value) = prefs.edit().putBoolean("student.autoFixCookieErrors", value).apply()

    var primaryHex: String
        get() = prefs.getString("theme.primaryHex", "#157F63") ?: "#157F63"
        set(value) = prefs.edit().putString("theme.primaryHex", value).apply()

    var appearanceMode: String
        get() = prefs.getString("theme.appearance", "system") ?: "system"
        set(value) = prefs.edit().putString("theme.appearance", value).apply()

    fun saveSnapshot(snapshot: DashboardSnapshot) {
        val root = JSONObject().apply {
            put("greeting", snapshot.greeting)
            put("scheduleSource", snapshot.scheduleSource)
            put("lastSyncedLabel", snapshot.lastSyncedLabel)
            put("courses", JSONArray().apply {
                snapshot.courses.forEach { c ->
                    put(JSONObject().apply {
                        put("classCode", c.classCode)
                        put("courseName", c.courseName)
                        put("syllabusUrl", c.syllabusUrl)
                        put("statusLevel", c.statusLevel)
                    })
                }
            })
            put("schedule", JSONArray().apply {
                snapshot.schedule.forEach { s ->
                    put(JSONObject().apply {
                        put("periodCode", s.periodCode)
                        put("dayIndex", s.dayIndex)
                        put("courseCode", s.courseCode)
                        put("courseName", s.courseName)
                        put("room", s.room)
                    })
                }
            })
            put("scores", JSONArray().apply {
                snapshot.scores.forEach { sc ->
                    put(JSONObject().apply {
                        put("category", sc.category)
                        put("courseCode", sc.courseCode)
                        put("courseName", sc.courseName)
                        put("credits", sc.credits)
                        put("regular", sc.regular)
                        put("midterm", sc.midterm)
                        put("finalScore", sc.finalScore)
                        put("overAbsence", sc.overAbsence)
                        put("semester", sc.semester)
                        put("grade", sc.grade)
                    })
                }
            })
        }
        prefs.edit().putString("dashboard.snapshot", root.toString()).apply()
    }

    fun loadSnapshot(): DashboardSnapshot {
        val raw = prefs.getString("dashboard.snapshot", null) ?: return DashboardSnapshot()
        return runCatching {
            val root = JSONObject(raw)
            val courses = mutableListOf<CourseListItem>()
            root.optJSONArray("courses")?.let { arr ->
                for (i in 0 until arr.length()) {
                    val o = arr.getJSONObject(i)
                    courses += CourseListItem(
                        o.optString("classCode"),
                        o.optString("courseName"),
                        o.optString("syllabusUrl"),
                        o.optInt("statusLevel", 1)
                    )
                }
            }
            val schedule = mutableListOf<ScheduleSlot>()
            root.optJSONArray("schedule")?.let { arr ->
                for (i in 0 until arr.length()) {
                    val o = arr.getJSONObject(i)
                    schedule += ScheduleSlot(
                        o.optString("periodCode"),
                        o.optInt("dayIndex"),
                        o.optString("courseCode"),
                        o.optString("courseName"),
                        o.optString("room")
                    )
                }
            }
            val scores = mutableListOf<ScoreRow>()
            root.optJSONArray("scores")?.let { arr ->
                for (i in 0 until arr.length()) {
                    val o = arr.getJSONObject(i)
                    scores += ScoreRow(
                        o.optString("category"),
                        o.optString("courseCode"),
                        o.optString("courseName"),
                        o.optString("credits"),
                        o.optString("regular"),
                        o.optString("midterm"),
                        o.optString("finalScore"),
                        o.optString("overAbsence"),
                        o.optString("semester"),
                        o.optString("grade")
                    )
                }
            }
            DashboardSnapshot(
                greeting = root.optString("greeting"),
                courses = courses,
                schedule = schedule,
                scheduleSource = root.optString("scheduleSource"),
                scores = scores,
                lastSyncedLabel = root.optString("lastSyncedLabel", "已載入快取")
            )
        }.getOrDefault(DashboardSnapshot())
    }

    fun clearSnapshot() {
        prefs.edit().remove("dashboard.snapshot").apply()
    }
}
