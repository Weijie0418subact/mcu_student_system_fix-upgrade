package tw.edu.mcu.portalhelper.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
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
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import tw.edu.mcu.portalhelper.BuildConfig
import tw.edu.mcu.portalhelper.data.AppPreferences

@Composable
fun SettingsScreen(
    prefs: AppPreferences,
    themeState: ThemeState,
    onSaved: () -> Unit,
    onClearCookies: () -> Unit,
    onClearCache: () -> Unit
) {
    var studentUser by remember { mutableStateOf(prefs.studentUsername) }
    var studentPass by remember { mutableStateOf(prefs.studentPassword) }
    var useSame by remember { mutableStateOf(prefs.useSameForMoodle) }
    var moodleUser by remember { mutableStateOf(prefs.moodleUsername) }
    var moodlePass by remember { mutableStateOf(prefs.moodlePassword) }
    var studentAutoFill by remember { mutableStateOf(prefs.studentAutoFill) }
    var studentAutoLogin by remember { mutableStateOf(prefs.studentAutoLogin) }
    var moodleAutoFill by remember { mutableStateOf(prefs.moodleAutoFill) }
    var moodleAutoFillPass by remember { mutableStateOf(prefs.moodleAutoFillPassword) }
    var moodleAutoLogin by remember { mutableStateOf(prefs.moodleAutoLogin) }
    var autoFixCookie by remember { mutableStateOf(prefs.autoFixCookieErrors) }

    val primary = themeState.primaryColor

    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(16.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        item {
            Text("設定", style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold)
        }

        item {
            SettingsCard("學生資訊系統") {
                OutlinedTextField(value = studentUser, onValueChange = { studentUser = it }, label = { Text("學號") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                OutlinedTextField(value = studentPass, onValueChange = { studentPass = it }, label = { Text("密碼") }, singleLine = true, visualTransformation = PasswordVisualTransformation(), modifier = Modifier.fillMaxWidth())
                ToggleRow("自動填入帳密", studentAutoFill) { studentAutoFill = it }
                ToggleRow("啟動時自動登入", studentAutoLogin) { studentAutoLogin = it }
            }
        }

        item {
            SettingsCard("Moodle 課程") {
                ToggleRow("使用學生系統相同帳密", useSame) { useSame = it }
                if (!useSame) {
                    OutlinedTextField(value = moodleUser, onValueChange = { moodleUser = it }, label = { Text("Moodle 帳號") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                    OutlinedTextField(value = moodlePass, onValueChange = { moodlePass = it }, label = { Text("Moodle 密碼") }, singleLine = true, visualTransformation = PasswordVisualTransformation(), modifier = Modifier.fillMaxWidth())
                }
                ToggleRow("自動填入學號", moodleAutoFill) { moodleAutoFill = it }
                ToggleRow("自動填入密碼", moodleAutoFillPass) { moodleAutoFillPass = it }
                ToggleRow("啟動時自動登入", moodleAutoLogin) { moodleAutoLogin = it }
            }
        }

        item {
            Button(
                onClick = {
                    prefs.studentUsername = studentUser.trim()
                    prefs.studentPassword = studentPass
                    prefs.useSameForMoodle = useSame
                    prefs.moodleUsername = moodleUser.trim()
                    prefs.moodlePassword = moodlePass
                    prefs.studentAutoFill = studentAutoFill
                    prefs.studentAutoLogin = studentAutoLogin
                    prefs.moodleAutoFill = moodleAutoFill
                    prefs.moodleAutoFillPassword = moodleAutoFillPass
                    prefs.moodleAutoLogin = moodleAutoLogin
                    prefs.autoFixCookieErrors = autoFixCookie
                    onSaved()
                },
                modifier = Modifier.fillMaxWidth().height(48.dp),
                shape = RoundedCornerShape(14.dp),
                colors = ButtonDefaults.buttonColors(containerColor = primary)
            ) {
                Text("儲存帳密並重新連線", fontWeight = FontWeight.Bold)
            }
        }

        item {
            SettingsCard("外觀與主題色（PostLedger 風格）") {
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    AppearanceMode.entries.forEach { mode ->
                        val selected = themeState.appearanceMode == mode
                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .clip(RoundedCornerShape(10.dp))
                                .background(if (selected) primary else MaterialTheme.colorScheme.surface)
                                .clickable { themeState.updateAppearance(mode) }
                                .padding(vertical = 8.dp),
                            contentAlignment = Alignment.Center
                        ) {
                            Text(mode.label, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = if (selected) Color.White else MaterialTheme.colorScheme.onSurface)
                        }
                    }
                }
                Spacer(Modifier.height(4.dp))
                ThemeState.presets.chunked(2).forEach { pair ->
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        pair.forEach { preset ->
                            val selected = themeState.primaryHex.equals(preset.hex, ignoreCase = true)
                            val c = parseHexColor(preset.hex)
                            Row(
                                modifier = Modifier
                                    .weight(1f)
                                    .clip(RoundedCornerShape(12.dp))
                                    .background(if (selected) c.copy(alpha = 0.14f) else MaterialTheme.colorScheme.surface)
                                    .border(if (selected) 1.5.dp else 0.dp, if (selected) c else Color.Transparent, RoundedCornerShape(12.dp))
                                    .clickable { themeState.selectPreset(preset) }
                                    .padding(10.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(8.dp)
                            ) {
                                Box(Modifier.size(22.dp).clip(CircleShape).background(c))
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(preset.name, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, maxLines = 1)
                                    Text(preset.subtitle, fontSize = 10.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                }
                                if (selected) Icon(Icons.Default.CheckCircle, contentDescription = null, tint = c, modifier = Modifier.size(16.dp))
                            }
                        }
                    }
                }
            }
        }

        item {
            SettingsCard("系統與維護") {
                ToggleRow("自動修復學生系統 Cookie 錯誤", autoFixCookie) {
                    autoFixCookie = it
                    prefs.autoFixCookieErrors = it
                }
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedButton(onClick = onClearCookies, modifier = Modifier.weight(1f)) { Text("清除 Cookie", fontSize = 12.sp) }
                    OutlinedButton(onClick = onClearCache, modifier = Modifier.weight(1f)) { Text("清除課表快取", fontSize = 12.sp) }
                }
                Text("版本：v${BuildConfig.VERSION_NAME} [build${BuildConfig.VERSION_CODE}] · Android", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
    }
}

@Composable
private fun SettingsCard(title: String, content: @Composable () -> Unit) {
    Card(
        shape = RoundedCornerShape(18.dp),
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.45f))
    ) {
        Column(modifier = Modifier.fillMaxWidth().padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Text(title, fontWeight = FontWeight.Bold, fontSize = 15.sp)
            content()
        }
    }
}

@Composable
private fun ToggleRow(label: String, checked: Boolean, onCheckedChange: (Boolean) -> Unit) {
    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
        Text(label, fontSize = 14.sp)
        Switch(checked = checked, onCheckedChange = onCheckedChange)
    }
}
