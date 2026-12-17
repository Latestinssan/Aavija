package com.aartiq.aavija

import android.content.Context
import android.net.Uri
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.UUID

/**
 * Persistent recent file transfer history for Android.
 * Tracks sent and received files and checks whether each file is still
 * available on disk/MediaStore or has been moved/deleted.
 */
class TransferHistoryStore(private val context: Context) {

    enum class Direction { SENT, RECEIVED }

    enum class FileStatus(val label: String) {
        AVAILABLE("Available"),
        MOVED_OR_DELETED("Deleted / Moved"),
        FAILED("Failed"),
    }

    data class Record(
        val id: String,
        val direction: Direction,
        val fileName: String,
        val sizeBytes: Long,
        val peerName: String,
        val uriString: String?,
        val localPath: String?,
        val timestampMs: Long,
        val success: Boolean,
    )

    private val file = File(context.filesDir, "transfer_history.json")
    private val lock = Any()
    private val _records = MutableStateFlow<List<Record>>(emptyList())
    val records: StateFlow<List<Record>> = _records.asStateFlow()

    init {
        load()
    }

    fun add(
        direction: Direction,
        fileName: String,
        sizeBytes: Long,
        peerName: String,
        uriString: String? = null,
        localPath: String? = null,
        success: Boolean = true,
    ) {
        val rec = Record(
            id = UUID.randomUUID().toString(),
            direction = direction,
            fileName = fileName,
            sizeBytes = sizeBytes,
            peerName = peerName,
            uriString = uriString,
            localPath = localPath,
            timestampMs = System.currentTimeMillis(),
            success = success,
        )
        synchronized(lock) {
            val next = (listOf(rec) + _records.value).take(50)
            _records.value = next
            saveLocked(next)
        }
    }

    fun clear() {
        synchronized(lock) {
            _records.value = emptyList()
            saveLocked(emptyList())
        }
    }

    fun resolveStatus(record: Record): FileStatus {
        if (!record.success) return FileStatus.FAILED
        if (!record.localPath.isNullOrBlank()) {
            if (File(record.localPath).exists()) return FileStatus.AVAILABLE
        }
        if (!record.uriString.isNullOrBlank()) {
            val exists = runCatching {
                val uri = Uri.parse(record.uriString)
                if (uri.scheme == "file") {
                    uri.path?.let { File(it).exists() } == true
                } else {
                    context.contentResolver.openAssetFileDescriptor(uri, "r")?.use { true } == true
                }
            }.getOrDefault(false)
            if (exists) return FileStatus.AVAILABLE
        }
        return FileStatus.MOVED_OR_DELETED
    }

    private fun load() {
        synchronized(lock) {
            if (!file.exists()) return
            runCatching {
                val arr = JSONArray(file.readText())
                val list = mutableListOf<Record>()
                for (i in 0 until arr.length()) {
                    val o = arr.getJSONObject(i)
                    list.add(
                        Record(
                            id = o.getString("id"),
                            direction = Direction.valueOf(o.getString("direction")),
                            fileName = o.getString("fileName"),
                            sizeBytes = o.optLong("sizeBytes", 0L),
                            peerName = o.optString("peerName", "Device"),
                            uriString = o.optString("uriString").takeIf { it.isNotBlank() },
                            localPath = o.optString("localPath").takeIf { it.isNotBlank() },
                            timestampMs = o.optLong("timestampMs", 0L),
                            success = o.optBoolean("success", true),
                        ),
                    )
                }
                _records.value = list
            }
        }
    }

    private fun saveLocked(list: List<Record>) {
        runCatching {
            val arr = JSONArray()
            list.forEach { r ->
                arr.put(
                    JSONObject()
                        .put("id", r.id)
                        .put("direction", r.direction.name)
                        .put("fileName", r.fileName)
                        .put("sizeBytes", r.sizeBytes)
                        .put("peerName", r.peerName)
                        .put("uriString", r.uriString ?: "")
                        .put("localPath", r.localPath ?: "")
                        .put("timestampMs", r.timestampMs)
                        .put("success", r.success),
                )
            }
            file.writeText(arr.toString())
        }
    }
}
