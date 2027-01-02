package dev.termphin.termphin

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors

/**
 * Draws the pages of a PDF, which the web view of Android does not show.
 * Everything runs on one thread: the system's renderer has one page open at a
 * time.
 */
class PdfChannel {

    companion object {
        private const val CHANNEL_NAME = "dev.termphin.termphin/pdf"
        private const val MAX_SIDE = 4096
    }

    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private val open = mutableMapOf<Int, PdfRenderer>()
    private var nextId = 1
    private var channel: MethodChannel? = null

    fun register(flutterEngine: FlutterEngine) {
        val methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        channel = methodChannel
        methodChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "open" -> {
                    val path = call.argument<String>("path")!!
                    answer(result) { openFile(path) }
                }
                "render" -> {
                    val id = call.argument<Int>("id")!!
                    val page = call.argument<Int>("page")!!
                    val width = call.argument<Int>("width")!!
                    answer(result) { render(id, page, width) }
                }
                "close" -> {
                    val id = call.argument<Int>("id")!!
                    answer(result) { open.remove(id)?.close() }
                }
                else -> result.notImplemented()
            }
        }
    }

    fun dispose() {
        channel?.setMethodCallHandler(null)
        channel = null
        worker.execute {
            open.values.forEach { it.close() }
            open.clear()
        }
        worker.shutdown()
    }

    private fun answer(result: MethodChannel.Result, work: () -> Any?) {
        worker.execute {
            try {
                val value = work().takeUnless { it is Unit }
                main.post { result.success(value) }
            } catch (e: SecurityException) {
                main.post { result.error("LOCKED", e.message, null) }
            } catch (e: Exception) {
                main.post { result.error("DAMAGED", e.message, null) }
            } catch (e: OutOfMemoryError) {
                main.post { result.error("DAMAGED", e.message, null) }
            }
        }
    }

    /** The document's number here, and how wide each page is to its height. */
    private fun openFile(path: String): Map<String, Any> {
        val file = ParcelFileDescriptor.open(File(path), ParcelFileDescriptor.MODE_READ_ONLY)
        val renderer = try {
            PdfRenderer(file)
        } catch (e: Exception) {
            file.close()
            throw e
        }
        val ratios = try {
            (0 until renderer.pageCount).map { index ->
                renderer.openPage(index).use { it.width.toDouble() / it.height }
            }
        } catch (e: Exception) {
            renderer.close()
            throw e
        }
        val id = nextId++
        open[id] = renderer
        return mapOf("id" to id, "ratios" to ratios)
    }

    private fun render(id: Int, page: Int, width: Int): ByteArray? {
        val renderer = open[id] ?: return null
        return renderer.openPage(page).use {
            val scale = minOf(
                width.toDouble() / it.width,
                MAX_SIDE.toDouble() / it.height,
                MAX_SIDE.toDouble() / it.width
            )
            val bitmap = Bitmap.createBitmap(
                (it.width * scale).toInt().coerceAtLeast(1),
                (it.height * scale).toInt().coerceAtLeast(1),
                Bitmap.Config.ARGB_8888
            )
            bitmap.eraseColor(Color.WHITE)
            it.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
            val bytes = ByteArrayOutputStream()
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, bytes)
            bitmap.recycle()
            bytes.toByteArray()
        }
    }
}
