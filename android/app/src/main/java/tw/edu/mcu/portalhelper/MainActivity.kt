package tw.edu.mcu.portalhelper

import android.annotation.SuppressLint
import android.os.Bundle
import android.webkit.CookieManager
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CalendarMonth
import androidx.compose.material.icons.filled.Dashboard
import androidx.compose.material.icons.filled.MenuBook
import androidx.compose.material.icons.filled.School
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.Text
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.zIndex
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import org.json.JSONObject
import tw.edu.mcu.portalhelper.data.AppPreferences
import tw.edu.mcu.portalhelper.data.PortalScripts
import tw.edu.mcu.portalhelper.model.CourseListItem
import tw.edu.mcu.portalhelper.model.DashboardSnapshot
import tw.edu.mcu.portalhelper.model.MainTab
import tw.edu.mcu.portalhelper.model.PortalKind
import tw.edu.mcu.portalhelper.model.ScheduleSlot
import tw.edu.mcu.portalhelper.model.ScoreRow
import tw.edu.mcu.portalhelper.ui.AppearanceMode
import tw.edu.mcu.portalhelper.ui.DashboardScreen
import tw.edu.mcu.portalhelper.ui.PortalWebViewScreen
import tw.edu.mcu.portalhelper.ui.ScheduleScreen
import tw.edu.mcu.portalhelper.ui.SettingsScreen
import tw.edu.mcu.portalhelper.ui.ThemeState
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val prefs = AppPreferences(applicationContext)
        setContent {
            val themeState = remember { ThemeState(prefs) }
            val darkTheme = when (themeState.appearanceMode) {
                AppearanceMode.SYSTEM -> isSystemInDarkTheme()
                AppearanceMode.LIGHT -> false
                AppearanceMode.DARK -> true
            }
            val colorScheme = if (darkTheme) {
                darkColorScheme(primary = themeState.primaryColor)
            } else {
                lightColorScheme(primary = themeState.primaryColor)
            }
            MaterialTheme(colorScheme = colorScheme) {
                McuPortalHelperAndroidApp(prefs = prefs, themeState = themeState)
            }
        }
    }
}

