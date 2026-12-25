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
import android.provider.OpenableColumns
import androidx.annotation.RequiresApi
import androidx.annotation.StringRes
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.io.InputStream
import java.util.concurrent.atomic.AtomicInteger
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sqrt

/**
 * Images, or one PDF, Word or Excel file, shared from another app, kept until
 * the import page has them (lib/state/shared_import.dart). One share at a time: a new one takes the
 * place of the last. In the cache, where the system may clear them.
 *
 * Kept as a folder named by when they were shared, how many more there were
 * than are taken, and how many could not be read. A file is in it as `file`,
 * its name in `name`. All of it off the main thread.
 */
class SharedImages(private val context: Context) {
    private val root get() = File(context.cacheDir, "shared_images")
    private val copies get() = SharedCopies(File(context.cacheDir, "shared_copying"))

    /** What became of images shared. */
    sealed interface Put {
        /** Kept, known to [clear] by when they were shared. */
        data class Kept(val at: Long) : Put

        /** None can be read, or there is no room: what to say of it. */
        data class Failed(@param:StringRes val why: Int) : Put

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
        copies.clear()
        // Read before the lock: another app may take its time to answer.
        // Why a file was not taken, said if there are no images either.
        var refused: Int? = null
        for (uri in uris.take(LOOKED_AT)) {
            when (val found = look(nameOf(uri), typeOf(uri)) { headOf(uri) }) {
                is SharedLook.Kind -> putFile(uri, found.kind, uris.size - 1, turn, wanted)?.let { return it }
                SharedLook.Zipped -> when (val put = putFile(uri, null, uris.size - 1, turn, wanted)) {
                    // Zipped, but neither Word nor Excel.
                    null -> Unit
                    is Put.Failed -> refused = refused ?: put.why
                    else -> return put
                }
                SharedLook.Broken -> refused = refused ?: R.string.share_file_unreadable
                SharedLook.Other -> Unit
            }
        }
        val images = mutableListOf<ByteArray>()
        var unreadable = 0
        for (uri in uris.take(TRIES)) {
            if (images.size == MOST) break
            read(uri)?.let { images += it } ?: unreadable++
        }
        if (images.isEmpty()) {
            return Put.Failed(
                when {
                    refused != null -> refused
                    uris.any { typeOf(it)?.startsWith("image/") != false } -> R.string.share_unreadable
                    else -> R.string.share_unsupported
                }
            )
        }
        val extra = uris.size - images.size - unreadable
        return keep(turn, wanted, extra, unreadable, R.string.share_unreadable) { making ->
            images.forEachIndexed { i, image -> File(making, "$i.jpg").writeBytes(image) }
        }
    }

    /**
     * Copies the file at [uri], never holding all of it. [looks]: what it is
     * by the start of it; null: zipped, and answered null if it is none of
     * them.
     */
    private fun putFile(uri: Uri, looks: SharedFileKind?, extra: Int, turn: Int, wanted: () -> Boolean): Put? =
        try {
            copies.use(turn) { copy ->
                if (!copyTo(copy, uri, looks?.most ?: OFFICE_BYTES)) {
                    return@use Put.Failed(
                        if (looks == SharedFileKind.PDF) R.string.share_pdf_too_large
                        else R.string.share_office_too_large
                    )
                }
                // What is in a zipped one says which it is, whatever its name.
                val zipped = copy.inputStream().use { it.read() } == 'P'.code
                val kind = (if (zipped) zippedKind(copy) else looks)
                    ?: return@use looks?.let { Put.Failed(R.string.share_file_unreadable) }
                val name = kind.named(nameOf(uri))
                keep(turn, wanted, extra, 0, R.string.share_file_unreadable) { making ->
                    if (!copy.renameTo(File(making, FILE))) throw IOException()
                    File(making, NAME).writeText(name)
                }
            }
        } catch (_: Exception) {
            // Gone, not shared after all, or no room left.
            Put.Failed(R.string.share_file_unreadable)
        }

    /** False: there is more than [most] of it. */
    private fun copyTo(copy: File, uri: Uri, most: Int): Boolean {
        var size = 0L
        open(uri).use { from ->
            copy.outputStream().use { to ->
                val part = ByteArray(64 * 1024)
                while (true) {
                    val read = from.read(part)
                    if (read < 0) return true
                    size += read
                    if (size > most) return false
                    to.write(part, 0, read)
                }
            }
        }
    }

