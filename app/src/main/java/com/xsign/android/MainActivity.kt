package com.xsign.android

import android.app.Activity
import android.content.Intent
import android.graphics.Color
import android.graphics.BitmapFactory
import android.graphics.Typeface
import android.net.Uri
import android.os.Bundle
import android.provider.Settings
import android.text.Editable
import android.text.TextWatcher
import android.view.Gravity
import android.view.View
import android.widget.Button
import android.widget.EditText
import android.widget.HorizontalScrollView
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.Executors
import java.io.File
import java.io.FileOutputStream

class MainActivity : Activity() {
    private enum class Tab(val title: String) {
        TODAY("اليوم"), GAMES("الألعاب"), APPS("التطبيقات"), SIGN("التوقيع"),
        SEARCH("بحث"), SETTINGS("الإعدادات"), CERTS("الشهادات")
    }

    private data class StoreApp(
        val name: String,
        val bundleId: String,
        val developer: String,
        val subtitle: String,
        val category: String,
        val description: String,
        val version: String,
        val iconUrl: String,
        val downloadUrl: String,
        val sourceName: String,
        val raw: JSONObject
    )

    private val io = Executors.newSingleThreadExecutor()
    private val defaultSourceUrls = listOf(
        "https://raw.githubusercontent.com/irdreed95-bot/X-SIGN-Android/main/public/sources/ipasoon.json",
        "https://raw.githubusercontent.com/irdreed95-bot/X-SIGN-Android/main/app-repo.json"
    )
    private fun sourceUrls(): List<String> {
        val saved = getSharedPreferences("xsign", MODE_PRIVATE).getStringSet("sources", emptySet()).orEmpty()
        return (defaultSourceUrls + saved).distinct()
    }
    private var allApps: List<StoreApp> = emptyList()
    private var selectedTab = Tab.TODAY
    private var activeCode: String? = null
    private var activeExpiry = 0L
    private lateinit var page: LinearLayout
    private lateinit var bottomNav: LinearLayout
    private lateinit var searchInput: EditText
    private lateinit var subscriptionStatus: TextView
    private lateinit var codeInput: EditText
    private var searchQuery = ""
    private val apkLibraryDir: File by lazy { File(filesDir, "apk-library").apply { mkdirs() } }
    private val apkPickerRequest = 7001

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.statusBarColor = Color.rgb(11, 15, 24)
        window.navigationBarColor = Color.rgb(11, 15, 24)
        renderShell()
        loadCatalogues()
    }

    private fun renderShell() {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(bg)
            layoutDirection = View.LAYOUT_DIRECTION_RTL
        }

        val header = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(22), dp(18), dp(22), dp(12))
            setBackgroundColor(bg)
        }
        val brandRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            layoutDirection = View.LAYOUT_DIRECTION_RTL
        }
        val brand = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.RIGHT
        }
        brand.addView(text("XSIGN", 32f, Color.WHITE, false).apply {
            typeface = Typeface.create("sans-serif-light", Typeface.NORMAL)
            gravity = Gravity.RIGHT
            letterSpacing = 0.02f
        })
        brand.addView(text("APP STORE   •   SIGNING", 11f, muted).apply {
            gravity = Gravity.RIGHT
            letterSpacing = 0.04f
        })
        brandRow.addView(brand, LinearLayout.LayoutParams(0, -2, 1f))
        val settings = TextView(this).apply {
            text = "⚙"
            textSize = 25f
            gravity = Gravity.CENTER
            setTextColor(muted)
            setOnClickListener { selectedTab = Tab.SETTINGS; renderPage() }
        }
        brandRow.addView(settings, LinearLayout.LayoutParams(dp(42), dp(48)))
        header.addView(brandRow)

        val actions = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            setPadding(0, dp(12), 0, dp(2))
        }
        val refresh = Button(this).apply {
            text = "تحديث المصادر"
            isAllCaps = false
            textSize = 15f
            setTextColor(Color.rgb(20, 23, 29))
            setBackgroundColor(0xFFD9DADA.toInt())
            setOnClickListener { loadCatalogues() }
        }
        actions.addView(refresh, LinearLayout.LayoutParams(-1, dp(48)))
        header.addView(actions)
        root.addView(header)

        val divider = View(this).apply { setBackgroundColor(line) }
        root.addView(divider, LinearLayout.LayoutParams(-1, dp(1)))

        val scroller = ScrollView(this).apply {
            isFillViewport = true
            clipToPadding = false
        }
        page = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(20), dp(20), dp(20), dp(24))
            layoutDirection = View.LAYOUT_DIRECTION_RTL
        }
        scroller.addView(page)
        root.addView(scroller, LinearLayout.LayoutParams(-1, 0, 1f))

        bottomNav = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            layoutDirection = View.LAYOUT_DIRECTION_LTR
            setBackgroundColor(surface)
            setPadding(dp(4), dp(5), dp(4), dp(5))
        }
        root.addView(bottomNav, LinearLayout.LayoutParams(-1, dp(62)))
        setContentView(root)
        renderBottomNav()
        renderPage()
    }

    private fun renderBottomNav() {
        if (!::bottomNav.isInitialized) return
        bottomNav.removeAllViews()
        val primaryTabs = listOf(Tab.TODAY, Tab.GAMES, Tab.APPS, Tab.SIGN, Tab.SEARCH)
        primaryTabs.forEach { tab ->
            val item = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                gravity = Gravity.CENTER
                setPadding(dp(2), dp(4), dp(2), dp(3))
                setBackgroundColor(if (selectedTab == tab) 0xFF263A5B.toInt() else surface)
                setOnClickListener { selectedTab = tab; renderPage() }
            }
            val symbol = when (tab) {
                Tab.TODAY -> "⌂"
                Tab.GAMES -> "◇"
                Tab.APPS -> "▦"
                Tab.SIGN -> "✎"
                Tab.SEARCH -> "⌕"
                else -> ""
            }
            item.addView(TextView(this).apply {
                text = symbol
                textSize = 19f
                gravity = Gravity.CENTER
                setTextColor(if (selectedTab == tab) accent else muted)
            })
            item.addView(TextView(this).apply {
                text = tab.title
                textSize = 10f
                gravity = Gravity.CENTER
                setTextColor(if (selectedTab == tab) Color.WHITE else muted)
                maxLines = 1
            })
            bottomNav.addView(item, LinearLayout.LayoutParams(0, -1, 1f).apply {
                marginStart = dp(2)
                marginEnd = dp(2)
            })
        }
    }
    private fun renderPage() {
        renderBottomNav()
        page.removeAllViews()
        when (selectedTab) {
            Tab.TODAY -> renderToday()
            Tab.GAMES -> renderApps(allApps.filter { it.category.contains("game", true) || it.category.contains("لعبة") || it.category.contains("ألعاب") })
            Tab.APPS -> renderApps(allApps)
            Tab.SEARCH -> renderSearch()
            Tab.SIGN -> renderSigning()
            Tab.CERTS -> renderCertificates()
            Tab.SETTINGS -> renderSettings()
        }
    }

    private fun renderToday() {
        page.addView(text("اكتشف Xsign", 25f, Color.WHITE, true))
        page.addView(text("تطبيقاتك ومصادرك المفضلة في مكان واحد.", 14f, muted))
        page.addView(section("مختارات من الكتالوج"))
        if (allApps.isEmpty()) {
            page.addView(text("جارٍ تحميل التطبيقات من المصادر الأصلية…", 14f, muted))
        } else {
            renderAppCards(allApps.take(8))
        }
        page.addView(section("أقسام Xsign"))
        Tab.values().filter { it != Tab.TODAY }.forEach { tab ->
            val row = card()
            row.addView(text(tab.title, 16f, Color.WHITE, true))
            row.addView(text(when (tab) {
                Tab.GAMES -> "تصفح الألعاب المتاحة في المصادر"
                Tab.APPS -> "قائمة التطبيقات وإصداراتها"
                Tab.SIGN -> "أدوات التوقيع وإدارة الملفات"
                Tab.SEARCH -> "ابحث بالاسم أو المطور أو الوصف"
                Tab.SETTINGS -> "الاشتراك ومعلومات التطبيق"
                Tab.CERTS -> "معلومات الشهادات"
                else -> ""
            }, 12f, muted))
            row.setOnClickListener { selectedTab = tab; renderPage() }
            page.addView(row)
        }
    }

    private fun renderApps(apps: List<StoreApp>) {
        page.addView(text(if (selectedTab == Tab.GAMES) "الألعاب" else "التطبيقات", 24f, Color.WHITE, true))
        page.addView(text("${apps.size} تطبيق في المصادر المحمّلة", 12f, muted))
        if (apps.isEmpty()) {
            page.addView(text(if (allApps.isEmpty()) "جارٍ تحميل الكتالوج…" else "ماكو عناصر بهذا القسم حالياً.", 14f, muted))
        } else renderAppCards(apps)
    }

    private fun renderSearch() {
        page.addView(text("بحث", 24f, Color.WHITE, true))
        searchInput = EditText(this).apply {
            hint = "ابحث عن تطبيق أو مطور…"
            textSize = 15f
            setSingleLine(true)
            setTextColor(Color.WHITE)
            setHintTextColor(muted)
            setPadding(dp(14), dp(8), dp(14), dp(8))
            setBackgroundColor(surface)
            setText(searchQuery)
            addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
                override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {
                    searchQuery = s?.toString().orEmpty()
                    showSearchResults()
                }
                override fun afterTextChanged(s: Editable?) {}
            })
        }
        page.addView(searchInput, LinearLayout.LayoutParams(-1, dp(52)))
        val results = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; tag = "search_results" }
        page.addView(results)
        showSearchResults()
    }

    private fun showSearchResults() {
        val results = page.findViewWithTag<LinearLayout>("search_results") ?: return
        results.removeAllViews()
        val q = searchQuery.trim()
        val found = if (q.isBlank()) emptyList() else allApps.filter {
            it.name.contains(q, true) || it.developer.contains(q, true) ||
                it.subtitle.contains(q, true) || it.description.contains(q, true)
        }.take(80)
        if (q.isNotBlank()) {
            results.addView(text("النتائج: ${found.size}", 12f, muted))
            renderAppCards(found, results)
        }
    }

    private fun renderAppCards(apps: List<StoreApp>, target: LinearLayout = page) {
        apps.forEach { app ->
            val item = card().apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER_VERTICAL
                setPadding(dp(12), dp(12), dp(12), dp(12))
                isClickable = true
                isFocusable = true
                setOnClickListener { showAppDetails(app) }
            }
            val icon = ImageView(this).apply {
                setBackgroundColor(0xFF0B0F18.toInt())
                scaleType = ImageView.ScaleType.CENTER_CROP
                contentDescription = app.name
            }
            item.addView(icon, LinearLayout.LayoutParams(dp(64), dp(64)).apply { marginEnd = dp(13) })
            val details = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                gravity = Gravity.CENTER_VERTICAL
                layoutDirection = View.LAYOUT_DIRECTION_RTL
            }
            details.addView(text(app.name, 17f, Color.WHITE, true))
            val subtitle = app.subtitle.ifBlank { app.developer }
            if (subtitle.isNotBlank()) details.addView(text(subtitle, 13f, muted))
            val meta = listOf(app.developer, app.version).filter { it.isNotBlank() }.distinct().joinToString("  •  ")
            if (meta.isNotBlank()) details.addView(text(meta, 11f, soft))
            if (app.description.isNotBlank()) {
                details.addView(text(app.description, 12f, muted).apply { maxLines = 2; ellipsize = android.text.TextUtils.TruncateAt.END })
            }
            item.addView(details, LinearLayout.LayoutParams(0, -2, 1f))
            loadIcon(app.iconUrl, icon)
            target.addView(item)
        }
    }

    private fun showAppDetails(app: StoreApp) {
        page.removeAllViews()
        val back = Button(this).apply { text = "رجوع"; isAllCaps = false; setOnClickListener { renderPage() } }
        page.addView(back)
        page.addView(text(app.name, 25f, Color.WHITE, true))
        page.addView(text(app.subtitle, 14f, muted))
        page.addView(text("المطور: ${app.developer}", 13f, soft))
        page.addView(text("معرّف التطبيق: ${app.bundleId}", 11f, muted))
        page.addView(text("الإصدار الحالي: ${app.version}", 13f, soft))
        val releaseNotes = app.raw.optString("versionDescription")
        if (releaseNotes.isNotBlank()) {
            page.addView(section("ما الجديد"))
            page.addView(text(releaseNotes, 13f, Color.WHITE))
        }
        page.addView(section("حول التطبيق"))
        page.addView(text(app.description.ifBlank { "لا يوجد وصف إضافي لهذا التطبيق." }, 14f, Color.WHITE))
        val screenshotObject = app.raw.optJSONObject("screenshots")
        val screenshots = app.raw.optJSONArray("screenshotURLs")
            ?: app.raw.optJSONArray("screenshots")
            ?: screenshotObject?.optJSONArray("iphone")
            ?: screenshotObject?.optJSONArray("iPhone")
        if (screenshots != null && screenshots.length() > 0) {
            page.addView(section("لقطات الشاشة"))
            val strip = HorizontalScrollView(this).apply { isHorizontalScrollBarEnabled = false }
            val images = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
            for (i in 0 until screenshots.length()) {
                val entry = screenshots.opt(i)
                val imageUrl = if (entry is JSONObject) entry.optString("url") else entry?.toString().orEmpty()
                if (!imageUrl.startsWith("https://")) continue
                val preview = ImageView(this).apply {
                    setBackgroundColor(surface)
                    scaleType = ImageView.ScaleType.CENTER_CROP
                }
                images.addView(preview, LinearLayout.LayoutParams(dp(150), dp(270)).apply { marginEnd = dp(10) })
                loadIcon(imageUrl, preview)
            }
            if (images.childCount > 0) {
                strip.addView(images)
                page.addView(strip, LinearLayout.LayoutParams(-1, dp(280)))
            }
        }
        page.addView(section("معلومات التطبيق"))
        if (app.category.isNotBlank()) page.addView(text("التصنيف: ${app.category}", 12f, soft))
        val size = app.raw.optLong("size", 0L)
        if (size > 0L) page.addView(text("الحجم: ${android.text.format.Formatter.formatFileSize(this, size)}", 12f, soft))
        if (app.sourceName.isNotBlank()) page.addView(text("المصدر: ${app.sourceName}", 12f, soft))
        page.addView(section("الإصدارات"))
        val versions = app.raw.optJSONArray("versions")
        if (versions == null || versions.length() == 0) {
            page.addView(text("لا توجد معلومات إصدارات إضافية في المصدر.", 13f, muted))
        } else {
            for (i in 0 until versions.length()) {
                val v = versions.optJSONObject(i) ?: continue
                page.addView(text("الإصدار ${v.optString("version", "—")}  •  ${v.optString("date", "")}", 13f, soft))
            }
        }
        page.addView(section("التنزيل والتوافق"))
        page.addView(text("هذا سجل تطبيق iPhone بصيغة IPA. يمكن تصفحه من Android، لكن Android لا يستطيع تثبيت ملفات IPA. يلزم ملف APK مستقل حتى يعمل التطبيق على Android.", 13f, Color.rgb(238, 190, 105)))
        val note = Button(this).apply {
            text = "فهمت"
            isAllCaps = false
            setOnClickListener { renderPage() }
        }
        page.addView(note)
    }

    private fun renderSigning() {
        page.addView(text("التوقيع والمكتبة", 24f, Color.WHITE, true))
        page.addView(text("إدارة ملفات APK المحفوظة على هذا الجهاز.", 14f, muted))
        page.addView(section("استيراد ملف"))
        page.addView(text("اختر ملف APK من جهازك لإضافته إلى مكتبة Xsign. يتم حفظ نسخة داخل مساحة التطبيق الخاصة.", 13f, muted))
        val import = Button(this).apply {
            text = "استيراد APK"
            isAllCaps = false
            setOnClickListener {
                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "*/*"
                    putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("application/vnd.android.package-archive", "application/octet-stream"))
                }
                startActivityForResult(intent, apkPickerRequest)
            }
        }
        page.addView(import, LinearLayout.LayoutParams(-1, dp(48)))
        page.addView(section("ملفاتي"))
        val files = apkLibraryDir.listFiles()?.filter { it.isFile && it.extension.equals("apk", true) }?.sortedByDescending { it.lastModified() }.orEmpty()
        if (files.isEmpty()) {
            page.addView(text("المكتبة فارغة حالياً. استورد ملف APK حتى يظهر هنا.", 13f, muted))
        } else {
            page.addView(text("${files.size} ملف APK محفوظ", 12f, muted))
            files.forEach { file -> renderApkFile(file) }
        }
        page.addView(section("محرك التوقيع"))
        page.addView(text("نقل محرك توقيع IPA وشهادات Apple يحتاج تكييفاً مستقلاً مع Android وبيئة NDK. هذا القسم لا يدّعي توقيع ملفات IPA أو تحويلها إلى APK.", 13f, Color.rgb(238, 190, 105)))
    }

    private fun renderApkFile(file: File) {
        val item = card()
        val info = packageManager.getPackageArchiveInfo(file.absolutePath, 0)
        val appInfo = info?.applicationInfo
        val title = if (appInfo != null) appInfo.loadLabel(packageManager).toString() else file.nameWithoutExtension
        val packageId = info?.packageName.orEmpty()
        val version = if (info != null) {
            if (android.os.Build.VERSION.SDK_INT >= 28) info.longVersionCode.toString() else @Suppress("DEPRECATION") info.versionCode.toString()
        } else "غير معروف"
        item.addView(text(title, 16f, Color.WHITE, true))
        item.addView(text(if (packageId.isBlank()) "تعذّر قراءة بيانات الحزمة" else packageId, 11f, muted))
        item.addView(text("الإصدار: $version  •  الحجم: ${file.length() / 1024} KB", 12f, soft))
        val actions = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        val details = Button(this).apply {
            text = "تفاصيل"
            isAllCaps = false
            setOnClickListener {
                android.app.AlertDialog.Builder(this@MainActivity)
                    .setTitle(title)
                    .setMessage("اسم الملف: ${file.name}\nمعرّف الحزمة: ${packageId.ifBlank { "غير معروف" }}\nالإصدار: $version\nالمسار: مكتبة Xsign المحلية")
                    .setPositiveButton("حسناً", null).show()
            }
        }
        val remove = Button(this).apply {
            text = "حذف"
            isAllCaps = false
            setOnClickListener {
                android.app.AlertDialog.Builder(this@MainActivity)
                    .setTitle("حذف الملف")
                    .setMessage("هل تريد حذف ${file.name} من مكتبة Xsign؟")
                    .setNegativeButton("إلغاء", null)
                    .setPositiveButton("حذف") { _, _ ->
                        if (file.delete()) {
                            Toast.makeText(this@MainActivity, "تم حذف الملف", Toast.LENGTH_SHORT).show()
                            renderPage()
                        } else Toast.makeText(this@MainActivity, "تعذّر حذف الملف", Toast.LENGTH_SHORT).show()
                    }.show()
            }
        }
        actions.addView(details, LinearLayout.LayoutParams(0, dp(44), 1f))
        actions.addView(remove, LinearLayout.LayoutParams(0, dp(44), 1f))
        item.addView(actions)
        page.addView(item)
    }

    @Deprecated("Deprecated in Android API")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != apkPickerRequest || resultCode != RESULT_OK) return
        val uri = data?.data ?: return
        io.execute {
            try {
                val displayName = contentResolver.query(uri, arrayOf(android.provider.OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
                    if (cursor.moveToFirst()) cursor.getString(0) else null
                } ?: "imported.apk"
                if (!displayName.endsWith(".apk", true)) throw IllegalArgumentException("Not an APK")
                val safeName = displayName.replace(Regex("[^A-Za-z0-9._-]"), "_")
                var destination = File(apkLibraryDir, safeName)
                if (destination.exists()) destination = File(apkLibraryDir, "${System.currentTimeMillis()}_$safeName")
                contentResolver.openInputStream(uri)?.use { input ->
                    FileOutputStream(destination).use { output -> input.copyTo(output) }
                } ?: throw IllegalStateException("Unable to read file")
                if (destination.length() < 4 || packageManager.getPackageArchiveInfo(destination.absolutePath, 0) == null) {
                    destination.delete()
                    throw IllegalArgumentException("Invalid APK")
                }
                runOnUiThread {
                    Toast.makeText(this, "تمت إضافة الملف إلى المكتبة", Toast.LENGTH_SHORT).show()
                    if (selectedTab == Tab.SIGN) renderPage()
                }
            } catch (_: Exception) {
                runOnUiThread { Toast.makeText(this, "تعذّر استيراد الملف. تأكد أنه APK صالح.", Toast.LENGTH_LONG).show() }
            }
        }
    }

    private fun renderCertificates() {
        page.addView(text("الشهادات", 24f, Color.WHITE, true))
        page.addView(text("إدارة شهادات Apple وملفات provisioning غير متاحة مباشرة على Android في هذه النسخة.", 14f, muted))
        page.addView(text("سيبقى هذا القسم واضحاً إلى أن يتم تنفيذ دعم حقيقي ومتوافق؛ لن نعرض بيانات شهادات غير موجودة.", 13f, Color.rgb(238, 190, 105)))
    }

    private fun renderSettings() {
        page.addView(text("الإعدادات", 24f, Color.WHITE, true))
        page.addView(section("الاشتراك"))
        page.addView(text("تصفح الكتالوج متاح بدون اشتراك. الاشتراك مطلوب لتنزيل ملفات APK المنشورة عبر خدمة Xsign.", 13f, muted))
        codeInput = EditText(this).apply {
            hint = "XS-XXXX-XXXX-XXXX-XXXX"
            textSize = 14f
            isSingleLine = true
            setTextColor(Color.WHITE)
            setHintTextColor(muted)
            setPadding(dp(12), dp(8), dp(12), dp(8))
            setBackgroundColor(surface)
        }
        page.addView(codeInput, LinearLayout.LayoutParams(-1, dp(50)))
        val activate = Button(this).apply {
            text = "تفعيل كود الاشتراك"
            isAllCaps = false
            setOnClickListener { activateSubscription() }
        }
        page.addView(activate, LinearLayout.LayoutParams(-1, dp(48)).apply { topMargin = dp(8) })
        subscriptionStatus = text(subscriptionLabel(), 13f, Color.rgb(238, 190, 105))
        page.addView(subscriptionStatus)
        page.addView(section("حول Xsign"))
        page.addView(text("XSIGN  •  Android preview", 13f, muted))
        page.addView(text("عدد المصادر النشطة: " + sourceUrls().size, 12f, muted))
        val addSource = Button(this).apply {
            text = "إضافة مصدر JSON"
            isAllCaps = false
            setOnClickListener { promptAddSource() }
        }
        page.addView(addSource, LinearLayout.LayoutParams(-1, dp(46)).apply { topMargin = dp(8) })
        page.addView(section("إدارة المصادر"))
        sourceUrls().forEach { source ->
            val row = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL }
            row.addView(text(source.substringAfterLast('/'), 11f, muted), LinearLayout.LayoutParams(0, -2, 1f))
            if (source !in defaultSourceUrls) {
                val remove = Button(this).apply {
                    text = "حذف"
                    isAllCaps = false
                    setOnClickListener {
                        val prefs = getSharedPreferences("xsign", MODE_PRIVATE)
                        val updated = prefs.getStringSet("sources", emptySet()).orEmpty().toMutableSet()
                        updated.remove(source)
                        prefs.edit().putStringSet("sources", updated).apply()
                        loadCatalogues()
                        renderPage()
                    }
                }
                row.addView(remove)
            }
            page.addView(row)
        }
    }

    private fun subscriptionLabel(): String =
        if (activeCode != null && activeExpiry > System.currentTimeMillis() / 1000L) {
            "الاشتراك فعّال حتى " + SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date(activeExpiry * 1000L))
        } else "حالة الاشتراك: غير مفعّل"

    private fun activateSubscription() {
        val code = codeInput.text.toString().trim().uppercase(Locale.US)
        if (code.isBlank()) {
            subscriptionStatus.text = "أدخل كود الاشتراك أولاً."
            return
        }
        val base = BuildConfig.SUBSCRIPTION_API_BASE_URL.trim().trimEnd('/')
        if (!base.startsWith("https://")) {
            subscriptionStatus.text = "خدمة الاشتراك غير منشورة أو لم يتم ضبط عنوانها بعد."
            return
        }
        subscriptionStatus.text = "جارٍ التحقق من الكود…"
        io.execute {
            try {
                val response = postJson("$base/v1/activate",
                    JSONObject().put("code", code).put("deviceId", deviceFingerprint()))
                val expiry = response.optLong("expiresAt", 0L)
                val ok = response.optBoolean("active", false) && expiry > System.currentTimeMillis() / 1000L
                runOnUiThread {
                    activeCode = if (ok) code else null
                    activeExpiry = if (ok) expiry else 0L
                    subscriptionStatus.text = if (ok) subscriptionLabel() else "الكود غير صالح أو منتهي أو مستخدم على جهاز آخر."
                }
            } catch (_: Exception) {
                runOnUiThread { subscriptionStatus.text = "تعذّر الاتصال بخدمة الاشتراك." }
            }
        }
    }

    private fun loadCatalogues() {
        page.removeAllViews()
        page.addView(text("جارٍ تحميل كتالوج التطبيقات…", 14f, muted))
        io.execute {
            val collected = mutableListOf<StoreApp>()
            val errors = mutableListOf<String>()
            sourceUrls().forEachIndexed { index, sourceUrl ->
                try {
                    val root = getJson(sourceUrl)
                    val apps = root.optJSONArray("apps") ?: JSONArray()
                    val sourceName = root.optString("name", if (index == 0) "IPA BLACK" else "Feather Repository")
                    for (i in 0 until apps.length()) {
                        val obj = apps.optJSONObject(i) ?: continue
                        val versions = obj.optJSONArray("versions")
                        val version = obj.optString("version").ifBlank {
                            versions?.optJSONObject(0)?.optString("version").orEmpty()
                        }
                        val download = obj.optString("downloadURL").ifBlank {
                            versions?.optJSONObject(0)?.optString("downloadURL").orEmpty()
                        }
                        collected.add(StoreApp(
                            name = obj.optString("name", "تطبيق بدون اسم"),
                            bundleId = obj.optString("bundleIdentifier"),
                            developer = obj.optString("developerName"),
                            subtitle = obj.optString("subtitle"),
                            category = obj.optString("category"),
                            description = obj.optString("localizedDescription"),
                            version = version,
                            iconUrl = obj.optString("iconURL"),
                            downloadUrl = download,
                            sourceName = sourceName,
                            raw = obj
                        ))
                    }
                } catch (_: Exception) {
                    errors.add(sourceUrl)
                }
            }
            val unique = collected.distinctBy { (it.bundleId + "|" + it.name).lowercase(Locale.ROOT) }
            runOnUiThread {
                allApps = unique
                renderPage()
                if (allApps.isEmpty()) {
                    page.addView(text("لم نتمكن من تحميل المصادر حالياً. تحقق من اتصال الإنترنت ثم أعد فتح التطبيق.", 14f, Color.rgb(238, 190, 105)))
                } else {
                    Toast.makeText(this, "تم تحميل ${allApps.size} تطبيق من المصادر", Toast.LENGTH_SHORT).show()
                }
            }
        }
    }

    private fun loadIcon(url: String, target: ImageView) {
        if (!url.startsWith("https://") && !url.startsWith("http://")) return
        target.tag = url
        io.execute {
            var connection: HttpURLConnection? = null
            try {
                connection = URL(url).openConnection() as HttpURLConnection
                connection.connectTimeout = 12000
                connection.readTimeout = 18000
                connection.instanceFollowRedirects = true
                connection.setRequestProperty("User-Agent", "XSign-Android/1.0")
                connection.setRequestProperty("Accept", "image/avif,image/webp,image/png,image/*,*/*;q=0.8")
                val bitmap = connection.inputStream.use { BitmapFactory.decodeStream(it) }
                if (bitmap != null) runOnUiThread {
                    if (target.tag == url) target.setImageBitmap(bitmap)
                }
            } catch (_: Exception) {
                runOnUiThread {
                    if (target.tag == url) {
                        target.setImageResource(android.R.drawable.sym_def_app_icon)
                        target.scaleType = ImageView.ScaleType.CENTER_INSIDE
                    }
                }
            } finally {
                connection?.disconnect()
            }
        }
    }

    private fun promptAddSource() {
        val field = EditText(this).apply {
            hint = "https://example.com/source.json"
            setSingleLine(true)
            setTextColor(Color.WHITE)
            setHintTextColor(muted)
        }
        android.app.AlertDialog.Builder(this)
            .setTitle("إضافة مصدر تطبيقات")
            .setMessage("أدخل رابط AltStore / AltSource JSON موثوقاً.")
            .setView(field)
            .setNegativeButton("إلغاء", null)
            .setPositiveButton("إضافة") { _, _ ->
                val candidate = field.text.toString().trim()
                if (!candidate.startsWith("https://")) {
                    Toast.makeText(this, "يجب أن يبدأ الرابط بـ https://", Toast.LENGTH_LONG).show()
                } else {
                    io.execute {
                        try {
                            val json = getJson(candidate)
                            if (!json.has("apps") || json.optJSONArray("apps") == null) throw IllegalArgumentException("Invalid source")
                            val prefs = getSharedPreferences("xsign", MODE_PRIVATE)
                            val updated = prefs.getStringSet("sources", emptySet()).orEmpty().toMutableSet()
                            updated.add(candidate)
                            prefs.edit().putStringSet("sources", updated).apply()
                            runOnUiThread { loadCatalogues(); renderPage() }
                        } catch (_: Exception) {
                            runOnUiThread { Toast.makeText(this, "المصدر غير صالح أو تعذّر الوصول إليه.", Toast.LENGTH_LONG).show() }
                        }
                    }
                }
            }.show()
    }

    private fun getJson(endpoint: String): JSONObject {
        val connection = URL(endpoint).openConnection() as HttpURLConnection
        try {
            connection.connectTimeout = 15000
            connection.readTimeout = 25000
            connection.setRequestProperty("Accept", "application/json")
            val code = connection.responseCode
            if (code !in 200..299) throw IllegalStateException("HTTP $code")
            return JSONObject(connection.inputStream.bufferedReader().use { it.readText() })
        } finally { connection.disconnect() }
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
            val status = connection.responseCode
            val stream = if (status in 200..299) connection.inputStream else connection.errorStream
            val body = stream.bufferedReader().use { it.readText() }
            if (status !in 200..299) throw IllegalStateException("HTTP $status")
            return JSONObject(body)
        } finally { connection.disconnect() }
    }

    private fun deviceFingerprint(): String {
        val androidId = Settings.Secure.getString(contentResolver, Settings.Secure.ANDROID_ID) ?: "unknown"
        val bytes = MessageDigest.getInstance("SHA-256").digest(("xsign-android:" + androidId).toByteArray())
        return bytes.joinToString("") { "%02x".format(it) }
    }

    private fun card(): LinearLayout = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        setPadding(dp(14), dp(12), dp(14), dp(12))
        setBackgroundColor(surface)
        layoutParams = LinearLayout.LayoutParams(-1, -2).apply { bottomMargin = dp(10) }
    }

    private fun section(title: String): TextView = text(title, 13f, accent, true).apply {
        setPadding(0, dp(20), 0, dp(9))
    }

    private fun text(value: String, size: Float, color: Int, bold: Boolean = false): TextView =
        TextView(this).apply {
            text = value
            textSize = size
            setTextColor(color)
            gravity = Gravity.RIGHT
            textDirection = View.TEXT_DIRECTION_RTL
            if (bold) typeface = Typeface.DEFAULT_BOLD
            setPadding(0, dp(4), 0, dp(4))
        }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()

    override fun onDestroy() {
        io.shutdown()
        super.onDestroy()
    }

    companion object {
        private const val bg = 0xFF0B0F18.toInt()
        private const val surface = 0xFF171E2B.toInt()
        private const val accent = 0xFF7899D6.toInt()
        private const val muted = 0xFFA7B4C9.toInt()
        private const val soft = 0xFF8292AC.toInt()
        private const val line = 0xFF273142.toInt()
    }
}
