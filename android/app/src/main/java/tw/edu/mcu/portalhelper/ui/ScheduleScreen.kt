package tw.edu.mcu.portalhelper.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import tw.edu.mcu.portalhelper.model.SchedulePeriod
import tw.edu.mcu.portalhelper.model.ScheduleSlot

@Composable
fun ScheduleScreen(
    slots: List<ScheduleSlot>,
    primaryColor: Color
) {
    var mode by remember { mutableIntStateOf(1) } // 0 = daily, 1 = weekly auto-fit
    val visibleDays = remember(slots) {
        val maxDay = maxOf(4, slots.maxOfOrNull { it.dayIndex } ?: 4).coerceAtMost(6)
        (0..maxDay).toList()
    }
    var selectedDay by remember { mutableIntStateOf(SchedulePeriod.todayDayIndex().coerceAtMost(4)) }

    Column(modifier = Modifier.fillMaxSize().padding(top = 12.dp)) {
        Text(
            "本週課表",
            style = MaterialTheme.typography.headlineSmall,
            fontWeight = FontWeight.Bold,
            modifier = Modifier.padding(horizontal = 16.dp)
        )
        Spacer(Modifier.height(10.dp))

        SingleChoiceSegmentedButtonRow(
            modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp)
        ) {
            listOf("單日課表", "整週總覽").forEachIndexed { idx, label ->
                SegmentedButton(
                    selected = mode == idx,
                    onClick = { mode = idx },
                    shape = SegmentedButtonDefaults.itemShape(index = idx, count = 2)
                ) {
                    Text(label)
                }
            }
        }
        Spacer(Modifier.height(10.dp))

        if (slots.isEmpty()) {
            Box(modifier = Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                Text("尚無課表資料，請先登入學生系統並同步。", color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        } else if (mode == 0) {
            Row(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp),
                horizontalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                visibleDays.forEach { day ->
                    val selected = selectedDay == day
                    Box(
                        modifier = Modifier
                            .weight(1f)
                            .clip(RoundedCornerShape(10.dp))
                            .background(if (selected) primaryColor else MaterialTheme.colorScheme.surfaceVariant)
                            .clickable { selectedDay = day }
                            .padding(vertical = 8.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        Text(
                            SchedulePeriod.dayNames[day],
                            fontSize = 12.sp,
                            fontWeight = FontWeight.SemiBold,
                            color = if (selected) Color.White else MaterialTheme.colorScheme.onSurface
                        )
                    }
                }
            }
            Spacer(Modifier.height(10.dp))
            val daySlots = slots.filter { it.dayIndex == selectedDay }.sortedBy { SchedulePeriod.sortIndex(it.periodCode) }
            LazyColumn(
                contentPadding = PaddingValues(horizontal = 16.dp, vertical = 6.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                items(daySlots) { slot ->
                    Card(shape = RoundedCornerShape(14.dp), colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.5f))) {
                        Row(modifier = Modifier.fillMaxWidth().padding(12.dp), horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
                            Column(
                                modifier = Modifier.width(60.dp).clip(RoundedCornerShape(10.dp)).background(primaryColor.copy(alpha = 0.14f)).padding(vertical = 8.dp),
                                horizontalAlignment = Alignment.CenterHorizontally
                            ) {
                                Text("第${slot.periodCode}節", fontSize = 10.sp, color = primaryColor, fontWeight = FontWeight.Bold)
                                Text(SchedulePeriod.startTime(slot.periodCode), fontSize = 13.sp, fontWeight = FontWeight.Bold)
                            }
                            Column(modifier = Modifier.weight(1f)) {
                                Text(slot.courseName, fontWeight = FontWeight.SemiBold)
                                if (slot.room.isNotBlank()) Text("教室 ${slot.room}", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                Text(SchedulePeriod.timeRange(slot.periodCode), fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            }
                        }
                    }
                }
            }
        } else {
            // Auto-fit full week grid: zero horizontal scrolling!
            val present = slots.map { it.periodCode }.toSet()
            val periods = SchedulePeriod.order.filterIndexed { idx, code -> idx <= 9 || code in present }

            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 8.dp, vertical = 4.dp)
                    .clip(RoundedCornerShape(16.dp))
                    .background(MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.45f))
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth().background(primaryColor.copy(alpha = 0.15f)).padding(horizontal = 4.dp, vertical = 8.dp),
                    horizontalArrangement = Arrangement.spacedBy(3.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("節", modifier = Modifier.width(34.dp), textAlign = TextAlign.Center, fontSize = 11.sp, fontWeight = FontWeight.Bold, color = primaryColor)
                    visibleDays.forEach { day ->
                        Text(SchedulePeriod.dayNames[day], modifier = Modifier.weight(1f), textAlign = TextAlign.Center, fontSize = 11.sp, fontWeight = FontWeight.Bold, color = primaryColor)
                    }
                }
                periods.forEach { period ->
                    Row(
                        modifier = Modifier.fillMaxWidth().padding(horizontal = 4.dp, vertical = 3.dp),
                        horizontalArrangement = Arrangement.spacedBy(3.dp),
                        verticalAlignment = Alignment.Top
                    ) {
                        Column(
                            modifier = Modifier.width(34.dp).defaultMinSize(minHeight = 46.dp),
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.Center
                        ) {
                            Text(period, fontSize = 10.sp, fontWeight = FontWeight.Bold)
                            Text(SchedulePeriod.startTime(period), fontSize = 8.sp, color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1)
                        }
                        visibleDays.forEach { day ->
                            val matches = slots.filter { it.dayIndex == day && it.periodCode == period }
                            Column(modifier = Modifier.weight(1f).defaultMinSize(minHeight = 46.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                matches.forEach { slot ->
                                    Column(
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .defaultMinSize(minHeight = 44.dp)
                                            .clip(RoundedCornerShape(7.dp))
                                            .background(primaryColor.copy(alpha = 0.18f))
                                            .padding(horizontal = 4.dp, vertical = 3.dp)
                                    ) {
                                        Text(
                                            slot.courseName,
                                            fontSize = if (visibleDays.size >= 6) 9.sp else 10.sp,
                                            lineHeight = 12.sp,
                                            fontWeight = FontWeight.SemiBold,
                                            maxLines = 2,
                                            overflow = TextOverflow.Ellipsis
                                        )
                                        if (slot.room.isNotBlank()) {
                                            Text(
                                                slot.room,
                                                fontSize = 8.sp,
                                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                                                maxLines = 1,
                                                overflow = TextOverflow.Ellipsis
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }
                    HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.5f))
                }
            }
        }
    }
}
