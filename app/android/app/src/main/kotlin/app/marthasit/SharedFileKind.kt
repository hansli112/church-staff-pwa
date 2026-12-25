package app.marthasit

import java.io.File
import java.io.IOException
import java.util.zip.ZipFile

/** The files a roster is read from, as lib/domain/roster_file.dart has them. */
enum class SharedFileKind(val extension: String, val type: String, val most: Int) {
    PDF("pdf", "application/pdf", PDF_BYTES),
    DOCX("docx", "application/vnd.openxmlformats-officedocument.wordprocessingml.document", OFFICE_BYTES),
    DOC("doc", "application/msword", OFFICE_BYTES),
    XLSX("xlsx", "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", OFFICE_BYTES),
    XLS("xls", "application/vnd.ms-excel", OFFICE_BYTES);

    /** [name], ending as the app knows this kind by. */
    fun named(name: String?): String {
        val given = name?.trim().orEmpty().ifEmpty { "file" }
        return if (extensionOf(given) == extension) given else "$given.$extension"
    }
}

// As the backend takes them (functions/src/photo.ts).
const val PDF_BYTES = 20_971_520
const val OFFICE_BYTES = 10_485_760

/** As much of a file as [look] needs. */
const val HEAD_BYTES = 1024

/** What a file shared looks to be. */
sealed interface SharedLook {
    data class Kind(val kind: SharedFileKind) : SharedLook

    /** Said to be one of them, but not, or it cannot be read. */
    data object Broken : SharedLook

    /** Zipped, and nothing says as what: [zippedKind] does, once copied. */
    data object Zipped : SharedLook

    /** None of them: an image, or something the app does not take. */
    data object Other : SharedLook
}

/**
 * What the file called [name] is, by the first bytes of it ([open]; null: it
 * cannot be read), and by its name, or else the [type] the other app gives.
 * An image, and not called one of them, is not opened.
 */
fun look(name: String?, type: String?, open: () -> ByteArray?): SharedLook {
    val kinds = SharedFileKind.entries
    val extension = extensionOf(name.orEmpty())
    val called = kinds.firstOrNull { it.extension == extension }
    if (called == null && type?.startsWith("image/") == true) return SharedLook.Other
    val said = called ?: kinds.firstOrNull { it.type == type }
    val head = open()
    if (head != null && head.has("%PDF-".toByteArray())) return SharedLook.Kind(SharedFileKind.PDF)
    if (said == null) {
        val untold = extension.isEmpty() && (type == null || type == ANY)
        return if (untold && head?.startsWith(ZIP) == true) SharedLook.Zipped else SharedLook.Other
    }
    val opens = head != null && when (said) {
        SharedFileKind.PDF -> false
        SharedFileKind.DOC, SharedFileKind.XLS -> head.startsWith(OLE)
        // An older file around it: one with a password.
        SharedFileKind.DOCX, SharedFileKind.XLSX -> head.startsWith(ZIP) || head.startsWith(OLE)
    }
    return if (opens) SharedLook.Kind(said) else SharedLook.Broken
}

/** Which of the zipped kinds [file] is by its parts, or null. */
fun zippedKind(file: File): SharedFileKind? = try {
    ZipFile(file).use { zip ->
        zip.entries().asSequence().firstNotNullOfOrNull {
            when {
                it.name.startsWith("word/") -> SharedFileKind.DOCX
                it.name.startsWith("xl/") -> SharedFileKind.XLSX
                else -> null
            }
        }
    }
} catch (_: IOException) {
    null
}

/** What an app says of a file it does not know. */
private const val ANY = "application/octet-stream"
private val ZIP = byteArrayOf(0x50, 0x4B, 3, 4)
private val OLE = intArrayOf(0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1).map { it.toByte() }.toByteArray()

private val EXTENSION = Regex("[A-Za-z0-9]{1,5}")

/** What [name] ends in, or empty: the dot in 「2026.12 服事表」 begins none. */
private fun extensionOf(name: String) =
    name.substringAfterLast('.', "").takeIf { EXTENSION.matches(it) }.orEmpty().lowercase()

private fun ByteArray.startsWith(start: ByteArray) = size >= start.size && start.indices.all { this[it] == start[it] }

private fun ByteArray.has(part: ByteArray) =
    (0..size - part.size).any { at -> part.indices.all { this[at + it] == part[it] } }
