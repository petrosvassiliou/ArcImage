package com.arcimage.app.data.recents

import android.content.Context
import android.net.Uri
import com.arcimage.app.model.ArchiveFormat
import java.io.File
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import org.json.JSONArray
import org.json.JSONObject

enum class RecentArchiveAction {
    OPENED,
    CREATED,
    EXTRACTED
}

data class RecentArchiveRecord(
    val uriString: String,
    val name: String,
    val formatLabel: String,
    val sizeBytes: Long,
    val action: RecentArchiveAction,
    val timestampMs: Long = System.currentTimeMillis()
)

enum class RecentImageAction {
    OPENED,
    CONVERTED
}

data class RecentImageRecord(
    val uriString: String,
    val name: String,
    val width: Int,
    val height: Int,
    val sizeBytes: Long,
    val formatLabel: String,
    val action: RecentImageAction,
    val timestampMs: Long = System.currentTimeMillis()
)

interface RecentsRepository {
    val recentArchives: StateFlow<List<RecentArchiveRecord>>
    val recentImages: StateFlow<List<RecentImageRecord>>

    fun recordArchive(record: RecentArchiveRecord)
    fun removeArchive(uriString: String)
    fun clearArchives()

    fun recordImages(records: List<RecentImageRecord>)
    fun removeImage(uriString: String)
    fun clearImages()
}

object RecentsJsonCodec {
    const val MAX_RECENT_ARCHIVES = 12
    const val MAX_RECENT_IMAGES = 16

    fun mergeArchive(
        existing: List<RecentArchiveRecord>,
        incoming: RecentArchiveRecord
    ): List<RecentArchiveRecord> {
        val filtered = existing.filterNot { it.uriString == incoming.uriString }
        return (listOf(incoming) + filtered).take(MAX_RECENT_ARCHIVES)
    }

    fun mergeImages(
        existing: List<RecentImageRecord>,
        incoming: List<RecentImageRecord>
    ): List<RecentImageRecord> {
        if (incoming.isEmpty()) return existing
        var updated = existing
        for (item in incoming.asReversed()) {
            updated = listOf(item) + updated.filterNot { it.uriString == item.uriString }
        }
        return updated.take(MAX_RECENT_IMAGES)
    }

    fun encodeArchives(items: List<RecentArchiveRecord>): String {
        val arr = JSONArray()
        for (item in items) {
            arr.put(
                JSONObject().apply {
                    put("uri", item.uriString)
                    put("name", item.name)
                    put("format", item.formatLabel)
                    put("size", item.sizeBytes)
                    put("action", item.action.name)
                    put("ts", item.timestampMs)
                }
            )
        }
        return arr.toString()
    }

    fun decodeArchives(rawJson: String?): List<RecentArchiveRecord> {
        if (rawJson.isNullOrBlank()) return emptyList()
        return runCatching {
            val arr = JSONArray(rawJson)
            buildList {
                for (i in 0 until arr.length()) {
                    val obj = arr.optJSONObject(i) ?: continue
                    val uri = obj.optString("uri", "").trim()
                    val name = obj.optString("name", "").trim()
                    if (uri.isEmpty() || name.isEmpty()) continue
                    if (!isReachableIfFileUri(uri)) continue
                    val format = obj.optString("format", "").ifBlank {
                        ArchiveFormat.detectFromFileName(name)?.extension?.uppercase() ?: "ARCHIVE"
                    }
                    val action = runCatching {
                        RecentArchiveAction.valueOf(obj.optString("action", "OPENED"))
                    }.getOrDefault(RecentArchiveAction.OPENED)
                    add(
                        RecentArchiveRecord(
                            uriString = uri,
                            name = name,
                            formatLabel = format,
                            sizeBytes = obj.optLong("size", 0L),
                            action = action,
                            timestampMs = obj.optLong("ts", 0L)
                        )
                    )
                }
            }.take(MAX_RECENT_ARCHIVES)
        }.getOrDefault(emptyList())
    }

    fun encodeImages(items: List<RecentImageRecord>): String {
        val arr = JSONArray()
        for (item in items) {
            arr.put(
                JSONObject().apply {
                    put("uri", item.uriString)
                    put("name", item.name)
                    put("w", item.width)
                    put("h", item.height)
                    put("size", item.sizeBytes)
                    put("format", item.formatLabel)
                    put("action", item.action.name)
                    put("ts", item.timestampMs)
                }
            )
        }
        return arr.toString()
    }

