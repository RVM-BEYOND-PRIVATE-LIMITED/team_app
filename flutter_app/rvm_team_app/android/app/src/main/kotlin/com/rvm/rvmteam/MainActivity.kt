package com.rvm.rvmteam

import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.ParcelFileDescriptor
import android.speech.RecognizerIntent
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.net.URL

class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The screenshot block for sensitive screens (team_app #52, item 1).
        // FLAG_SECURE also blanks the app-switcher preview and screen
        // recordings. The Dart side (lib/platform/secure_window.dart) counts
        // the screens that ask for it and sends only the first "enable" and
        // the last "disable".
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SECURE_WINDOW_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "enable" -> runOnUiThread {
                        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        result.success(null)
                    }
                    "disable" -> runOnUiThread {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        // The placement proof letter as pages inside the app (Pack 06 item 40).
        // The signed link is fetched and rasterised here with Android's own
        // PdfRenderer, and the pages live in the cache; nothing is offered as a
        // download. The Dart viewer sets FLAG_SECURE over this screen.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PDF_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "render" -> {
                        val url = call.argument<String>("url")
                        if (url.isNullOrEmpty()) {
                            result.error("BAD_URL", "The letter has no link.", null)
                            return@setMethodCallHandler
                        }
                        renderPdfPages(url, result)
                    }
                    else -> result.notImplemented()
                }
            }
        // Voice typing for a CRM remark (team_app #51, item 10). Android's own
        // recogniser prompt reads the microphone under its own permission, so
        // the app never declares RECORD_AUDIO. Prefer offline recognition: a
        // remark is lead data and the speech service is an outside system.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, VOICE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "recognize" -> {
                        if (voiceResult != null) {
                            result.error("BUSY", "The speech prompt is already open.", null)
                            return@setMethodCallHandler
                        }
                        voiceResult = result
                        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                            putExtra(
                                RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM
                            )
                            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "en-IN")
                            putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
                            putExtra(RecognizerIntent.EXTRA_PROMPT, "Speak the remark")
                        }
                        try {
                            startActivityForResult(intent, VOICE_REQUEST)
                        } catch (e: Exception) {
                            voiceResult = null
                            result.error("NO_RECOGNIZER", "No speech service is available.", null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private var voiceResult: MethodChannel.Result? = null

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == VOICE_REQUEST) {
            val pending = voiceResult
            voiceResult = null
            if (resultCode == Activity.RESULT_OK) {
                val matches = data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
                pending?.success(matches?.firstOrNull())
            } else {
                pending?.success(null)
            }
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun renderPdfPages(url: String, result: MethodChannel.Result) {
        Thread {
            var descriptor: ParcelFileDescriptor? = null
            var renderer: PdfRenderer? = null
            var temp: File? = null
            try {
                val connection = URL(url).openConnection()
                connection.connectTimeout = 15000
                connection.readTimeout = 15000
                val file = File.createTempFile("letter", ".pdf", cacheDir)
                temp = file
                connection.getInputStream().use { input ->
                    file.outputStream().use { output -> input.copyTo(output) }
                }
                val pfd = ParcelFileDescriptor.open(
                    file, ParcelFileDescriptor.MODE_READ_ONLY
                )
                descriptor = pfd
                val pdf = PdfRenderer(pfd)
                renderer = pdf
                val dir = File(cacheDir, "letters").apply { mkdirs() }
                val pages = ArrayList<String>()
                val count = minOf(pdf.pageCount, 20)
                for (index in 0 until count) {
                    pdf.openPage(index).use { page ->
                        val width = page.width * 2
                        val height = page.height * 2
                        val bitmap = Bitmap.createBitmap(
                            width, height, Bitmap.Config.ARGB_8888
                        )
                        bitmap.eraseColor(Color.WHITE)
                        page.render(
                            bitmap, null, null,
                            PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY
                        )
                        val out = File(dir, "letter_${System.nanoTime()}_$index.png")
                        out.outputStream().use { stream ->
                            bitmap.compress(Bitmap.CompressFormat.PNG, 100, stream)
                        }
                        bitmap.recycle()
                        pages.add(out.absolutePath)
                    }
                }
                runOnUiThread { result.success(pages) }
            } catch (e: Exception) {
                runOnUiThread {
                    result.error(
                        "PDF_FAILED",
                        e.message ?: "The letter could not be opened.",
                        null
                    )
                }
            } finally {
                try { renderer?.close() } catch (_: Exception) {}
                try { descriptor?.close() } catch (_: Exception) {}
                try { temp?.delete() } catch (_: Exception) {}
            }
        }.start()
    }

    private companion object {
        const val SECURE_WINDOW_CHANNEL = "team_rvm/secure_window"
        const val VOICE_CHANNEL = "team_rvm/voice"
        const val PDF_CHANNEL = "team_rvm/pdf_pages"
        const val VOICE_REQUEST = 7102
    }
}
