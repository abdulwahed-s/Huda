package com.aw.huda.share

import android.content.res.AssetFileDescriptor
import android.net.Uri
import android.os.Bundle
import android.os.ParcelFileDescriptor
import androidx.core.content.FileProvider
import java.io.File
import java.io.IOException

class ClipboardImageProvider : FileProvider() {
    override fun getStreamTypes(uri: Uri, mimeTypeFilter: String): Array<String>? =
        if ((wantsPoster(mimeTypeFilter) || mimeTypeFilter == "*/*") && poster(uri) != null) arrayOf("image/png")
        else super.getStreamTypes(uri, mimeTypeFilter)

    override fun openTypedAssetFile(uri: Uri, mimeTypeFilter: String, opts: Bundle?): AssetFileDescriptor? {
        val cover = if (wantsPoster(mimeTypeFilter)) poster(uri) else null
        if (cover == null) return super.openTypedAssetFile(uri, mimeTypeFilter, opts)
        val fd = ParcelFileDescriptor.open(cover, ParcelFileDescriptor.MODE_READ_ONLY)
        return AssetFileDescriptor(fd, 0, AssetFileDescriptor.UNKNOWN_LENGTH)
    }

    private fun wantsPoster(filter: String) = filter == "image/*" || filter == "image/png"

    private fun poster(uri: Uri): File? {
        val parts = uri.pathSegments
        if (parts.size != 3 || parts[0] != "videos" ||
            !parts[1].matches(Regex("v[a-z0-9]+")) || !parts[2].endsWith(".mp4")) return null
        val app = context ?: return null
        val authority = uri.authority ?: return null
        return try {
            val root = File(app.cacheDir, "huda_video/out").canonicalFile
            val job = File(root, parts[1])
            val video = File(job, parts[2])
            val cover = File(job, "cover.png")
            if (job.canonicalFile != job || video.canonicalFile != video ||
                cover.canonicalFile != cover || !video.isFile || !cover.isFile ||
                FileProvider.getUriForFile(app, authority, video).encodedPath != uri.encodedPath) null
            else cover
        } catch (_: IOException) {
            null
        } catch (_: IllegalArgumentException) {
            null
        }
    }
}
