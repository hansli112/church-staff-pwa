package app.marthasit

import android.content.ContentResolver
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ImageDecoder
import android.graphics.Matrix
import android.media.ExifInterface
import android.net.Uri
import android.os.Build
import androidx.annotation.RequiresApi
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.util.concurrent.atomic.AtomicInteger
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sqrt

/**
 * Images shared from another app, kept until the import page has them
 * (lib/state/shared_import.dart). One share at a time: a new one takes the
 * place of the last. In the cache, where the system may clear them.
 *
 * Kept as a folder named by when they were shared, how many more there were
 * than are taken, and how many could not be read. All of it off the main
 * thread.
 */
class SharedImages(private val context: Context) {
    private val root get() = File(context.cacheDir, "shared_images")

    /** What became of images shared. */
    sealed interface Put {
        /** Kept, known to [clear] by when they were shared. */
        data class Kept(val at: Long) : Put

        /** None can be read, or there is no room. */
        data object Failed : Put

        /** Not wanted any more, or images shared after them are kept. */
        data object Late : Put
    }

    /** The place of a share among all, taken as it arrives. */
    fun turn(): Int = turns.incrementAndGet()

    /**
     * Keeps the images of [uris], shared as the [turn]th, while still
     * [wanted]. Those kept before stay when these are not.
     */
    fun put(uris: List<Uri>, turn: Int, wanted: () -> Boolean): Put {
        // Read before the lock: another app may take its time to answer.
        val images = mutableListOf<ByteArray>()
        var unreadable = 0
        for (uri in uris.take(TRIES)) {
            if (images.size == MOST) break
            read(uri)?.let { images += it } ?: unreadable++
        }
        if (images.isEmpty()) return Put.Failed
        val extra = uris.size - images.size - unreadable
        return synchronized(lock) {
            // Reading took a while: asked only now, right before the others go.
            if (turn < kept || !wanted()) return Put.Late
            val making = File(root, MAKING)
            try {
                making.deleteRecursively()
                if (!making.mkdirs()) return Put.Failed
                images.forEachIndexed { i, image -> File(making, "$i.jpg").writeBytes(image) }
                root.listFiles()?.forEach { if (it != making) it.deleteRecursively() }
                val at = System.currentTimeMillis()
                if (!making.renameTo(File(root, "$at-$extra-$unreadable"))) return Put.Failed
                kept = turn
                Put.Kept(at)
            } catch (_: IOException) {
                // No room left.
                Put.Failed
            } finally {
                // Nothing half made is left behind; renamed, it is not there.
                making.deleteRecursively()
            }
        }
    }

    /** Those kept, as the channel `martha/shared_images` answers. */
    fun waiting(): Map<String, Any>? = synchronized(lock) {
        // Made under the same lock: still there, the app was killed half way.
        File(root, MAKING).deleteRecursively()
        val folder = root.listFiles()?.firstOrNull() ?: return null
        val (at, extra, unreadable) = folder.name.split('-').map { it.toLongOrNull() ?: 0L }.plus(listOf(0L, 0L, 0L))
        mapOf(
            "at" to at,
            "extra" to extra,
            "unreadable" to unreadable,
            "images" to folder.listFiles().orEmpty().sortedBy { it.name }.map { it.readBytes() },
        )
    }

    /** Deletes those shared at [at], or any. */
    fun clear(at: Long?) {
        synchronized(lock) {
            root.listFiles()?.forEach {
                if (at == null || it.name.startsWith("$at-")) it.deleteRecursively()
            }
        }
    }

