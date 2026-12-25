package app.marthasit

import java.io.File
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** What a file shared is taken for: `./gradlew :app:testDebugUnitTest`. */
class SharedFileKindTest {
    private val pdf = "%PDF-1.7\n".toByteArray()
    private val zip = byteArrayOf(0x50, 0x4B, 3, 4, 20, 0)
    private val ole = byteArrayOf(0xD0.toByte(), 0xCF.toByte(), 0x11, 0xE0.toByte(), 0xA1.toByte(), 0xB1.toByte(), 0x1A, 0xE1.toByte())
    private val any = "application/octet-stream"

    private fun look(name: String?, type: String?, head: ByteArray?) = look(name, type) { head }

    private fun zipped(part: String): File = File.createTempFile("shared", null).apply {
        deleteOnExit()
        ZipOutputStream(outputStream()).use {
            it.putNextEntry(ZipEntry("[Content_Types].xml"))
            it.putNextEntry(ZipEntry(part))
        }
    }

    @Test
    fun byItsNameWhenTheTypeSaysNothing() {
        assertEquals(SharedLook.Kind(SharedFileKind.XLSX), look("服事表.XLSX", any, zip))
        assertEquals(SharedLook.Kind(SharedFileKind.DOC), look("a.b.doc", null, ole))
        assertEquals(SharedLook.Kind(SharedFileKind.PDF), look("服事表.pdf", any, pdf))
    }

    @Test
    fun byItsTypeWhenTheNameSaysNothing() {
        assertEquals(SharedLook.Kind(SharedFileKind.XLS), look("content", "application/vnd.ms-excel", ole))
        assertEquals(SharedLook.Kind(SharedFileKind.DOCX), look(null, SharedFileKind.DOCX.type, zip))
    }

    @Test
    fun aPdfIsOneWhateverItIsCalled() {
        assertEquals(SharedLook.Kind(SharedFileKind.PDF), look("content", any, pdf))
        // Readers look for the header in the first 1024 bytes.
        assertEquals(SharedLook.Kind(SharedFileKind.PDF), look("a.pdf", null, ByteArray(500) + pdf))
    }

    @Test
    fun aWorkbookWithAPasswordIsStillOne() {
        assertEquals(SharedLook.Kind(SharedFileKind.XLSX), look("a.xlsx", null, ole))
    }

    @Test
    fun notWhatItSaysOrNotThere() {
        assertEquals(SharedLook.Broken, look("a.pdf", "application/pdf", "<html>".toByteArray()))
        assertEquals(SharedLook.Broken, look("a.xls", null, "<html>".toByteArray()))
        assertEquals(SharedLook.Broken, look("a.xls", null, null))
    }

    @Test
    fun othersAreNotTaken() {
        assertEquals(SharedLook.Other, look("流程.pptx", any, zip))
        assertEquals(SharedLook.Other, look("流程.ppt", any, ole))
        assertEquals(SharedLook.Other, look("app.apk", any, zip))
        assertEquals(SharedLook.Other, look("notes.txt", "text/plain", "hello".toByteArray()))
        assertEquals(SharedLook.Other, look("photo.jpg", "image/jpeg", byteArrayOf(-1, -40, -1)))
    }

    @Test
    fun nothingSaysWhatAZippedOneIs() {
        for (type in listOf(any, null)) {
            assertEquals(SharedLook.Zipped, look("服事表", type, zip))
            assertEquals(SharedLook.Zipped, look(null, type, zip))
        }
        assertEquals(SharedLook.Other, look("服事表", any, ole))
        assertEquals(SharedLook.Other, look("服事表", any, "hello".toByteArray()))
        assertEquals(SharedLook.Other, look("服事表", any, null))
        assertEquals(SharedLook.Other, look("服事表", "application/vnd.android.package-archive", zip))
    }

    @Test
    fun aDotInANameIsNotAlwaysAnExtension() {
        for (name in listOf("2026.12 服事表", "12.服事表", "a.document", "服事表.")) {
            assertEquals(name, SharedLook.Zipped, look(name, any, zip))
        }
        assertEquals("2026.12 服事表.xlsx", SharedFileKind.XLSX.named("2026.12 服事表"))
        // An extension, and not one of them.
        for (name in listOf("a.7z", "流程.PPTX", "a.numbe")) assertEquals(name, SharedLook.Other, look(name, any, zip))
    }

    @Test
    fun anImageIsNotOpened() {
        val opened: () -> ByteArray? = { throw AssertionError("opened") }
        assertEquals(SharedLook.Other, look("IMG_1.jpg", "image/jpeg", opened))
        assertEquals(SharedLook.Other, look(null, "image/png", opened))
        // Called a file: looked at all the same.
        assertEquals(SharedLook.Kind(SharedFileKind.PDF), look("服事表.pdf", "image/jpeg", pdf))
    }

    @Test
    fun zippedByWhatIsInIt() {
        assertEquals(SharedFileKind.DOCX, zippedKind(zipped("word/document.xml")))
        assertEquals(SharedFileKind.XLSX, zippedKind(zipped("xl/workbook.xml")))
        assertNull(zippedKind(zipped("ppt/presentation.xml")))
        assertNull(zippedKind(File.createTempFile("shared", null).apply { writeText("PK") }))
    }

    @Test
    fun itsNameEndsAsItsKind() {
        assertEquals("服事表.xlsx", SharedFileKind.XLSX.named("服事表.xlsx"))
        assertEquals("服事表.XLSX", SharedFileKind.XLSX.named("服事表.XLSX"))
        assertEquals("content.pdf", SharedFileKind.PDF.named("content"))
        assertEquals("file.doc", SharedFileKind.DOC.named(null))
        assertEquals("file.doc", SharedFileKind.DOC.named("  "))
    }

    @Test
    fun aPdfMayBeTwiceAsBig() {
        assertEquals(20 * 1024 * 1024, SharedFileKind.PDF.most)
        assertEquals(10 * 1024 * 1024, SharedFileKind.XLS.most)
    }
}
