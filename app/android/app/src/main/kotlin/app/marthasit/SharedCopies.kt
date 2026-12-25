package app.marthasit

import java.io.File

/**
 * Files shared from another app, on their way in: each in [folder], theirs
 * alone, until it is kept or refused. One the app was killed in the middle
 * of stays there until [clear].
 */
class SharedCopies(private val folder: File) {
    /** [copy] with the file to copy the [turn]th share to, deleted after it. */
    fun <T> use(turn: Int, copy: (File) -> T): T {
        val file = File(folder, "$turn")
        synchronized(under) {
            under += file
            folder.mkdirs()
        }
        try {
            return copy(file)
        } finally {
            synchronized(under) {
                file.delete()
                under -= file
            }
        }
    }

    /** Deletes those left, not those being copied. */
    fun clear() {
        synchronized(under) {
            folder.listFiles()?.forEach { if (it !in under) it.delete() }
        }
    }

    private companion object {
        /** Those being copied, by anyone in the app. */
        val under = mutableSetOf<File>()
    }
}
