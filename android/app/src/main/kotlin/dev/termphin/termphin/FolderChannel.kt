package dev.termphin.termphin

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID
import java.util.concurrent.Executors

/**
 * Reads a folder the user picks, to upload it. Storage is scoped, so its path
 * says nothing to the app: what is in it is listed through the picker's own
 * address, and each file is copied out when its turn comes.
 */
class FolderChannel(private val activity: Activity) {

    companion object {
        private const val CHANNEL_NAME = "dev.termphin.termphin/folders"
        const val PICK_FOLDER_REQUEST = 0x7E02
    }

    private val context get() = activity.applicationContext
    private val resolver get() = context.contentResolver
    private val worker = Executors.newCachedThreadPool()
    private val main = Handler(Looper.getMainLooper())

    private var channel: MethodChannel? = null
    private var pendingPick: MethodChannel.Result? = null

    fun register(flutterEngine: FlutterEngine) {
        val methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        channel = methodChannel
        methodChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "pick" -> pick(result)
                "copyToCache" -> {
                    val uri = Uri.parse(call.argument<String>("uri")!!)
                    answer(result, "COPY_ERROR") { copyToCache(uri) }
                }
                else -> result.notImplemented()
            }
        }
    }

    fun dispose() {
        channel?.setMethodCallHandler(null)
        channel = null
        worker.shutdown()
    }

    private fun pick(result: MethodChannel.Result) {
        pendingPick?.success(null)
        pendingPick = result
        try {
            activity.startActivityForResult(
                Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION),
                PICK_FOLDER_REQUEST
            )
        } catch (e: ActivityNotFoundException) {
            pendingPick = null
            result.error("NO_PICKER", e.message, null)
        }
    }

    /** Returns true when the result belonged to this channel. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != PICK_FOLDER_REQUEST) return false
        val pending = pendingPick ?: return true
        pendingPick = null
        val tree = data?.data
        if (resultCode != Activity.RESULT_OK || tree == null) {
            pending.success(null)
            return true
        }
        answer(pending, "READ_ERROR") { read(tree) }
        return true
    }

    private fun answer(result: MethodChannel.Result, error: String, work: () -> Any?) {
        worker.execute {
            try {
                val value = work()
                main.post { result.success(value) }
            } catch (e: Exception) {
                main.post { result.error(error, e.message, null) }
            }
        }
    }

    private fun read(tree: Uri): Map<String, Any?> {
        val root = DocumentsContract.getTreeDocumentId(tree)
        val entries = mutableListOf<Map<String, Any?>>()
        val waiting = ArrayDeque(listOf(root to ""))
        while (waiting.isNotEmpty()) {
            val (folder, prefix) = waiting.removeFirst()
            val cursor = resolver.query(
                DocumentsContract.buildChildDocumentsUriUsingTree(tree, folder),
                arrayOf(
                    DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                    DocumentsContract.Document.COLUMN_DISPLAY_NAME,
                    DocumentsContract.Document.COLUMN_MIME_TYPE,
                    DocumentsContract.Document.COLUMN_SIZE
                ),
                null,
                null,
                null
            ) ?: throw Exception("Cannot read $folder")
            cursor.use {
                while (it.moveToNext()) {
                    val id = it.getString(0)
                    val path = prefix + it.getString(1)
                    if (it.getString(2) == DocumentsContract.Document.MIME_TYPE_DIR) {
                        entries.add(mapOf("path" to path, "folder" to true))
                        waiting.add(id to "$path/")
                        continue
                    }
                    entries.add(
                        mapOf(
                            "path" to path,
                            "folder" to false,
                            "size" to if (it.isNull(3)) null else it.getLong(3),
                            "uri" to
                                DocumentsContract.buildDocumentUriUsingTree(tree, id).toString()
                        )
                    )
                }
            }
        }
        return mapOf("name" to nameOf(tree, root), "entries" to entries)
    }

    /** What the folder is called, or the last part of its address when the
     *  picker does not say. */
    private fun nameOf(tree: Uri, root: String): String {
        resolver.query(
            DocumentsContract.buildDocumentUriUsingTree(tree, root),
            arrayOf(DocumentsContract.Document.COLUMN_DISPLAY_NAME),
            null,
            null,
            null
        )?.use { cursor ->
            if (cursor.moveToFirst()) {
                cursor.getString(0)?.takeIf { it.isNotEmpty() }?.let { return it }
            }
        }
        return root.substringAfterLast(':').substringAfterLast('/').ifEmpty { "folder" }
    }

    /** A copy the other side can open by its path, and deletes once read. */
    private fun copyToCache(uri: Uri): String {
        val folder = File(context.cacheDir, "folder_upload").apply { mkdirs() }
        val copy = File(folder, UUID.randomUUID().toString())
        try {
            val input = resolver.openInputStream(uri) ?: throw Exception("Cannot open $uri")
            input.use { source -> copy.outputStream().use { source.copyTo(it) } }
        } catch (e: Exception) {
            copy.delete()
            throw e
        }
        return copy.absolutePath
    }
}