    fun decodeImages(rawJson: String?): List<RecentImageRecord> {
        if (rawJson.isNullOrBlank()) return emptyList()
        return runCatching {
            val arr = JSONArray(rawJson)
            buildList {
                for (i in 0 until arr.length()) {
                    val obj = arr.optJSONObject(i) ?: continue
                    val uri = obj.optString("uri", "").trim()
                    val name = obj.optString("name", "").trim()
                    if (uri.isEmpty() || name.isEmpty()) continue
                    if (!isReachableIfFileUri(uri)) continue
                    val action = runCatching {
                        RecentImageAction.valueOf(obj.optString("action", "OPENED"))
                    }.getOrDefault(RecentImageAction.OPENED)
                    add(
                        RecentImageRecord(
                            uriString = uri,
                            name = name,
                            width = obj.optInt("w", 0),
                            height = obj.optInt("h", 0),
                            sizeBytes = obj.optLong("size", 0L),
                            formatLabel = obj.optString("format", "").ifBlank {
                                name.substringAfterLast('.', "IMG").uppercase()
                            },
                            action = action,
                            timestampMs = obj.optLong("ts", 0L)
                        )
                    )
                }
            }.take(MAX_RECENT_IMAGES)
        }.getOrDefault(emptyList())
    }

    private fun isReachableIfFileUri(uriStr: String): Boolean {
        if (!uriStr.startsWith("file:")) return true
        val path = runCatching { Uri.parse(uriStr).path }.getOrNull()
            ?: uriStr.removePrefix("file://").removePrefix("file:")
        return path.isNotBlank() && File(path).exists()
    }
}

class RecentsRepositoryImpl(context: Context) : RecentsRepository {

    companion object {
        private const val PREFS_NAME = "arcimage_recents_prefs"
        private const val KEY_RECENT_ARCHIVES = "recent_archives_json"
        private const val KEY_RECENT_IMAGES = "recent_images_json"
    }

    private val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    private val _recentArchives = MutableStateFlow(
        RecentsJsonCodec.decodeArchives(prefs.getString(KEY_RECENT_ARCHIVES, null))
    )
    override val recentArchives: StateFlow<List<RecentArchiveRecord>> = _recentArchives.asStateFlow()

    private val _recentImages = MutableStateFlow(
        RecentsJsonCodec.decodeImages(prefs.getString(KEY_RECENT_IMAGES, null))
    )
    override val recentImages: StateFlow<List<RecentImageRecord>> = _recentImages.asStateFlow()

    override fun recordArchive(record: RecentArchiveRecord) {
        val merged = RecentsJsonCodec.mergeArchive(_recentArchives.value, record)
        _recentArchives.value = merged
        prefs.edit().putString(KEY_RECENT_ARCHIVES, RecentsJsonCodec.encodeArchives(merged)).apply()
    }

    override fun removeArchive(uriString: String) {
        val next = _recentArchives.value.filterNot { it.uriString == uriString }
        _recentArchives.value = next
        prefs.edit().putString(KEY_RECENT_ARCHIVES, RecentsJsonCodec.encodeArchives(next)).apply()
    }

    override fun clearArchives() {
        _recentArchives.value = emptyList()
        prefs.edit().remove(KEY_RECENT_ARCHIVES).apply()
    }

    override fun recordImages(records: List<RecentImageRecord>) {
        if (records.isEmpty()) return
        val merged = RecentsJsonCodec.mergeImages(_recentImages.value, records)
        _recentImages.value = merged
        prefs.edit().putString(KEY_RECENT_IMAGES, RecentsJsonCodec.encodeImages(merged)).apply()
    }

    override fun removeImage(uriString: String) {
        val next = _recentImages.value.filterNot { it.uriString == uriString }
        _recentImages.value = next
        prefs.edit().putString(KEY_RECENT_IMAGES, RecentsJsonCodec.encodeImages(next)).apply()
    }

    override fun clearImages() {
        _recentImages.value = emptyList()
        prefs.edit().remove(KEY_RECENT_IMAGES).apply()
    }
}

class InMemoryRecentsRepository : RecentsRepository {
    private val _recentArchives = MutableStateFlow<List<RecentArchiveRecord>>(emptyList())
    override val recentArchives: StateFlow<List<RecentArchiveRecord>> = _recentArchives.asStateFlow()

    private val _recentImages = MutableStateFlow<List<RecentImageRecord>>(emptyList())
    override val recentImages: StateFlow<List<RecentImageRecord>> = _recentImages.asStateFlow()

    override fun recordArchive(record: RecentArchiveRecord) {
        _recentArchives.value = RecentsJsonCodec.mergeArchive(_recentArchives.value, record)
    }

    override fun removeArchive(uriString: String) {
        _recentArchives.value = _recentArchives.value.filterNot { it.uriString == uriString }
    }

    override fun clearArchives() {
        _recentArchives.value = emptyList()
    }

    override fun recordImages(records: List<RecentImageRecord>) {
        _recentImages.value = RecentsJsonCodec.mergeImages(_recentImages.value, records)
    }

    override fun removeImage(uriString: String) {
        _recentImages.value = _recentImages.value.filterNot { it.uriString == uriString }
    }

    override fun clearImages() {
        _recentImages.value = emptyList()
    }
}
