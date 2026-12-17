package com.aartiq.aavija

import android.content.Context
import android.net.Uri
import android.provider.OpenableColumns
import android.util.Log
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import java.security.MessageDigest
import java.util.UUID

/**
 * Persistent queue of files shared to a device while it was offline (or queued
 * in a batch). Files are copied into `filesDir/pending_outbox/` immediately so
 * temporary content:// URI permissions from Android's Share Sheet never expire
 * before delivery.
 */
class PendingOutbox(private val context: Context) {

    enum class TargetKind { DESKTOP, ANDROID_PEER }

    data class PreparedFile(
        val localPath: String,
        val fileName: String,
        val size: Long,
        val sha256Hex: String,
    )

    data class PendingTransfer(
        val id: String,
        val targetId: String,
        val targetName: String,
        val targetKind: TargetKind,
        val localPath: String,
        val fileName: String,
        val size: Long,
        val sha256Hex: String,
        val createdAtMs: Long,
    )

    private val dir = File(context.filesDir, "pending_outbox").apply { mkdirs() }
    private val manifestFile = File(dir, "queue.json")
    private val lock = Any()

    private val _items = MutableStateFlow<List<PendingTransfer>>(emptyList())
    val items: StateFlow<List<PendingTransfer>> = _items.asStateFlow()

    init {
        load()
    }

    fun copyUriToOutbox(uri: Uri): PreparedFile? {
        return try {
            val rawName = resolveDisplayName(uri) ?: "shared_file_${System.currentTimeMillis()}"
            val safeName = rawName.replace(Regex("[\\\\/:*?\"<>|\\x00-\\x1F]"), "_").ifBlank { "shared_file" }
            val dest = File(dir, "${UUID.randomUUID()}_$safeName")

            val digest = MessageDigest.getInstance("SHA-256")
            var total = 0L
            val buf = ByteArray(64 * 1024)

            val maxBytes = AavijaSettingsStore.get(context).state.value.maxFileBytes
            val input = context.contentResolver.openInputStream(uri) ?: return null
            input.use { src ->
                FileOutputStream(dest).use { dst ->
                    while (true) {
                        val read = src.read(buf)
                        if (read <= 0) break
                        dst.write(buf, 0, read)
                        digest.update(buf, 0, read)
                        total += read
                        if (total > maxBytes) {
                            dst.close()
                            dest.delete()
                            return null
                        }
                    }
                }
            }

            val sha = digest.digest().joinToString("") { "%02x".format(it) }
            PreparedFile(
                localPath = dest.absolutePath,
                fileName = safeName,
                size = total,
                sha256Hex = sha,
            )
        } catch (e: Exception) {
            Log.e(TAG, "Failed to copy shared URI to outbox: ${e.message}", e)
            null
        }
    }

    fun enqueue(
        prepared: PreparedFile,
        targetId: String,
        targetName: String,
        targetKind: TargetKind,
    ): PendingTransfer {
        val item = PendingTransfer(
            id = UUID.randomUUID().toString(),
            targetId = targetId,
            targetName = targetName,
            targetKind = targetKind,
            localPath = prepared.localPath,
            fileName = prepared.fileName,
            size = prepared.size,
            sha256Hex = prepared.sha256Hex,
            createdAtMs = System.currentTimeMillis(),
        )
        synchronized(lock) {
            val next = _items.value + item
            _items.value = next
            saveLocked(next)
        }
        return item
    }

    fun markDelivered(id: String) {
        synchronized(lock) {
            val removed = _items.value.find { it.id == id }
            val next = _items.value.filterNot { it.id == id }
            _items.value = next
            saveLocked(next)
            if (removed != null) {
                runCatching { File(removed.localPath).delete() }
            }
        }
    }

    fun removeById(id: String) = markDelivered(id)

    private fun resolveDisplayName(uri: Uri): String? {
        if (uri.scheme == "file") {
            return uri.lastPathSegment
        }
        runCatching {
            context.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
                if (c.moveToFirst()) {
                    val idx = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (idx >= 0) return c.getString(idx)
                }
            }
        }
        return uri.lastPathSegment
    }

    private fun load() {
        synchronized(lock) {
            if (!manifestFile.exists()) return
            runCatching {
                val arr = JSONArray(manifestFile.readText())
                val list = mutableListOf<PendingTransfer>()
                for (i in 0 until arr.length()) {
                    val obj = arr.getJSONObject(i)
                    val path = obj.getString("localPath")
                    if (!File(path).exists()) continue
                    list.add(
                        PendingTransfer(
                            id = obj.getString("id"),
                            targetId = obj.getString("targetId"),
                            targetName = obj.getString("targetName"),
                            targetKind = TargetKind.valueOf(obj.getString("targetKind")),
                            localPath = path,
                            fileName = obj.getString("fileName"),
                            size = obj.getLong("size"),
                            sha256Hex = obj.getString("sha256Hex"),
                            createdAtMs = obj.optLong("createdAtMs", System.currentTimeMillis()),
                        ),
                    )
                }
                _items.value = list
            }.onFailure { e ->
                Log.w(TAG, "Could not load outbox manifest: ${e.message}")
            }
        }
    }

    private fun saveLocked(list: List<PendingTransfer>) {
        runCatching {
            val arr = JSONArray()
            list.forEach { item ->
                arr.put(
                    JSONObject()
                        .put("id", item.id)
                        .put("targetId", item.targetId)
                        .put("targetName", item.targetName)
                        .put("targetKind", item.targetKind.name)
                        .put("localPath", item.localPath)
                        .put("fileName", item.fileName)
                        .put("size", item.size)
                        .put("sha256Hex", item.sha256Hex)
                        .put("createdAtMs", item.createdAtMs),
                )
            }
            manifestFile.writeText(arr.toString())
        }
    }

    companion object {
        private const val TAG = "PendingOutbox"
        private const val MAX_FILE_BYTES = 200L * 1024L * 1024L
    }
}
