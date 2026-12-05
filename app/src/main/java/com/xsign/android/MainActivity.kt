package com.xsign.android

import android.app.Activity
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.os.Bundle
import android.view.Gravity
import android.view.View
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast
import android.database.Cursor
import android.provider.OpenableColumns

class MainActivity : Activity() {
    private lateinit var selectedInfo: TextView
    private val pickApk = 41

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.statusBarColor = Color.rgb(12, 16, 25)
        window.navigationBarColor = Color.rgb(12, 16, 25)
        window.decorView.systemUiVisibility = 0
        buildScreen()
    }

    private fun buildScreen() {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(22), dp(28), dp(22), dp(24))
            setBackgroundColor(Color.rgb(12, 16, 25))
        }
        val brand = TextView(this).apply {
            text = "XSIGN"
            textSize = 30f
            setTextColor(Color.WHITE)
            typeface = android.graphics.Typeface.create("sans-serif", android.graphics.Typeface.BOLD)
        }
        root.addView(brand)
        root.addView(label("APK SIGNING & CERTIFICATES", 11f, Color.rgb(135, 153, 180)))
        val divider = View(this).apply { setBackgroundColor(Color.rgb(39, 49, 66)) }
        root.addView(divider, LinearLayout.LayoutParams(-1, dp(1)).apply { topMargin = dp(22); bottomMargin = dp(24) })

        root.addView(label("Welcome to Xsign", 24f, Color.WHITE, true))
        root.addView(label("Manage your Android packages in one place.", 14f, Color.rgb(167, 180, 201)))
        root.addView(section("APK TOOLS"))
        val pick = Button(this).apply {
            text = "  Select APK file"
            isAllCaps = false
            setOnClickListener {
                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "application/vnd.android.package-archive"
                }
                startActivityForResult(intent, pickApk)
            }
        }
        root.addView(pick, LinearLayout.LayoutParams(-1, dp(54)).apply { topMargin = dp(10) })
        selectedInfo = label("No APK selected", 13f, Color.rgb(167, 180, 201))
        root.addView(selectedInfo)

        root.addView(section("CERTIFICATE MANAGER"))
        val certCard = card("Signing certificates", "Certificate storage and key management will be connected in the next build.")
        root.addView(certCard)

        root.addView(section("STATUS"))
        root.addView(card("Android preview build", "This is the first Android test shell. Existing iOS app, dashboard and backend are untouched."))
        val spacer = View(this)
        root.addView(spacer, LinearLayout.LayoutParams(1, 0, 1f))
        root.addView(label("Xsign  •  Android  •  v1.0", 12f, Color.rgb(105, 121, 146)).apply { gravity = Gravity.CENTER })
        setContentView(root)
    }

    private fun section(text: String): TextView = label(text, 11f, Color.rgb(111, 151, 220), true).apply {
        setPadding(0, dp(26), 0, dp(9))
    }

    private fun card(title: String, subtitle: String): LinearLayout {
        return LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(16), dp(15), dp(16), dp(15))
            setBackgroundColor(Color.rgb(24, 31, 45))
            addView(label(title, 16f, Color.WHITE, true))
            addView(label(subtitle, 13f, Color.rgb(167, 180, 201)))
        }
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
        if (requestCode == pickApk && resultCode == RESULT_OK) {
            val uri: Uri = data?.data ?: return
            val name = queryName(uri) ?: "Selected APK"
            selectedInfo.text = "Selected: $name"
            Toast.makeText(this, "APK selected", Toast.LENGTH_SHORT).show()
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
}
