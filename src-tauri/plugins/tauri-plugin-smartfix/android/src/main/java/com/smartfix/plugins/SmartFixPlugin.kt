package com.smartfix.plugins

import android.app.Activity
import android.content.ContentValues
import android.content.Context
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.print.PrintAttributes
import android.print.PrintJob
import android.print.PrintManager
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.content.Intent
import android.view.ViewGroup
import android.webkit.MimeTypeMap
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.FrameLayout
import android.widget.Toast
import androidx.activity.result.ActivityResult
import app.tauri.annotation.ActivityCallback
import app.tauri.annotation.Command
import app.tauri.annotation.TauriPlugin
import app.tauri.plugin.Invoke
import app.tauri.plugin.JSObject
import app.tauri.plugin.Plugin
import java.util.Base64

@TauriPlugin
class SmartFixPlugin(private val activity: Activity) : Plugin(activity) {
    private val handler = Handler(Looper.getMainLooper())
    private val printViews = mutableSetOf<WebView>()

    @Command
    fun pickFile(invoke: Invoke) {
        val args = invoke.parseArgs(PickFileArgs::class.java)
        val acceptedTypes = args.accept.split(',')
            .map(String::trim)
            .filter(String::isNotBlank)
            .mapNotNull(::toMimeType)
            .distinct()
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = acceptedTypes.singleOrNull() ?: "*/*"
            if (acceptedTypes.size > 1) {
                putExtra(Intent.EXTRA_MIME_TYPES, acceptedTypes.toTypedArray())
            }
        }

        try {
            startActivityForResult(invoke, intent, "pickFileResult")
        } catch (error: Exception) {
            invoke.reject("تعذر فتح اختيار الملف", error)
        }
    }

    @ActivityCallback
    fun pickFileResult(invoke: Invoke, result: ActivityResult) {
        if (result.resultCode != Activity.RESULT_OK) {
            invoke.resolve()
            return
        }
        val uri = result.data?.data
        if (uri == null) {
            invoke.reject("لم يتم اختيار ملف")
            return
        }

        try {
            val resolver = activity.contentResolver
            val name = resolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { cursor ->
                    if (cursor.moveToFirst()) cursor.getString(0) else null
                }
                ?: uri.lastPathSegment?.substringAfterLast('/')
                ?: "SmartFix-import"
            val mimeType = resolver.getType(uri)
                ?: MimeTypeMap.getSingleton()
                    .getMimeTypeFromExtension(MimeTypeMap.getFileExtensionFromUrl(name))
                ?: "application/octet-stream"
            val input = resolver.openInputStream(uri) ?: error("تعذر قراءة الملف")
            val bytes = input.use { it.readBytes() }
            val encoded = android.util.Base64.encodeToString(bytes, android.util.Base64.NO_WRAP)
            val response = JSObject().apply {
                put("name", name)
                put("mimeType", mimeType)
                put("dataUrl", "data:$mimeType;base64,$encoded")
            }
            invoke.resolve(response)
        } catch (error: Exception) {
            invoke.reject("تعذر قراءة الملف", error)
        }
    }

    @Command
    fun printHtml(invoke: Invoke) {
        val args = invoke.parseArgs(PrintHtmlArgs::class.java)
        activity.runOnUiThread {
            val root = activity.findViewById<ViewGroup>(android.R.id.content)
            val printView = WebView(activity)
            printView.settings.javaScriptEnabled = false
            printView.settings.allowFileAccess = false
            printView.settings.allowContentAccess = false
            printView.alpha = 0.01f
            printView.isClickable = false
            root.addView(
                printView,
                0,
                FrameLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT,
                    ViewGroup.LayoutParams.MATCH_PARENT
                )
            )
            printViews.add(printView)

            var submitted = false
            printView.webViewClient = object : WebViewClient() {
                override fun onPageFinished(view: WebView, url: String) {
                    if (submitted) return
                    submitted = true
                    try {
                        val manager = activity.getSystemService(Context.PRINT_SERVICE) as PrintManager
                        val job = manager.print(
                            "Smart Fix",
                            printView.createPrintDocumentAdapter("Smart Fix"),
                            PrintAttributes.Builder().build()
                        )
                        monitorPrintJob(printView, job)
                        invoke.resolve()
                    } catch (error: Exception) {
                        removePrintView(printView)
                        invoke.reject("تعذرت طباعة المستند", error)
                    }
                }
            }
            printView.loadDataWithBaseURL(
                "https://tauri.localhost/",
                args.html,
                "text/html",
                "UTF-8",
                null
            )
        }
    }

    @Command
    fun saveFile(invoke: Invoke) {
        val args = invoke.parseArgs(SaveFileArgs::class.java)
        try {
            val headerEnd = args.dataUrl.indexOf(',')
            require(headerEnd >= 0 && args.dataUrl.substring(0, headerEnd).contains(";base64")) {
                "بيانات الملف غير صالحة"
            }
            val bytes = Base64.getDecoder().decode(args.dataUrl.substring(headerEnd + 1))
            val fileName = args.name.substringAfterLast('/').substringAfterLast('\\')
            require(fileName.isNotBlank()) { "اسم الملف غير صالح" }

            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
                put(MediaStore.MediaColumns.MIME_TYPE, args.mimeType.ifBlank { "application/octet-stream" })
                put(
                    MediaStore.MediaColumns.RELATIVE_PATH,
                    Environment.DIRECTORY_DOWNLOADS + "/SmartFix"
                )
            }
            val resolver = activity.contentResolver
            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: error("تعذر إنشاء ملف التصدير")
            try {
                val output = resolver.openOutputStream(uri) ?: error("تعذر فتح ملف التصدير")
                output.use { it.write(bytes) }
            } catch (error: Exception) {
                resolver.delete(uri, null, null)
                throw error
            }
            showToast("تم حفظ الملف في التنزيلات")
            invoke.resolve()
        } catch (error: Exception) {
            invoke.reject("تعذر حفظ الملف", error)
        }
    }

    @Command
    fun toast(invoke: Invoke) {
        val args = invoke.parseArgs(ToastArgs::class.java)
        showToast(args.message)
        invoke.resolve()
    }

    private fun monitorPrintJob(view: WebView, job: PrintJob) {
        val checkJob = object : Runnable {
            override fun run() {
                if (activity.isFinishing || activity.isDestroyed ||
                    job.isCompleted || job.isCancelled || job.isFailed
                ) {
                    removePrintView(view)
                } else {
                    handler.postDelayed(this, 1000)
                }
            }
        }
        handler.postDelayed(checkJob, 1000)
    }

    private fun removePrintView(view: WebView) {
        if (printViews.remove(view)) {
            (view.parent as? ViewGroup)?.removeView(view)
            view.destroy()
        }
    }

    private fun showToast(message: String) {
        activity.runOnUiThread {
            Toast.makeText(activity, message, Toast.LENGTH_SHORT).show()
        }
    }

    private fun toMimeType(value: String): String? {
        if (value.contains('/')) return value
        val extension = value.removePrefix(".").lowercase()
        return MimeTypeMap.getSingleton().getMimeTypeFromExtension(extension)
            ?: when (extension) {
                "json" -> "application/json"
                "csv" -> "text/csv"
                else -> null
            }
    }
}
