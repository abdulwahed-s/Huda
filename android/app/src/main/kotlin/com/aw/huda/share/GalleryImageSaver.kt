package com.aw.huda.share

import android.Manifest
import android.app.Activity
import android.app.WallpaperManager
import android.content.Intent
import android.content.ClipData
import android.content.ClipboardManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import androidx.core.content.FileProvider
import android.content.ContentValues
import android.content.pm.PackageManager
import android.media.MediaScannerConnection
import android.os.Build
import android.os.Environment
import android.os.PersistableBundle
import android.provider.MediaStore
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.io.ByteArrayOutputStream
import java.io.IOException

/**
 * The "Save image" action of the share sheets (`ShareImageSaver` in Dart):
 * `saveImage` with `{bytes: PNG, name: file name without extension}` puts the
 * image in `Pictures/Huda` and returns `true`.
 *
 * Android 10+ inserts into MediaStore, which needs no permission. Android 7-9
 * writes the file itself, so it asks for WRITE_EXTERNAL_STORAGE first
 * (declared with maxSdkVersion 28); a refusal is a `PERMISSION_DENIED` error.
 */
class GalleryImageSaver(host: Activity) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL_NAME = "com.aw.huda/gallery"
        const val PERMISSION_REQUEST_CODE = 0x6A11
        private const val ALBUM = "Huda"
        private const val CLIP_KEY = "com.aw.huda.clip"
        private const val CLIP_PREFIX = "page-clip-"
        private const val MAX_CLIPS = 8
        // Main thread only. A replacement Activity can attach during an IO job.
        private var writing = false
    }

    private val context = host.applicationContext
    private var activity: Activity? = host
    private var pending: Pending? = null

    private fun currentActivity() = activity?.takeUnless { it.isFinishing || it.isDestroyed }

    fun detach() {
        activity = null
        val request = pending
        pending = null
        request?.result?.error("SAVE_FAILED", null, null)
        val video = pendingVideo
        pendingVideo = null
        video?.result?.error("SAVE_FAILED", null, null)
    }

    private class Pending(val bytes: ByteArray, val name: String, val result: MethodChannel.Result)

    private class PendingVideo(val file: File, val name: String, val result: MethodChannel.Result)
    private var pendingVideo: PendingVideo? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "displaySize") {
            result.success(displayDimensions())
            return
        }
        if (call.method == "capabilities") {
            result.success(mapOf(
                "copyImage" to canCopy(),
                "setWallpaper" to runCatching { wallpaper()?.isWallpaperSupported == true }
                    .getOrDefault(false),
            ))
            return
        }
        if (call.method == "copyImage" || call.method == "setWallpaper") {
            writeImage(call, result)
            return
        }
        if (call.method == "shareVideos") {
            val host = currentActivity() ?: return result.error("SHARE_FAILED", null, null)
            try {
                val uris = call.argument<List<String>>("paths").orEmpty().mapTo(ArrayList()) {
                    val file = File(it)
                    require(file.isFile && file.extension == "mp4")
                    FileProvider.getUriForFile(context, authority, file)
                }
                val multiple = uris.size > 1
                val send = Intent(if (multiple) Intent.ACTION_SEND_MULTIPLE else Intent.ACTION_SEND).apply {
                    type = "video/mp4"
                    clipData = ClipData("Huda", arrayOf(type!!), ClipData.Item(uris.first())).apply {
                        for (i in 1 until uris.size) addItem(ClipData.Item(uris[i]))
                    }
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    if (multiple) putParcelableArrayListExtra(Intent.EXTRA_STREAM, uris)
                    else putExtra(Intent.EXTRA_STREAM, uris.first())
                    putExtra(Intent.EXTRA_SUBJECT, call.argument<String>("subject"))
                }
                host.startActivity(Intent.createChooser(send, null))
                result.success(null)
            } catch (e: Exception) {
                result.error("SHARE_FAILED", e.message, null)
            }
            return
        }
        if (call.method == "playVideo") {
            val host = currentActivity() ?: return result.error("PLAY_FAILED", null, null)
            try {
                val file = File(call.argument<String>("path").orEmpty())
                require(file.isFile && file.extension == "mp4")
                // The device's own player, with read access to this file only.
                host.startActivity(
                    Intent(Intent.ACTION_VIEW)
                        .setDataAndType(FileProvider.getUriForFile(context, authority, file), "video/mp4")
                        .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                )
                result.success(true)
            } catch (e: Exception) {
                // No player installed (ActivityNotFoundException), or the file is gone.
                result.error("PLAY_FAILED", e.message, null)
            }
            return
        }
        if (call.method == "saveVideo") {
            saveVideoCall(call, result)
            return
        }
        if (call.method != "saveImage") {
            result.notImplemented()
            return
        }
        val bytes = call.argument<ByteArray>("bytes")
        val name = call.argument<String>("name")?.let(::sanitize)
        if (bytes == null || bytes.isEmpty() || name.isNullOrEmpty()) {
            result.error("INVALID_ARGUMENTS", "saveImage needs bytes and a name.", null)
            return
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q &&
            context.checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            // One request at a time: a second tap while the dialog is up fails.
            if (pending != null || pendingVideo != null) {
                result.error("BUSY", "A save is already waiting for permission.", null)
                return
            }
            val host = currentActivity() ?: return result.error("SAVE_FAILED", null, null)
            pending = Pending(bytes, name, result)
            host.requestPermissions(
                arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE),
                PERMISSION_REQUEST_CODE,
            )
            return
        }
        save(bytes, name, result)
    }

    private val authority get() = "${context.packageName}.clipboard.images"
    private val directory get() = File(context.cacheDir, "clipboard-images")

    private fun canCopy() = runCatching {
        val probe = FileProvider.getUriForFile(context, authority, File(directory, "probe.png"))
        currentActivity()?.getSystemService(ClipboardManager::class.java) != null &&
            context.contentResolver.getType(probe) == "image/png"
    }.getOrDefault(false)

    private fun wallpaper(): WallpaperManager? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N)
            context.getSystemService(WallpaperManager::class.java) else null

    private fun writeImage(call: MethodCall, result: MethodChannel.Result) {
        val bytes = call.argument<ByteArray>("bytes")
        if (bytes == null || bytes.isEmpty()) {
            result.error("decode", null, null)
            return
        }
        val copy = call.method == "copyImage"
        if (writing || (copy && currentActivity()?.hasWindowFocus() != true)) {
            result.error("busy", null, null)
            return
        }
        if (copy && !canCopy()) return result.error("unsupported", null, null)
        writing = true
        CoroutineScope(Dispatchers.IO).launch {
            val error = try {
                val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
                if (bounds.outMimeType != "image/png" || bounds.outWidth <= 0 ||
                    bounds.outHeight <= 0 || bounds.outWidth.toLong() * bounds.outHeight > 32000000
                ) "decode"
                else if (copy) copyImage(bytes)
                else setWallpaper(call, bytes)
            } catch (_: SecurityException) {
                "denied"
            } catch (_: IOException) {
                "write"
            } catch (_: OutOfMemoryError) {
                "decode"
            } catch (_: Exception) {
                "unconfirmed"
            }
            withContext(Dispatchers.Main) {
                writing = false
                when (error) {
                    null -> result.success(true)
                    "resized" -> result.error(error, null, displayDimensions())
                    else -> result.error(error, null, null)
                }
            }
        }
    }

    private suspend fun copyImage(bytes: ByteArray): String? {
        val folder = directory
        folder.mkdirs()
        // Repeated lost readbacks can leave several possible active files.
        // At the limit consult only our metadata, never the previous content.
        val existing = clipFiles(folder)
        if (existing.size >= MAX_CLIPS) {
            val activeName = withContext(Dispatchers.Main) {
                val host = currentActivity()?.takeIf { it.hasWindowFocus() }
                    ?: return@withContext null
                val description = host.getSystemService(ClipboardManager::class.java)
                    ?.primaryClipDescription ?: return@withContext null
                if (description.hasMimeType("image/png")) description.extras?.getString(CLIP_KEY)
                else ""
            }
            if (activeName != null) {
                trimClips(folder, activeName)
                if (clipFiles(folder).size >= MAX_CLIPS) return "busy"
            } else if (existing.count { it.name.startsWith(CLIP_PREFIX) } >= MAX_CLIPS) {
                // Unmarked legacy clips must survive until a confirmed replacement.
                return "busy"
            }
        }
        val file = File.createTempFile(CLIP_PREFIX, ".png", folder)
        var attempted = false
        try {
            file.writeBytes(bytes)
            val uri = FileProvider.getUriForFile(context, authority, file)
            val clip = ClipData.newUri(context.contentResolver, "Huda", uri)
            if (!clip.description.hasMimeType("image/png")) return "unsupported"
            clip.description.extras = PersistableBundle().apply { putString(CLIP_KEY, file.name) }
            return withContext(Dispatchers.Main) {
                val host = currentActivity()?.takeIf { it.hasWindowFocus() }
                    ?: return@withContext "busy"
                val clipboard = host.getSystemService(ClipboardManager::class.java)
                    ?: return@withContext "unsupported"
                // Once the binder call starts a lost reply need not mean failure.
                attempted = true
                clipboard.setPrimaryClip(clip)
                val active = clipboard.primaryClip
                if (active != null && active.itemCount == 1 && active.getItemAt(0).uri == uri &&
                    active.description.hasMimeType("image/png")
                ) null else "unconfirmed"
            }.also { error ->
                if (error == null) runCatching { trimClips(folder, file.name) }
            }
        } finally {
            if (!attempted) file.delete()
        }
    }

    private fun clipFiles(folder: File) = folder.listFiles().orEmpty()
        .filter { it.name.startsWith("page-") && it.extension == "png" }

    private fun trimClips(folder: File, activeName: String) {
        clipFiles(folder).filterNot { it.name == activeName }
            .sortedByDescending { it.lastModified() }.drop(3).forEach { it.delete() }
    }

    private fun displayDimensions() = runCatching {
        displaySize()?.let { mapOf("width" to it.x, "height" to it.y) }
    }.getOrNull()

    @Suppress("DEPRECATION")
    private fun displaySize(): android.graphics.Point? {
        val window = currentActivity()?.windowManager ?: return null
        // Use the full display even when Huda only occupies one pane.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val bounds = window.maximumWindowMetrics.bounds
            return android.graphics.Point(bounds.width(), bounds.height())
        }
        return android.graphics.Point().also { window.defaultDisplay.getRealSize(it) }
    }

    private suspend fun setWallpaper(call: MethodCall, bytes: ByteArray): String? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) return "unsupported"
        val manager = wallpaper() ?: return "unsupported"
        if (!manager.isWallpaperSupported) return "unsupported"
        if (!manager.isSetWallpaperAllowed) return "policy"
        val which = when (call.argument<Int>("which")) {
            WallpaperManager.FLAG_SYSTEM -> WallpaperManager.FLAG_SYSTEM
            WallpaperManager.FLAG_LOCK -> WallpaperManager.FLAG_LOCK
            (WallpaperManager.FLAG_SYSTEM or WallpaperManager.FLAG_LOCK) ->
                WallpaperManager.FLAG_SYSTEM or WallpaperManager.FLAG_LOCK
            else -> return "invalid_arguments"
        }
        val size = withContext(Dispatchers.Main) { displaySize() } ?: return "busy"
        if (size.x != call.argument<Int>("width") || size.y != call.argument<Int>("height"))
            return "resized"
        val ground = call.argument<Number>("ground")?.toInt() ?: return "invalid_arguments"
        if (size.x <= 0 || size.y <= 0 || size.x.toLong() * size.y > 32000000) return "decode"
        val source = BitmapFactory.decodeByteArray(bytes, 0, bytes.size) ?: return "decode"
        val output = Bitmap.createBitmap(size.x, size.y, Bitmap.Config.ARGB_8888)
        val stream = ByteArrayOutputStream()
        try {
            val scale = minOf(size.x.toFloat() / source.width, size.y.toFloat() / source.height)
            val dx = (size.x - source.width * scale) / 2
            val dy = (size.y - source.height * scale) / 2
            Canvas(output).apply {
                drawColor(ground or android.graphics.Color.BLACK)
                drawBitmap(source, null, RectF(dx, dy, size.x - dx, size.y - dy),
                    Paint(Paint.FILTER_BITMAP_FLAG))
            }
            if (!output.compress(Bitmap.CompressFormat.PNG, 100, stream)) return "write"
        } finally {
            source.recycle()
            output.recycle()
        }
        if (size != withContext(Dispatchers.Main) { displaySize() }) return "resized"
        if (!manager.isSetWallpaperAllowed) return "policy"
        val id = stream.toByteArray().inputStream().use {
            manager.setStream(it, null, false, which)
        }
        return when {
            id > 0 -> null
            id == 0 -> "zero"
            else -> "unconfirmed"
        }
    }

    /** Forwarded from `MainActivity.onRequestPermissionsResult`. */
    fun onPermissionResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != PERMISSION_REQUEST_CODE) return false
        pendingVideo?.let { video ->
            pendingVideo = null
            if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
                saveVideo(video.file, video.name, video.result)
            } else {
                video.result.error("PERMISSION_DENIED", "Storage permission was refused.", null)
            }
            return true
        }
        val request = pending ?: return true
        pending = null
        if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
            save(request.bytes, request.name, request.result)
        } else {
            request.result.error("PERMISSION_DENIED", "Storage permission was refused.", null)
        }
        return true
    }

    private fun save(bytes: ByteArray, name: String, result: MethodChannel.Result) {
        CoroutineScope(Dispatchers.IO).launch {
            val error = runCatching {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    saveToMediaStore(bytes, name)
                } else {
                    saveToFile(bytes, name, context)
                }
            }.exceptionOrNull()
            withContext(Dispatchers.Main) {
                if (error == null) {
                    result.success(true)
                } else {
                    android.util.Log.e("GalleryImageSaver", "save failed", error)
                    result.error("SAVE_FAILED", error.message, null)
                }
            }
        }
    }

    private fun saveToMediaStore(bytes: ByteArray, name: String) {
        val resolver = context.contentResolver
        val values = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, "$name.png")
            put(MediaStore.Images.Media.MIME_TYPE, "image/png")
            put(MediaStore.Images.Media.RELATIVE_PATH, "${Environment.DIRECTORY_PICTURES}/$ALBUM")
            put(MediaStore.Images.Media.IS_PENDING, 1)
        }
        val collection = MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        val uri = resolver.insert(collection, values)
            ?: throw IllegalStateException("MediaStore refused the image.")
        try {
            resolver.openOutputStream(uri)?.use { it.write(bytes) }
                ?: throw IllegalStateException("Could not open the image for writing.")
            values.clear()
            values.put(MediaStore.Images.Media.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
        } catch (e: Exception) {
            resolver.delete(uri, null, null)
            throw e
        }
    }

    @Suppress("DEPRECATION")
    private fun saveToFile(bytes: ByteArray, name: String, context: android.content.Context) {
        val directory = File(
            Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_PICTURES),
            ALBUM,
        )
        if (!directory.isDirectory && !directory.mkdirs()) {
            throw IllegalStateException("Could not create ${directory.path}.")
        }
        val file = uniqueFile(directory, name)
        file.writeBytes(bytes)
        MediaScannerConnection.scanFile(context, arrayOf(file.path), arrayOf("image/png"), null)
    }

    /** `name.png`, else `name (2).png` and so on, like the system does. */
    private fun uniqueFile(directory: File, name: String): File {
        var file = File(directory, "$name.png")
        var index = 2
        while (file.exists()) {
            file = File(directory, "$name ($index).png")
            index++
        }
        return file
    }

    /**
     * `saveVideo {path, name}`: copies a finished MP4 into `Movies/Huda`
     * (MediaStore Video on Android 10+; a file plus a media scan on 7–9, after
     * the same storage permission images ask for). `true` once written.
     */
    private fun saveVideoCall(call: MethodCall, result: MethodChannel.Result) {
        val file = call.argument<String>("path")?.let(::File)
        val name = call.argument<String>("name")?.let(::sanitize)
        if (file == null || !file.isFile || file.length() == 0L || name.isNullOrEmpty()) {
            result.error("INVALID_ARGUMENTS", "saveVideo needs an MP4 path and a name.", null)
            return
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q &&
            context.checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            if (pending != null || pendingVideo != null) {
                result.error("BUSY", "A save is already waiting for permission.", null)
                return
            }
            val host = currentActivity() ?: return result.error("SAVE_FAILED", null, null)
            pendingVideo = PendingVideo(file, name, result)
            host.requestPermissions(
                arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE),
                PERMISSION_REQUEST_CODE,
            )
            return
        }
        saveVideo(file, name, result)
    }

    private fun saveVideo(file: File, name: String, result: MethodChannel.Result) {
        CoroutineScope(Dispatchers.IO).launch {
            val error = runCatching {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    saveVideoToMediaStore(file, name)
                } else {
                    saveVideoToFile(file, name)
                }
            }.exceptionOrNull()
            withContext(Dispatchers.Main) {
                if (error == null) {
                    result.success(true)
                } else {
                    android.util.Log.e("GalleryImageSaver", "video save failed", error)
                    result.error("SAVE_FAILED", error.message, null)
                }
            }
        }
    }

    private fun saveVideoToMediaStore(file: File, name: String) {
        val resolver = context.contentResolver
        val values = ContentValues().apply {
            put(MediaStore.Video.Media.DISPLAY_NAME, "$name.mp4")
            put(MediaStore.Video.Media.MIME_TYPE, "video/mp4")
            put(MediaStore.Video.Media.RELATIVE_PATH, "${Environment.DIRECTORY_MOVIES}/$ALBUM")
            put(MediaStore.Video.Media.IS_PENDING, 1)
        }
        val collection = MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        val uri = resolver.insert(collection, values)
            ?: throw IllegalStateException("MediaStore refused the video.")
        try {
            resolver.openOutputStream(uri)?.use { out -> file.inputStream().use { it.copyTo(out) } }
                ?: throw IllegalStateException("Could not open the video for writing.")
            values.clear()
            values.put(MediaStore.Video.Media.IS_PENDING, 0)
            check(resolver.update(uri, values, null, null) == 1) {
                "MediaStore did not publish the video."
            }
        } catch (e: Exception) {
            resolver.delete(uri, null, null)
            throw e
        }
    }

    @Suppress("DEPRECATION")
    private fun saveVideoToFile(file: File, name: String) {
        val directory = File(
            Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MOVIES),
            ALBUM,
        )
        if (!directory.isDirectory && !directory.mkdirs()) {
            throw IllegalStateException("Could not create ${directory.path}.")
        }
        var target = File(directory, "$name.mp4")
        var index = 2
        while (target.exists()) {
            target = File(directory, "$name ($index).mp4")
            index++
        }
        // Reserve our own file so a failed copy never deletes another save.
        check(target.createNewFile()) { "Could not reserve the video file." }
        try {
            file.inputStream().use { input -> target.outputStream().use { input.copyTo(it) } }
        } catch (e: Exception) {
            target.delete()
            throw e
        }
        MediaScannerConnection.scanFile(context, arrayOf(target.path), arrayOf("video/mp4"), null)
    }

    private fun sanitize(name: String): String =
        name.replace(Regex("[\\\\/:*?\"<>|\\u0000-\\u001F]"), "_").trim().take(120)
}