    /** Puts what [fill] writes in place of what was kept before. */
    private fun keep(
        turn: Int, wanted: () -> Boolean, extra: Int, unreadable: Int, @StringRes failed: Int, fill: (File) -> Unit,
    ): Put =
        synchronized(lock) {
            // Reading took a while: asked only now, right before the others go.
            if (turn < kept || !wanted()) return Put.Late
            val making = File(root, MAKING)
            try {
                making.deleteRecursively()
                if (!making.mkdirs()) return Put.Failed(failed)
                fill(making)
                root.listFiles()?.forEach { if (it != making) it.deleteRecursively() }
                val at = System.currentTimeMillis()
                if (!making.renameTo(File(root, "$at-$extra-$unreadable"))) return Put.Failed(failed)
                kept = turn
                Put.Kept(at)
            } catch (_: IOException) {
                // No room left.
                Put.Failed(failed)
            } finally {
                // Nothing half made is left behind; renamed, it is not there.
                making.deleteRecursively()
            }
        }

    /** Those kept, as the channel `martha/shared_images` answers. */
    fun waiting(): Map<String, Any>? = synchronized(lock) {
        // Asked as the app starts.
        copies.clear()
        // Made under the same lock: still there, the app was killed half way.
        File(root, MAKING).deleteRecursively()
        val folder = root.listFiles()?.firstOrNull() ?: return null
        val (at, extra, unreadable) = folder.name.split('-').map { it.toLongOrNull() ?: 0L }.plus(listOf(0L, 0L, 0L))
        val name = File(folder, NAME)
        if (name.exists()) {
            // Where it is, not what is in it: up to 20 MB.
            val file = mapOf("path" to File(folder, FILE).path, "name" to name.readText())
            return mapOf("at" to at, "extra" to extra, "file" to file)
        }
        mapOf(
            "at" to at,
            "extra" to extra,
            "unreadable" to unreadable,
            "images" to folder.listFiles().orEmpty().sortedBy { it.name }.map { it.readBytes() },
        )
    }

    /** Deletes those shared at [at], or any. */
    fun clear(at: Long?) {
        if (at == null) copies.clear()
        synchronized(lock) {
            root.listFiles()?.forEach {
                if (at == null || it.name.startsWith("$at-")) it.deleteRecursively()
            }
        }
    }

    /**
     * Whether [uri] is another app's to give. A file: address, or one of this
     * app's own providers, would have the app read its own files for someone
     * else.
     */
    private fun theirs(uri: Uri): Boolean {
        if (uri.scheme != ContentResolver.SCHEME_CONTENT) return false
        // An address can name a user before the authority: 10@authority.
        val authority = uri.authority?.substringAfterLast('@') ?: return false
        return context.packageManager.resolveContentProvider(authority, 0)?.packageName != context.packageName
    }

    private fun open(uri: Uri): InputStream {
        if (!theirs(uri)) throw IOException()
        return context.contentResolver.openInputStream(uri) ?: throw IOException()
    }

    /** What the other app calls the file; anything may go wrong in it. */
    private fun nameOf(uri: Uri): String? = if (!theirs(uri)) null else try {
        context.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use {
            if (it.moveToFirst()) it.getString(0) else null
        }
    } catch (_: Exception) {
        null
    } ?: uri.lastPathSegment?.substringAfterLast('/')

    private fun typeOf(uri: Uri): String? = if (!theirs(uri)) null else try {
        context.contentResolver.getType(uri)
    } catch (_: Exception) {
        null
    }

    /** The start of the file; null: it cannot be read. */
    private fun headOf(uri: Uri): ByteArray? = try {
        open(uri).use { from ->
            val head = ByteArray(HEAD_BYTES)
            var size = 0
            while (size < head.size) {
                val read = from.read(head, size, head.size - size)
                if (read < 0) break
                size += read
            }
            head.copyOf(size)
        }
    } catch (_: Exception) {
        null
    }

    /**
     * The image at [uri] as a JPEG the backend takes, or null. Only the
     * image itself is believed, never the name or type the other app gives
     * it.
     */
    private fun read(uri: Uri): ByteArray? {
        if (!theirs(uri)) return null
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

        /** The most looked at to find a file among them. */
        const val LOOKED_AT = 30

        const val FILE = "file"
        const val NAME = "name"

        const val WIDEST = 2400f
        const val PIXELS = 24_000_000f
    }
}
