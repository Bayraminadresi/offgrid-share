package io.github.bayraminadresi.offgridshare

import android.content.ContentValues
import android.content.Context
import android.net.Uri
import android.os.ParcelFileDescriptor
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.system.Os
import android.webkit.MimeTypeMap
import java.io.InputStream
import java.io.OutputStream
import java.security.MessageDigest
import java.util.concurrent.ConcurrentHashMap

/**
 * Pipe file descriptors for streaming in Dart (/proc/self/fd/N); never copies to cache.
 *
 * Files in shared storage come from MediaProvider (FUSE, often passthrough to the lower
 * file system). Re-opening such a descriptor through /proc/self/fd is denied, so Dart
 * gets one end of a pipe and a thread here copies between the pipe and the content uri,
 * using the app's own uri grant.
 *
 * The copy threads also compute SHA-256 (hardware accelerated), so Dart does not hash
 * on its UI isolate, and use 1 MB buffers and 1 MB pipes for fewer, bigger reads.
 */
class FileHelper(private val context: Context) {
    private val resolver get() = context.contentResolver

    /** A running copy between a pipe and a content uri. */
    private class Copy {
        @Volatile var failed = false

        /** Hex SHA-256 of every byte copied; set before the output is closed. */
        @Volatile var digest: String? = null
        lateinit var thread: Thread
    }

    /** Write pipes of pending downloads, by the fd handed to Dart. */
    private val writers = ConcurrentHashMap<Int, Copy>()

    /** Read pipes of files being sent, by the fd handed to Dart. */
    private val readers = ConcurrentHashMap<Int, Copy>()

    private fun pump(name: String, input: InputStream, output: OutputStream, copy: Copy): Thread =
        Thread({
            try {
                input.use { i ->
                    output.use { o ->
                        val md = MessageDigest.getInstance("SHA-256")
                        val buf = ByteArray(BUFFER)
                        while (true) {
                            val n = i.read(buf)
                            if (n < 0) break
                            md.update(buf, 0, n)
                            o.write(buf, 0, n)
                        }
                        o.flush()
                        copy.digest = md.digest().joinToString("") { "%02x".format(it) }
                    }
                }
            } catch (_: Exception) {
                copy.failed = true
                try { input.close() } catch (_: Exception) {}
                try { output.close() } catch (_: Exception) {}
            }
        }, name)

    /** Bigger pipe (default 64 KB): fewer wake-ups on both sides. Best effort. */
    private fun grow(pfd: ParcelFileDescriptor) {
        try {
            Os.fcntlInt(pfd.fileDescriptor, F_SETPIPE_SZ, BUFFER)
        } catch (_: Throwable) {
        }
    }

    private companion object {
        const val BUFFER = 1 shl 20
        const val F_SETPIPE_SZ = 1031 // linux/fcntl.h
    }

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

    /** Read end of a pipe that delivers the file; EOF at the end of the file. */
    fun openRead(uri: Uri): Map<String, Any> {
        val base = info(uri)
        val input = resolver.openInputStream(uri) ?: throw IllegalStateException("open failed")
        val pipe = ParcelFileDescriptor.createPipe()
        grow(pipe[1])
        // If Dart stops reading (cancel), closing its fds breaks the pipe and ends the thread.
        val copy = Copy()
        copy.thread = pump("ogs-read", input, ParcelFileDescriptor.AutoCloseOutputStream(pipe[1]), copy)
        val fd = pipe[0].detachFd()
        readers[fd] = copy
        copy.thread.start()
        return mapOf("fd" to fd, "name" to (base["name"] ?: "file"), "size" to base["size"]!!)
    }

    /** SHA-256 of a file sent through [openRead], once Dart has read it to the end. */
    fun readDigest(fd: Int): String {
        val copy = readers.remove(fd) ?: throw IllegalStateException("unknown fd")
        copy.thread.join(30_000)
        return copy.digest ?: throw IllegalStateException("read failed")
    }

    fun closeFd(fd: Int) {
        readers.remove(fd)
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
        val output = resolver.openOutputStream(uri, "w") ?: run {
            resolver.delete(uri, null, null)
            throw IllegalStateException("open failed")
        }
        val pipe = ParcelFileDescriptor.createPipe()
        grow(pipe[1])
        val fd = pipe[1].detachFd()
        val copy = Copy()
        copy.thread = pump("ogs-write", ParcelFileDescriptor.AutoCloseInputStream(pipe[0]), output, copy)
        writers[fd] = copy
        copy.thread.start()
        return mapOf("uri" to uri.toString(), "fd" to fd)
    }

    /**
     * Closes the write end (EOF for the copy thread) and waits until the file is written.
     * Returns the copy, or null if [fd] was drained before (then the fd is not closed again:
     * its number may already belong to another file).
     */
    private fun drainCopy(fd: Int): Copy? {
        val copy = writers.remove(fd) ?: return null
        closeFd(fd)
        copy.thread.join(120_000)
        if (copy.thread.isAlive) copy.failed = true
        return copy
    }

    private fun drain(fd: Int): Boolean = drainCopy(fd)?.failed != true

    /** Waits until a download is written; returns its SHA-256 (before it is made visible). */
    fun closeDownload(fd: Int): Map<String, Any> {
        val copy = drainCopy(fd) ?: throw IllegalStateException("unknown fd")
        val digest = copy.digest
        if (copy.failed || digest == null) throw IllegalStateException("write failed")
        return mapOf("sha256" to digest)
    }

    fun finishDownload(uri: Uri, fd: Int): Map<String, Any> {
        if (!drain(fd)) {
            try { resolver.delete(uri, null, null) } catch (_: Exception) {}
            throw IllegalStateException("write failed")
        }
        val values = ContentValues().apply { put(MediaStore.Downloads.IS_PENDING, 0) }
        resolver.update(uri, values, null, null)
        var name = ""
        resolver.query(uri, arrayOf(MediaStore.Downloads.DISPLAY_NAME), null, null, null)?.use { c ->
            if (c.moveToFirst()) name = c.getString(0) ?: ""
        }
        return mapOf("uri" to uri.toString(), "name" to name)
    }

    fun deleteDownload(uri: Uri, fd: Int) {
        drain(fd)
        try {
            resolver.delete(uri, null, null)
        } catch (_: Exception) {
        }
    }
}