@SuppressLint("SetJavaScriptEnabled")
@Composable
private fun McuPortalHelperAndroidApp(
    prefs: AppPreferences,
    themeState: ThemeState
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val snackbarHostState = remember { SnackbarHostState() }

    var selectedTab by remember { mutableStateOf(MainTab.DASHBOARD) }
    var snapshot by remember { mutableStateOf(prefs.loadSnapshot()) }
    var isSyncing by remember { mutableStateOf(false) }
    var studentStatus by remember { mutableStateOf("連線中…") }
    var moodleStatus by remember { mutableStateOf("連線中…") }

    var studentWebView by remember { mutableStateOf<WebView?>(null) }
    var moodleWebView by remember { mutableStateOf<WebView?>(null) }

    fun showToast(msg: String) {
        scope.launch { snackbarHostState.showSnackbar(msg) }
    }

    fun triggerSync() {
        if (isSyncing) return
        val primaryWv = studentWebView ?: return
        isSyncing = true
        scope.launch {
            try {
                // 1. Extract courses directly from studentWebView if on default.asp
                primaryWv.evaluateJavascript(PortalScripts.EXTRACT_COURSES_SCRIPT) { raw ->
                    val json = runCatching {
                        JSONObject(JSONObject("{\"v\":$raw}").getString("v"))
                    }.getOrNull()
                    if (json != null && json.optBoolean("loggedIn")) {
                        val courses = mutableListOf<CourseListItem>()
                        json.optJSONArray("courses")?.let { arr ->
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
                        val time = SimpleDateFormat("HH:mm", Locale.TAIWAN).format(Date())
                        val updated = snapshot.copy(
                            greeting = json.optString("greeting", "歡迎回來"),
                            courses = courses,
                            lastSyncedLabel = "已同步 $time"
                        )
                        snapshot = updated
                        prefs.saveSnapshot(updated)
                    }
                }

                // 2. Background WebView for schedule & scores
                val worker = WebView(context).apply {
                    settings.javaScriptEnabled = true
                    settings.domStorageEnabled = true
                    layout(0, 0, 1280, 900)
                }

                var stage = 0
                worker.webViewClient = object : WebViewClient() {
                    override fun onPageFinished(view: WebView?, url: String?) {
                        val u = url ?: return
                        if (u.contains("Default_AspNet.asp", ignoreCase = true)) return
                        if (stage == 0 && u.contains("sel-5-2.asp", ignoreCase = true)) {
                            stage = 1
                            scope.launch {
                                delay(400)
                                view?.evaluateJavascript(PortalScripts.EXTRACT_FALLBACK_SCHEDULE_SCRIPT) { raw ->
                                    val json = runCatching { JSONObject(JSONObject("{\"v\":$raw}").getString("v")) }.getOrNull()
                                    val slots = mutableListOf<ScheduleSlot>()
                                    json?.optJSONArray("slots")?.let { arr ->
                                        for (i in 0 until arr.length()) {
                                            val o = arr.getJSONObject(i)
                                            slots += ScheduleSlot(
                                                o.optString("periodCode"),
                                                o.optInt("dayIndex"),
                                                o.optString("courseCode"),
                                                o.optString("courseName"),
                                                o.optString("room")
                                            )
                                        }
                                    }
                                    if (slots.isNotEmpty()) {
                                        snapshot = snapshot.copy(schedule = slots.distinct(), scheduleSource = "本學期課表")
                                        prefs.saveSnapshot(snapshot)
                                    }
                                    view.loadUrl(PortalKind.GRADES_ENTRY_URL)
                                }
                            }
                        } else if (stage == 1 && u.contains("mcu221", ignoreCase = true)) {
                            stage = 2
                            scope.launch {
                                delay(600)
                                view?.evaluateJavascript(PortalScripts.EXTRACT_SCORES_SCRIPT) { raw ->
                                    val json = runCatching { JSONObject(JSONObject("{\"v\":$raw}").getString("v")) }.getOrNull()
                                    val rows = mutableListOf<ScoreRow>()
                                    json?.optJSONArray("rows")?.let { arr ->
                                        for (i in 0 until arr.length()) {
                                            val o = arr.getJSONObject(i)
                                            rows += ScoreRow(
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
                                    val time = SimpleDateFormat("HH:mm", Locale.TAIWAN).format(Date())
                                    snapshot = snapshot.copy(scores = rows, lastSyncedLabel = "同步完成 $time")
                                    prefs.saveSnapshot(snapshot)
                                    isSyncing = false
                                    showToast("概覽資料同步完成")
                                    worker.destroy()
                                }
                            }
                        }
                    }
                }
                worker.loadUrl(PortalKind.FALLBACK_SCHEDULE_URL)
                delay(18000)
                if (isSyncing) {
                    isSyncing = false
                    worker.destroy()
                }
            } catch (_: Exception) {
                isSyncing = false
            }
        }
    }

    Scaffold(
        snackbarHost = { SnackbarHost(snackbarHostState) },
        bottomBar = {
            NavigationBar {
                MainTab.entries.forEach { tab ->
                    val icon = when (tab) {
                        MainTab.DASHBOARD -> Icons.Default.Dashboard
                        MainTab.SCHEDULE -> Icons.Default.CalendarMonth
                        MainTab.STUDENT -> Icons.Default.School
                        MainTab.MOODLE -> Icons.Default.MenuBook
                        MainTab.SETTINGS -> Icons.Default.Settings
                    }
                    NavigationBarItem(
                        selected = selectedTab == tab,
                        onClick = { selectedTab = tab },
                        icon = { Icon(icon, contentDescription = tab.label) },
                        label = { Text(tab.label, maxLines = 1) }
                    )
                }
            }
        }
    ) { innerPadding ->
        Box(modifier = Modifier.fillMaxSize().padding(innerPadding)) {
            // Keep both WebViews alive so sessions persist across tab switches
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .alpha(if (selectedTab == MainTab.STUDENT) 1f else 0f)
                    .zIndex(if (selectedTab == MainTab.STUDENT) 2f else 0f)
            ) {
                PortalWebViewScreen(
                    kind = PortalKind.STUDENT,
                    prefs = prefs,
                    primaryColor = themeState.primaryColor,
                    webViewHolder = { studentWebView = it },
                    onStatusChanged = { studentStatus = it },
                    onAuthenticated = { triggerSync() },
                    onMessage = { showToast(it) }
                )
            }

            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .alpha(if (selectedTab == MainTab.MOODLE) 1f else 0f)
                    .zIndex(if (selectedTab == MainTab.MOODLE) 2f else 0f)
            ) {
                PortalWebViewScreen(
                    kind = PortalKind.MOODLE,
                    prefs = prefs,
                    primaryColor = themeState.primaryColor,
                    webViewHolder = { moodleWebView = it },
                    onStatusChanged = { moodleStatus = it },
                    onAuthenticated = {},
                    onMessage = { showToast(it) }
                )
            }

            if (selectedTab == MainTab.DASHBOARD) {
                Box(modifier = Modifier.fillMaxSize().zIndex(3f)) {
                    DashboardScreen(
                        snapshot = snapshot,
                        isSyncing = isSyncing,
                        studentStatus = studentStatus,
                        moodleStatus = moodleStatus,
                        primaryColor = themeState.primaryColor,
                        onSync = { triggerSync() },
                        onOpenStudent = { selectedTab = MainTab.STUDENT },
                        onOpenMoodle = { selectedTab = MainTab.MOODLE },
                        onOpenSchedule = { selectedTab = MainTab.SCHEDULE },
                        onOpenGrades = {
                            studentWebView?.loadUrl(PortalKind.GRADES_ENTRY_URL)
                            selectedTab = MainTab.STUDENT
                        },
                        onOpenCourse = { course ->
                            if (course.syllabusUrl.startsWith("https://")) {
                                studentWebView?.loadUrl(course.syllabusUrl)
                                selectedTab = MainTab.STUDENT
                            }
                        },
                        onOpenAttendance = { action ->
                            studentWebView?.loadUrl(PortalKind.ATTENDANCE_BASE_URL + action.path)
                            selectedTab = MainTab.STUDENT
                        }
                    )
                }
            }

            if (selectedTab == MainTab.SCHEDULE) {
                Box(modifier = Modifier.fillMaxSize().zIndex(3f)) {
                    ScheduleScreen(slots = snapshot.schedule, primaryColor = themeState.primaryColor)
                }
            }

            if (selectedTab == MainTab.SETTINGS) {
                Box(modifier = Modifier.fillMaxSize().zIndex(3f)) {
                    SettingsScreen(
                        prefs = prefs,
                        themeState = themeState,
                        onSaved = {
                            studentWebView?.loadUrl(PortalKind.STUDENT.homeUrl)
                            moodleWebView?.loadUrl(PortalKind.MOODLE.homeUrl)
                            showToast("設定已儲存，正在重新連線")
                        },
                        onClearCookies = {
                            CookieManager.getInstance().removeAllCookies(null)
                            CookieManager.getInstance().flush()
                            studentWebView?.loadUrl(PortalKind.STUDENT.homeUrl)
                            moodleWebView?.loadUrl(PortalKind.MOODLE.homeUrl)
                            showToast("已清除所有 Cookie")
                        },
                        onClearCache = {
                            prefs.clearSnapshot()
                            snapshot = DashboardSnapshot()
                            showToast("已清除本機快取")
                        }
                    )
                }
            }
        }
    }
}
