package io.github.bayraminadresi.offgridshare

import android.content.ContentValues
import android.content.Context
import android.net.Uri
import android.os.ParcelFileDescriptor
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.webkit.MimeTypeMap

/** Raw file descriptors for streaming in Dart (/proc/self/fd/N); never copies to cache. */
class FileHelper(private val context: Context) {
    private val resolver get() = context.contentResolver

    /** Display name and size of a content uri. */
    fun info(uri: Uri): Map<String, Any> {
        var name = uri.lastPathSegment ?: "file"
        var size = -1L
        resolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE), null, null, null)
            ?.use { c ->
                if (c.moveToFirst()) {
                    val ni = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    val si = c.getColumnIndex(OpenableColumns.SIZE)
                    if (ni >= 0 && !c.isNull(ni)) name = c.getString(ni)
                    if (si >= 0 && !c.isNull(si)) size = c.getLong(si)
                }
            }
        if (size < 0) {
            resolver.openFileDescriptor(uri, "r")?.use { size = it.statSize }
        }
        return mapOf("uri" to uri.toString(), "name" to name, "size" to size)
    }

    fun openRead(uri: Uri): Map<String, Any> {
        val pfd = resolver.openFileDescriptor(uri, "r") ?: throw IllegalStateException("open failed")
        val size = pfd.statSize
        val base = info(uri)
        val fd = pfd.detachFd()
        return mapOf("fd" to fd, "name" to (base["name"] ?: "file"), "size" to if (size >= 0) size else base["size"]!!)
    }

    fun closeFd(fd: Int) {
        try {
            ParcelFileDescriptor.adoptFd(fd).close()
        } catch (_: Exception) {
        }
    }

    fun createDownload(name: String): Map<String, Any> {
        val ext = name.substringAfterLast('.', "").lowercase()
        val mime = MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext) ?: "application/octet-stream"
        val values = ContentValues().apply {
            put(MediaStore.Downloads.DISPLAY_NAME, name)
            put(MediaStore.Downloads.MIME_TYPE, mime)
            put(MediaStore.Downloads.RELATIVE_PATH, "Download/Off-Grid Share")
            put(MediaStore.Downloads.IS_PENDING, 1)
        }
        val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
            ?: throw IllegalStateException("insert failed")
        val pfd = resolver.openFileDescriptor(uri, "w") ?: run {
            resolver.delete(uri, null, null)
            throw IllegalStateException("open failed")
        }
        return mapOf("uri" to uri.toString(), "fd" to pfd.detachFd())
    }

    fun finishDownload(uri: Uri, fd: Int): Map<String, Any> {
        closeFd(fd)
        val values = ContentValues().apply { put(MediaStore.Downloads.IS_PENDING, 0) }
        resolver.update(uri, values, null, null)
        var name = ""
        resolver.query(uri, arrayOf(MediaStore.Downloads.DISPLAY_NAME), null, null, null)?.use { c ->
            if (c.moveToFirst()) name = c.getString(0) ?: ""
        }
        return mapOf("uri" to uri.toString(), "name" to name)
    }

    fun deleteDownload(uri: Uri, fd: Int) {
        closeFd(fd)
        try {
            resolver.delete(uri, null, null)
        } catch (_: Exception) {
        }
    }
}
