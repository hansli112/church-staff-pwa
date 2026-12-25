package app.marthasit

import java.io.File
import java.io.IOException
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

/** Files shared, on their way in. */
class SharedCopiesTest {
    private val cache = File.createTempFile("cache", null).apply {
        delete()
        mkdirs()
    }
    private val folder = File(cache, "shared_copying")
    private val copies = SharedCopies(folder)

    @After
    fun tidy() {
        cache.deleteRecursively()
    }

    @Test
    fun goneOnceDoneWith() {
        val copy = copies.use(1) {
            it.writeText("roster")
            assertEquals(folder, it.parentFile)
            it
        }
        assertFalse(copy.exists())
        assertThrows(IOException::class.java) {
            copies.use(2) {
                it.writeText("half")
                throw IOException()
            }
        }
        assertEquals(0, folder.list()!!.size)
    }

    @Test
    fun oneLeftByTheAppBeingKilledIsCleared() {
        folder.mkdirs()
        val left = File(folder, "1").apply { writeText("half") }
        val beside = File(cache, "other").apply { writeText("other") }
        copies.clear()
        assertFalse(left.exists())
        assertTrue(beside.exists())
    }

    @Test
    fun oneBeingCopiedStays() {
        folder.mkdirs()
        val left = File(folder, "1").apply { writeText("half") }
        copies.use(2) {
            it.writeText("roster")
            // From elsewhere in the app, which has its own.
            SharedCopies(folder).clear()
            assertTrue(it.exists())
        }
        assertFalse(left.exists())
    }

    @Test
    fun nothingThereIsNoError() {
        copies.clear()
        assertFalse(folder.exists())
    }
}
