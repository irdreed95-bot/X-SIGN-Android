package com.xsign.android

import android.app.Activity
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.os.Bundle
import android.provider.Settings
import android.view.Gravity
import android.view.View
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast
import android.database.Cursor
import android.provider.OpenableColumns
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import java.util.concurrent.Executors

class MainActivity : Activity() {
    private val pickApk = 41
    private val saveApk = 42
    private var activeCode: String? = null
    private var pendingAppId: String? = null
    private var pendingTitle: String = "application"
    private lateinit var catalogContainer: LinearLayout
    private val io = Executors.newSingleThreadExecutor()
    private var isEntitled = false
    private lateinit var statusText: TextView
    private lateinit var codeInput: EditText
    private lateinit var downloadButton: Button
    private lateinit var selectedInfo: TextView

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.statusBarColor = Color.rgb(12, 16, 25)
        window.navigationBarColor = Color.rgb(12, 16, 25)
        buildScreen()
        fetchCatalog()
    }

    private fun buildScreen() {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(22), dp(28), dp(22), dp(24))
            setBackgroundColor(Color.rgb(12, 16, 25))
        }
        root.addView(label("XSIGN", 30f, Color.WHITE, true))
        root.addView(label("APK STORE & SIGNING", 11f, Color.rgb(135, 153, 180)))
        root.addView(divider())
        root.addView(label("تصفّح Xsign", 23f, Color.WHITE, true))
        root.addView(label("تصفّح التطبيقات متاح للجميع. تنزيل APK يتطلب كود اشتراك فعال.", 14f, Color.rgb(167, 180, 201)))
        root.addView(section("كتالوج التطبيقات"))
        catalogContainer = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        root.addView(catalogContainer)
        root.addView(section("تفعيل الاشتراك"))
        codeInput = EditText(this).apply {
            hint = "أدخل كود الاشتراك XS-XXXX-XXXX-XXXX-XXXX"
            textSize = 14f
            singleLine = true
            setTextColor(Color.WHITE)
            setHintTextColor(Color.rgb(125, 139, 160))
            setPadding(dp(12), dp(8), dp(12), dp(8))
            setBackgroundColor(Color.rgb(24, 31, 45))
        }
        root.addView(codeInput, LinearLayout.LayoutParams(-1, dp(52)))
        val activate = Button(this).apply {
            text = "تفعيل الكود"
            isAllCaps = false
            setOnClickListener { activateSubscription() }
        }
        root.addView(activate, LinearLayout.LayoutParams(-1, dp(50)).apply { topMargin = dp(10) })
        statusText = label("حالة الاشتراك: غير مفعّل", 13f, Color.rgb(238, 190, 105))
        root.addView(statusText)

        root.addView(section("التنزيل"))
        downloadButton = Button(this).apply {
            text = "اختر تطبيقاً من الكتالوج للتنزيل"
            isAllCaps = false
            isEnabled = false
            alpha = 0.55f
            setOnClickListener {
                if (!isEntitled) {
                    Toast.makeText(this@MainActivity, "فعّل اشتراكك أولاً", Toast.LENGTH_SHORT).show()
                } else {
                    Toast.makeText(this@MainActivity, "اختر زر تنزيل بجانب التطبيق", Toast.LENGTH_SHORT).show()
                }
            }
        }
        root.addView(downloadButton, LinearLayout.LayoutParams(-1, dp(54)))
        selectedInfo = label("لا يوجد ملف محدد", 13f, Color.rgb(167, 180, 201))
        root.addView(selectedInfo)
        root.addView(section("ملاحظة"))
        root.addView(label("الكتالوج العام منفصل، وملفات APK محفوظة في تخزين خاص ولا تُرسل إلا بعد تحقق الخادم من الاشتراك.", 13f, Color.rgb(167, 180, 201)))
        val spacer = View(this)
        root.addView(spacer, LinearLayout.LayoutParams(1, 0, 1f))
        root.addView(label("Xsign • Android", 12f, Color.rgb(105, 121, 146)).apply { gravity = Gravity.CENTER })
        setContentView(root)
    }

    private fun activateSubscription() {
        val code = codeInput.text.toString().trim().uppercase()
        if (code.isBlank()) {
            statusText.text = "أدخل كود الاشتراك أولاً"
            return
        }
        val base = BuildConfig.SUBSCRIPTION_API_BASE_URL.trim().trimEnd('/')
        if (base.isBlank() || !base.startsWith("https://")) {
            statusText.text = "خدمة التفعيل غير منشورة أو عنوان HTTPS غير مضبوط بعد."
            return
        }
        statusText.text = "جارٍ التحقق من الكود..."
        io.execute {
            try {
                val deviceId = deviceFingerprint()
                val response = postJson("$base/v1/activate", JSONObject().put("code", code).put("deviceId", deviceId))
                val ok = response.optBoolean("active", false)
                val expiry = response.optLong("expiresAt", 0L)
                runOnUiThread {
                    isEntitled = ok && expiry > System.currentTimeMillis() / 1000L
                    activeCode = if (isEntitled) code else null
                    downloadButton.isEnabled = isEntitled
                    downloadButton.alpha = if (isEntitled) 1f else 0.55f
                    statusText.text = if (isEntitled) {
                        val date = java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.US).format(java.util.Date(expiry * 1000L))
                        "الاشتراك فعّال • " + response.optString("plan") + " • ينتهي " + date
                    } else "الكود غير صالح أو منتهي أو مستخدم على جهاز آخر."
                    fetchCatalog()
                }
            } catch (e: Exception) {
                runOnUiThread { statusText.text = "تعذّر الاتصال بخدمة التفعيل. تحقق من نشر الخادم." }
            }
        }
    }

    private fun fetchCatalog() {
        val base = BuildConfig.SUBSCRIPTION_API_BASE_URL.trim().trimEnd('/')
        if (base.isBlank() || !base.startsWith("https://")) {
            catalogContainer.removeAllViews()
            catalogContainer.addView(label("بانتظار إعداد خدمة الكتالوج ونشرها.", 13f, Color.rgb(167, 180, 201)))
            return
        }
        io.execute {
            try {
                val response = getJson("$base/v1/catalog")
                val apps = response.optJSONArray("apps") ?: org.json.JSONArray()
                runOnUiThread {
                    catalogContainer.removeAllViews()
                    if (apps.length() == 0) {
                        catalogContainer.addView(label("لا توجد تطبيقات منشورة حالياً.", 13f, Color.rgb(167, 180, 201)))
                    }
                    for (i in 0 until apps.length()) {
                        val app = apps.getJSONObject(i)
                        val appId = app.optString("app_id")
                        val title = app.optString("title", appId)
                        val description = app.optString("description")
                        val item = LinearLayout(this).apply {
                            orientation = LinearLayout.VERTICAL
                            setPadding(dp(13), dp(10), dp(13), dp(10))
                            setBackgroundColor(Color.rgb(24, 31, 45))
                        }
                        item.addView(label(title, 16f, Color.WHITE, true))
                        if (description.isNotBlank()) item.addView(label(description, 12f, Color.rgb(167, 180, 201)))
                        item.addView(label("الإصدار: " + app.optString("version", "—"), 11f, Color.rgb(135, 153, 180)))
                        val download = Button(this).apply {
                            text = "تنزيل APK"
                            isAllCaps = false
                            setOnClickListener {
                                if (activeCode.isNullOrBlank()) {
                                    Toast.makeText(this@MainActivity, "أدخل كود الاشتراك وفعّله أولاً", Toast.LENGTH_SHORT).show()
                                } else startSaveApk(appId, title)
                            }
                        }
                        item.addView(download)
                        catalogContainer.addView(item, LinearLayout.LayoutParams(-1, -2).apply { bottomMargin = dp(9) })
                    }
                }
            } catch (e: Exception) {
                runOnUiThread {
                    catalogContainer.removeAllViews()
                    catalogContainer.addView(label("تعذّر تحميل الكتالوج. تأكد من نشر الخدمة وإعداد عنوانها.", 13f, Color.rgb(238, 190, 105)))
                }
            }
        }
    }

    private fun startSaveApk(appId: String, title: String) {
        pendingAppId = appId
        pendingTitle = title.replace(Regex("[^A-Za-z0-9._-]"), "_").take(50).ifBlank { "application" }
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "application/vnd.android.package-archive"
            putExtra(Intent.EXTRA_TITLE, pendingTitle + ".apk")
        }
        startActivityForResult(intent, saveApk)
    }

    private fun getJson(endpoint: String): JSONObject {
        val connection = URL(endpoint).openConnection() as HttpURLConnection
        try {
            connection.connectTimeout = 12000
            connection.readTimeout = 12000
            connection.setRequestProperty("Accept", "application/json")
            val code = connection.responseCode
            val stream = if (code in 200..299) connection.inputStream else connection.errorStream
            val text = stream.bufferedReader().use { it.readText() }
            if (code !in 200..299) throw IllegalStateException("Catalog unavailable")
            return JSONObject(text)
        } finally { connection.disconnect() }
    }

    private fun downloadApp(appId: String, destination: Uri) {
        val base = BuildConfig.SUBSCRIPTION_API_BASE_URL.trim().trimEnd('/')
        val code = activeCode ?: return
        io.execute {
            var connection: HttpURLConnection? = null
            try {
                val device = deviceFingerprint()
                val status = postJson("$base/v1/status", JSONObject().put("code", code).put("deviceId", device))
                if (!status.optBoolean("active", false)) throw IllegalStateException("Subscription inactive")
                connection = URL("$base/v1/download").openConnection() as HttpURLConnection
                connection.requestMethod = "POST"
                connection.connectTimeout = 15000
                connection.readTimeout = 60000
                connection.doOutput = true
                connection.setRequestProperty("Content-Type", "application/json; charset=utf-8")
                connection.outputStream.use {
                    it.write(JSONObject().put("code", code).put("deviceId", device).put("appId", appId).toString().toByteArray(Charsets.UTF_8))
                }
                if (connection.responseCode !in 200..299) throw IllegalStateException("Download denied")
                val output = contentResolver.openOutputStream(destination) ?: throw IllegalStateException("Cannot write file")
                connection.inputStream.use { input -> output.use { input.copyTo(it) } }
                runOnUiThread { Toast.makeText(this, "اكتمل تنزيل ملف APK", Toast.LENGTH_LONG).show() }
            } catch (e: Exception) {
                runOnUiThread { Toast.makeText(this, "فشل التنزيل: تحقق من الاشتراك أو إعداد الملف على الخادم", Toast.LENGTH_LONG).show() }
            } finally { connection?.disconnect() }
        }
    }

    private fun postJson(endpoint: String, payload: JSONObject): JSONObject {
        val connection = URL(endpoint).openConnection() as HttpURLConnection
        try {
            connection.requestMethod = "POST"
            connection.connectTimeout = 12000
            connection.readTimeout = 12000
            connection.doOutput = true
            connection.setRequestProperty("Content-Type", "application/json; charset=utf-8")
            connection.setRequestProperty("Accept", "application/json")
            connection.outputStream.use { it.write(payload.toString().toByteArray(Charsets.UTF_8)) }
            val responseCode = connection.responseCode
            val stream = if (responseCode in 200..299) connection.inputStream else connection.errorStream
            val body = stream.bufferedReader().use { it.readText() }
            val result = JSONObject(body)
            if (responseCode !in 200..299) throw IllegalStateException("Subscription rejected")
            return result
        } finally { connection.disconnect() }
    }

    private fun deviceFingerprint(): String {
        val androidId = Settings.Secure.getString(contentResolver, Settings.Secure.ANDROID_ID) ?: "unknown"
        val bytes = MessageDigest.getInstance("SHA-256").digest(("xsign-android:" + androidId).toByteArray())
        return bytes.joinToString("") { "%02x".format(it) }
    }

    private fun divider(): View = View(this).apply {
        setBackgroundColor(Color.rgb(39, 49, 66))
        layoutParams = LinearLayout.LayoutParams(-1, dp(1)).apply { topMargin = dp(22); bottomMargin = dp(20) }
    }

    private fun section(text: String): TextView = label(text, 12f, Color.rgb(111, 151, 220), true).apply {
        setPadding(0, dp(20), 0, dp(9))
    }

    private fun label(text: String, size: Float, color: Int, bold: Boolean = false): TextView =
        TextView(this).apply {
            this.text = text
            textSize = size
            setTextColor(color)
            if (bold) typeface = android.graphics.Typeface.DEFAULT_BOLD
            setPadding(0, dp(5), 0, dp(5))
        }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()

    @Deprecated("Deprecated in Android")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == saveApk && resultCode == RESULT_OK) {
            val uri: Uri = data?.data ?: return
            val appId = pendingAppId ?: return
            selectedInfo.text = "جارٍ تنزيل: " + pendingTitle
            downloadApp(appId, uri)
        } else if (requestCode == pickApk && resultCode == RESULT_OK) {
            val uri: Uri = data?.data ?: return
            selectedInfo.text = "تم اختيار: " + (queryName(uri) ?: "APK")
        }
    }

    private fun queryName(uri: Uri): String? {
        var cursor: Cursor? = null
        return try {
            cursor = contentResolver.query(uri, null, null, null, null)
            if (cursor != null && cursor.moveToFirst()) {
                val index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (index >= 0) cursor.getString(index) else null
            } else null
        } finally { cursor?.close() }
    }

    override fun onDestroy() {
        io.shutdown()
        super.onDestroy()
    }
}
