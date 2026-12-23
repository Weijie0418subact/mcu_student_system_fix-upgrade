package tw.edu.mcu.portalhelper.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material.icons.filled.School
import androidx.compose.material.icons.filled.MenuBook
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import tw.edu.mcu.portalhelper.model.AttendanceAction
import tw.edu.mcu.portalhelper.model.CourseListItem
import tw.edu.mcu.portalhelper.model.DashboardSnapshot
import tw.edu.mcu.portalhelper.model.SchedulePeriod

@Composable
fun DashboardScreen(
    snapshot: DashboardSnapshot,
    isSyncing: Boolean,
    studentStatus: String,
    moodleStatus: String,
    primaryColor: Color,
    onSync: () -> Unit,
    onOpenStudent: () -> Unit,
    onOpenMoodle: () -> Unit,
    onOpenSchedule: () -> Unit,
    onOpenGrades: () -> Unit,
    onOpenCourse: (CourseListItem) -> Unit,
    onOpenAttendance: (AttendanceAction) -> Unit
) {
    val today = SchedulePeriod.todayDayIndex()
    val todayLessons = snapshot.schedule
        .filter { it.dayIndex == today }
        .sortedBy { SchedulePeriod.sortIndex(it.periodCode) }

    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(16.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        item {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text("銘傳校務助手", style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold)
                IconButton(onClick = onSync, enabled = !isSyncing) {
                    if (isSyncing) {
                        CircularProgressIndicator(modifier = Modifier.size(20.dp), strokeWidth = 2.dp, color = primaryColor)
                    } else {
                        Icon(Icons.Default.Refresh, contentDescription = "同步資料", tint = primaryColor)
                    }
                }
            }
        }

        // PostLedger-style Gradient Hero Card
        item {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(20.dp))
                    .background(Brush.linearGradient(listOf(primaryColor, primaryColor.copy(alpha = 0.78f))))
                    .padding(18.dp)
            ) {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                        Text("MCU CAMPUS PORTAL", color = Color.White.copy(alpha = 0.85f), fontSize = 11.sp, fontWeight = FontWeight.Bold)
                        Text(snapshot.lastSyncedLabel, color = Color.White.copy(alpha = 0.85f), fontSize = 11.sp)
                    }
                    Text(
                        text = snapshot.greeting.ifBlank { "歡迎回來" },
                        color = Color.White,
                        fontSize = 24.sp,
                        fontWeight = FontWeight.Bold,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                        HeroMetric("本學期課程", "${snapshot.courses.size} 門")
                        HeroMetric("本週課表", "${snapshot.schedule.size} 節")
                        HeroMetric("已公告成績", "${snapshot.scores.size} 筆")
                    }
                }
            }
        }

        // Quick Portal Switch
        item {
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                PortalPillCard(
                    modifier = Modifier.weight(1f),
                    title = "學生系統",
                    status = studentStatus,
                    accent = primaryColor,
                    icon = { Icon(Icons.Default.School, contentDescription = null, tint = primaryColor) },
                    onClick = onOpenStudent
                )
                PortalPillCard(
                    modifier = Modifier.weight(1f),
                    title = "Moodle",
                    status = moodleStatus,
                    accent = primaryColor,
                    icon = { Icon(Icons.Default.MenuBook, contentDescription = null, tint = primaryColor) },
                    onClick = onOpenMoodle
                )
            }
        }

        // Today's Classes
        item {
            SectionHeader("今日課程", "完整課表", primaryColor, onOpenSchedule)
            Spacer(Modifier.height(6.dp))
            if (todayLessons.isEmpty()) {
                InfoCard(
                    if (snapshot.schedule.isEmpty()) "尚未同步課表，請登入學生系統後點右上角重新同步。" else "今日沒有排定課程，好好休息吧！"
                )
            } else {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    todayLessons.forEach { slot ->
                        Card(shape = RoundedCornerShape(14.dp), colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.5f))) {
                            Row(
                                modifier = Modifier.fillMaxWidth().padding(12.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(12.dp)
                            ) {
                                Text(
                                    SchedulePeriod.startTime(slot.periodCode),
                                    color = primaryColor,
                                    fontWeight = FontWeight.Bold,
                                    fontSize = 12.sp,
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(8.dp))
                                        .background(primaryColor.copy(alpha = 0.14f))
                                        .padding(horizontal = 8.dp, vertical = 6.dp)
                                )
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(slot.courseName, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                    if (slot.room.isNotBlank()) {
                                        Text("教室 ${slot.room}", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Courses
        item {
            SectionHeader("本學期課程", "🟢正常 🟡1/4 🔴1/3", primaryColor, null)
            Spacer(Modifier.height(6.dp))
            if (snapshot.courses.isEmpty()) {
                InfoCard("尚無課程資料，登入學生系統後會自動同步。")
            } else {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    snapshot.courses.sortedBy { it.classCode }.chunked(2).forEach { pair ->
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            pair.forEach { course ->
                                Card(
                                    modifier = Modifier.weight(1f).clickable { onOpenCourse(course) },
                                    shape = RoundedCornerShape(14.dp),
                                    colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.5f))
                                ) {
                                    Row(
                                        modifier = Modifier.padding(11.dp),
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                                    ) {
                                        Text(course.statusEmoji)
                                        Column(modifier = Modifier.weight(1f)) {
                                            Text(course.courseName, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                            Text(course.classCode, fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                        }
                                    }
                                }
                            }
                            if (pair.size == 1) Spacer(Modifier.weight(1f))
                        }
                    }
                }
            }
        }

        // Scores
        item {
            SectionHeader("成績查詢速覽", "完整成績", primaryColor, onOpenGrades)
            Spacer(Modifier.height(6.dp))
            if (snapshot.scores.isEmpty()) {
                InfoCard("目前沒有已公告成績，可點右上角開啟完整成績頁。")
            } else {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    snapshot.scores.forEach { sc ->
                        Card(
                            shape = RoundedCornerShape(14.dp),
                            colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.5f))
                        ) {
                            Column(modifier = Modifier.fillMaxWidth().padding(12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                    Text(sc.courseName, fontWeight = FontWeight.SemiBold, modifier = Modifier.weight(1f), maxLines = 1, overflow = TextOverflow.Ellipsis)
                                    Text("${sc.category} ${sc.credits}學分", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                }
                                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                    ScoreMini("平時", sc.regular)
                                    ScoreMini("期中", sc.midterm)
                                    ScoreMini("期末", sc.finalScore)
                                    ScoreMini("學期", sc.semester, primaryColor)
                                    ScoreMini("等級", sc.grade, primaryColor)
                                }
                            }
                        }
                    }
                }
            }
        }

        // Attendance 2x4 shortcuts
        item {
            Text("點名考勤快速入口", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
            Spacer(Modifier.height(8.dp))
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                AttendanceAction.entries.chunked(2).forEach { pair ->
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        pair.forEach { action ->
                            Card(
                                modifier = Modifier.weight(1f).clickable { onOpenAttendance(action) },
                                shape = RoundedCornerShape(14.dp),
                                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.5f))
                            ) {
                                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                    Text(action.title, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = primaryColor)
                                    Text(action.subtitle, fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun HeroMetric(title: String, value: String) {
    Column {
        Text(title, color = Color.White.copy(alpha = 0.8f), fontSize = 11.sp)
        Text(value, color = Color.White, fontWeight = FontWeight.Bold, fontSize = 15.sp)
    }
}

@Composable
private fun PortalPillCard(
    modifier: Modifier,
    title: String,
    status: String,
    accent: Color,
    icon: @Composable () -> Unit,
    onClick: () -> Unit
) {
    Card(
        modifier = modifier.clickable(onClick = onClick),
        shape = RoundedCornerShape(16.dp),
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.5f))
    ) {
        Row(modifier = Modifier.padding(12.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Box(
                modifier = Modifier.size(34.dp).clip(RoundedCornerShape(10.dp)).background(accent.copy(alpha = 0.14f)),
                contentAlignment = Alignment.Center
            ) { icon() }
            Column(modifier = Modifier.weight(1f)) {
                Text(title, fontWeight = FontWeight.SemiBold, fontSize = 14.sp)
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                    Box(Modifier.size(6.dp).clip(CircleShape).background(if (status == "已登入") Color(0xFF22C55E) else Color.Gray))
                    Text(status, fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
            }
        }
    }
}

@Composable
private fun SectionHeader(title: String, actionLabel: String, tint: Color, onAction: (() -> Unit)?) {
    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
        Text(title, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
        if (onAction != null) {
            TextButton(onClick = onAction) { Text(actionLabel, color = tint, fontSize = 12.sp) }
        } else {
            Text(actionLabel, fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

@Composable
private fun InfoCard(text: String) {
    Card(shape = RoundedCornerShape(14.dp), colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.45f))) {
        Text(text, modifier = Modifier.fillMaxWidth().padding(14.dp), fontSize = 13.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

@Composable
private fun ScoreMini(label: String, value: String, highlight: Color? = null) {
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        Text(label, fontSize = 10.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
        Text(
            value.ifBlank { "—" },
            fontSize = 12.sp,
            fontWeight = if (highlight != null) FontWeight.Bold else FontWeight.Medium,
            color = if (highlight != null && value.isNotBlank()) highlight else MaterialTheme.colorScheme.onSurface
        )
    }
}
