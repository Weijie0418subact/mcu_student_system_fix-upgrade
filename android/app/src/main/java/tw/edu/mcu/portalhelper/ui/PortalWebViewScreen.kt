package tw.edu.mcu.portalhelper.ui

import android.annotation.SuppressLint
import android.graphics.Bitmap
import android.webkit.CookieManager
import android.webkit.JsResult
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.ArrowForward
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.Key
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import org.json.JSONObject
import tw.edu.mcu.portalhelper.data.AppPreferences
import tw.edu.mcu.portalhelper.data.PortalScripts
import tw.edu.mcu.portalhelper.model.PortalKind

@SuppressLint("SetJavaScriptEnabled")
@Composable
fun PortalWebViewScreen(
    kind: PortalKind,
    prefs: AppPreferences,
    primaryColor: Color,
    webViewHolder: (WebView) -> Unit,
    onStatusChanged: (String) -> Unit,
    onAuthenticated: () -> Unit,
    onMessage: (String) -> Unit
) {
    var title by remember { mutableStateOf(kind.title) }
    var progress by remember { mutableIntStateOf(100) }
    var canGoBack by remember { mutableStateOf(false) }
    var canGoForward by remember { mutableStateOf(false) }
    var webViewRef by remember { mutableStateOf<WebView?>(null) }
    var didSubmitLogin by remember { mutableStateOf(false) }
    var didNotifyAuth by remember { mutableStateOf(false) }

    fun runAutoLogin(view: WebView, force: Boolean = false) {
        val url = view.url ?: return
        val host = runCatching { java.net.URI(url).host?.lowercase() ?: "" }.getOrDefault("")
        val isTrusted = when (kind) {
            PortalKind.STUDENT -> host != "moodle.mcu.edu.tw" && (host == "mcu.edu.tw" || host.endsWith(".mcu.edu.tw"))
            PortalKind.MOODLE -> host == "moodle.mcu.edu.tw"
        }
        if (!isTrusted) return

        val script = if (kind == PortalKind.MOODLE) {
            val u = if (prefs.useSameForMoodle) prefs.studentUsername else prefs.moodleUsername
            val p = if (prefs.useSameForMoodle) prefs.studentPassword else prefs.moodlePassword
            PortalScripts.buildMoodleLoginScript(
                username = u,
                password = p,
                autoFill = force || prefs.moodleAutoFill,
                autoFillPassword = force || prefs.moodleAutoFillPassword,
                autoLogin = force || prefs.moodleAutoLogin,
                didSubmit = if (force) false else didSubmitLogin
            )
        } else {
            PortalScripts.buildStudentLoginScript(
                username = prefs.studentUsername,
                password = prefs.studentPassword,
                autoFill = force || prefs.studentAutoFill,
                autoLogin = force || prefs.studentAutoLogin,
                didSubmit = if (force) false else didSubmitLogin
            )
        }

        view.evaluateJavascript(script) { raw ->
            val decoded = runCatching {
                val unwrapped = JSONObject("{\"v\":$raw}").getString("v")
                JSONObject(unwrapped)
            }.getOrNull() ?: return@evaluateJavascript

            when (decoded.optString("status")) {
                "loggedIn" -> {
                    didSubmitLogin = false
                    onStatusChanged("已登入")
                    if (!didNotifyAuth) {
                        didNotifyAuth = true
                        onAuthenticated()
                    }
                }
                "submitted" -> {
                    didSubmitLogin = true
                    onStatusChanged("正在登入…")
                }
                "filled" -> onStatusChanged("帳密已填入")
                "usernameFilled" -> onStatusChanged("已填入學號")
                "missingCredentials" -> onStatusChanged("尚未設定帳密")
                "invalidCredentials" -> {
                    didSubmitLogin = false
                    onStatusChanged("登入失敗")
                    onMessage("${kind.shortTitle}登入失敗：${decoded.optString("message")}")
                }
            }
        }
    }

    Column(modifier = Modifier.fillMaxSize()) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .background(MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.65f))
                .padding(horizontal = 4.dp, vertical = 2.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(2.dp)
        ) {
            IconButton(onClick = { webViewRef?.goBack() }, enabled = canGoBack) {
                Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "上一頁", tint = if (canGoBack) primaryColor else Color.Gray)
            }
            IconButton(onClick = { webViewRef?.goForward() }, enabled = canGoForward) {
                Icon(Icons.AutoMirrored.Filled.ArrowForward, contentDescription = "下一頁", tint = if (canGoForward) primaryColor else Color.Gray)
            }
            IconButton(onClick = { webViewRef?.loadUrl(kind.homeUrl) }) {
                Icon(Icons.Default.Home, contentDescription = "首頁", tint = primaryColor)
            }
            Text(
                title,
                modifier = Modifier.weight(1f).padding(horizontal = 4.dp),
                fontSize = 13.sp,
                fontWeight = FontWeight.SemiBold,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
            IconButton(onClick = { webViewRef?.let { runAutoLogin(it, force = true) } }) {
                Icon(Icons.Default.Key, contentDescription = "自動登入", tint = primaryColor)
            }
            IconButton(onClick = {
                didSubmitLogin = false
                webViewRef?.reload()
            }) {
                Icon(Icons.Default.Refresh, contentDescription = "重新整理", tint = primaryColor)
            }
        }

        if (progress in 1..99) {
            LinearProgressIndicator(progress = { progress / 100f }, modifier = Modifier.fillMaxWidth(), color = primaryColor)
        } else {
            HorizontalDivider()
        }

        AndroidView(
            modifier = Modifier.fillMaxSize(),
            factory = { context ->
                WebView(context).apply {
                    settings.javaScriptEnabled = true
                    settings.domStorageEnabled = true
                    settings.useWideViewPort = true
                    settings.loadWithOverviewMode = true
                    settings.builtInZoomControls = true
                    settings.displayZoomControls = false
                    CookieManager.getInstance().setAcceptCookie(true)
                    CookieManager.getInstance().setAcceptThirdPartyCookies(this, true)

                    webChromeClient = object : WebChromeClient() {
                        override fun onProgressChanged(view: WebView?, newProgress: Int) {
                            progress = newProgress
                        }

                        override fun onReceivedTitle(view: WebView?, newTitle: String?) {
                            if (!newTitle.isNullOrBlank()) title = newTitle
                        }

                        override fun onJsAlert(view: WebView?, url: String?, message: String?, result: JsResult?): Boolean {
                            if (!message.isNullOrBlank()) onMessage(message)
                            result?.confirm()
                            return true
                        }
                    }

                    webViewClient = object : WebViewClient() {
                        override fun shouldOverrideUrlLoading(view: WebView?, request: WebResourceRequest?): Boolean {
                            val target = request?.url?.toString() ?: return false
                            if (kind == PortalKind.STUDENT && prefs.autoFixCookieErrors && target.contains("Error_Msg.asp", ignoreCase = true)) {
                                CookieManager.getInstance().removeAllCookies(null)
                                CookieManager.getInstance().flush()
                                didSubmitLogin = false
                                didNotifyAuth = false
                                onMessage("偵測到 Error_Msg.asp，已清除 Cookie 並重新連線。")
                                view?.loadUrl(kind.homeUrl)
                                return true
                            }
                            return false
                        }

                        override fun onPageStarted(view: WebView?, url: String?, favicon: Bitmap?) {
                            canGoBack = view?.canGoBack() == true
                            canGoForward = view?.canGoForward() == true
                        }

                        override fun onPageFinished(view: WebView?, url: String?) {
                            val wv = view ?: return
                            canGoBack = wv.canGoBack()
                            canGoForward = wv.canGoForward()
                            if (kind == PortalKind.STUDENT) {
                                wv.evaluateJavascript(PortalScripts.MOBILE_STUDENT_THEME_SCRIPT, null)
                            }
                            runAutoLogin(wv, force = false)
                        }
                    }

                    webViewRef = this
                    webViewHolder(this)
                    loadUrl(kind.homeUrl)
                }
            }
        )
    }
}