    /**
     * The image at [uri] as a JPEG the backend takes, or null. Only the
     * image itself is believed, never the name or type the other app gives
     * it. A file: address, or one of this app's own providers, would have
     * the app read its own files for someone else.
     */
    private fun read(uri: Uri): ByteArray? {
        if (uri.scheme != ContentResolver.SCHEME_CONTENT) return null
        // An address can name a user before the authority: 10@authority.
        val authority = uri.authority?.substringAfterLast('@') ?: return null
        if (context.packageManager.resolveContentProvider(authority, 0)?.packageName == context.packageName) return null
        return try {
            val bitmap = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) decode(uri) else decodeOld(uri)
            bitmap?.let { jpeg(it) }
        } catch (_: Exception) {
            // Not an image, gone, or not shared after all.
            null
        } catch (_: OutOfMemoryError) {
            null
        }
    }

    @RequiresApi(Build.VERSION_CODES.P)
    private fun decode(uri: Uri): Bitmap =
        ImageDecoder.decodeBitmap(ImageDecoder.createSource(context.contentResolver, uri)) { decoder, info, _ ->
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            val scale = scaleFor(info.size.width, info.size.height)
            if (scale < 1) {
                decoder.setTargetSize(max(1, (info.size.width * scale).toInt()), max(1, (info.size.height * scale).toInt()))
            }
        }

    /** Android 8.1 and before, where turning it upright is left to us. */
    private fun decodeOld(uri: Uri): Bitmap? {
        fun <T> open(use: (java.io.InputStream) -> T): T =
            (context.contentResolver.openInputStream(uri) ?: throw IOException()).use(use)

        val turn = Matrix()
        when (open { ExifInterface(it) }.getAttributeInt(ExifInterface.TAG_ORIENTATION, 1)) {
            ExifInterface.ORIENTATION_ROTATE_90 -> turn.postRotate(90f)
            ExifInterface.ORIENTATION_ROTATE_180 -> turn.postRotate(180f)
            ExifInterface.ORIENTATION_ROTATE_270 -> turn.postRotate(270f)
        }
        val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        open { BitmapFactory.decodeStream(it, null, options) }
        if (options.outWidth <= 0 || options.outHeight <= 0) return null
        val scale = scaleFor(options.outWidth, options.outHeight)
        // The next power of two down, so never smaller than wanted.
        options.inSampleSize = Integer.highestOneBit(max(1, (1 / scale).toInt()))
        options.inJustDecodeBounds = false
        val bitmap = open { BitmapFactory.decodeStream(it, null, options) } ?: return null
        val rest = scaleFor(bitmap.width, bitmap.height)
        turn.postScale(rest, rest)
        return Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, turn, true)
    }

    /** As wide as photos chosen in the app are, and never too much to hold. */
    private fun scaleFor(width: Int, height: Int): Float =
        min(1f, min(WIDEST / width, sqrt(PIXELS / (width.toFloat() * height))))

    private fun jpeg(image: Bitmap): ByteArray? {
        // What is see-through turns black in a JPEG.
        var bitmap = if (image.hasAlpha()) onWhite(image) else image
        repeat(4) {
            for (quality in intArrayOf(85, 70, 50)) {
                val out = ByteArrayOutputStream()
                if (!bitmap.compress(Bitmap.CompressFormat.JPEG, quality, out)) return null
                if (out.size() <= BYTES) return out.toByteArray()
            }
            bitmap = Bitmap.createScaledBitmap(bitmap, max(1, bitmap.width * 7 / 10), max(1, bitmap.height * 7 / 10), true)
        }
        return null
    }

    private fun onWhite(image: Bitmap): Bitmap {
        val bitmap = Bitmap.createBitmap(image.width, image.height, Bitmap.Config.ARGB_8888)
        Canvas(bitmap).apply {
            drawColor(Color.WHITE)
            drawBitmap(image, 0f, 0f, null)
        }
        return bitmap
    }

    private companion object {
        val lock = Any()
        val turns = AtomicInteger()

        /** The turn of the last kept. Under [lock]. */
        var kept = 0
        const val MAKING = "making"

        // As the backend takes them (functions/src/photo.ts).
        const val MOST = 3
        const val BYTES = 2_097_152

        /** The most addresses tried for them, when many cannot be read. */
        const val TRIES = 10

        const val WIDEST = 2400f
        const val PIXELS = 24_000_000f
    }
}
