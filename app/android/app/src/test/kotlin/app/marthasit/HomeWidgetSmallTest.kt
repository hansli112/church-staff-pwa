package app.marthasit

import app.marthasit.HomeWidgetSmall.Line
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** The small home-screen widget's lines, at 158 × 158 less its margins, as HomeWidgetSmallTests in RunnerTests.swift. */
class HomeWidgetSmallTest {
    /** A letter is half as wide as a character, lines are 1.2 high. */
    private val measure = TextMeasure { text, size, _, width ->
        val words = text.split(' ')
        fun wide(s: String) = s.sumOf { if (it.code < 0x2000) 0.5 else 1.0 }.toFloat() * size
        TextMeasure.Measured(
            maxOf(1, kotlin.math.ceil(wide(text) / width).toInt()), size * 1.2f,
            words.none { w -> w.all { it.code < 0x2000 } && wide(w) > width })
    }

    private fun day(vararg duties: String, title: String = "青年崇拜", who: String? = null, second: String = "5 天後") = HomeWidgetShown.Day(
        title = title, duties = duties.toList(), who = who, link = "", number = "21", month = "11月",
        first = "11月21日 週六", second = second, isToday = false, countdown = "5 天後", line = "",
        others = "另有 ${duties.size - 1} 項", spoken = "")

    private fun fit(day: HomeWidgetShown.Day, church: String? = null, scale: Float = 1f) =
        HomeWidgetSmall.fit(day, church, 126f, 126f, scale, measure)

    private fun lines(small: HomeWidgetSmall) =
        listOfNotNull(small.church, small.first, small.second, small.others, small.title) + small.duties

    private fun height(small: HomeWidgetSmall) =
        lines(small).map { minOf(measure.of(it.text, it.size, it.bold, 126f).lines, it.lines) * it.size * 1.2f }.sum()

    @Test
    fun whatIsServedIsTheLargestThatFits() {
        assertEquals(HomeWidgetSmall(
            null, Line("11月21日 週六", 17f, bold = true), Line("5 天後", 13f),
            listOf(Line("敬拜主領", 30f, bold = true)), null, Line("青年崇拜", 14f, 2)), fit(day("敬拜主領")))
        assertEquals(listOf(Line("敬拜主領人", 24f, bold = true)), fit(day("敬拜主領人")).duties)
        assertEquals(listOf(Line("投影直播與音控支援", 22f, 2, true)), fit(day("投影直播與音控支援")).duties)
    }

    @Test
    fun aLongWordIsNotBroken() {
        assertEquals(listOf(Line("Lobpreisleitung", 16f, 2, true)), fit(day("Lobpreisleitung")).duties)
    }

    @Test
    fun twoEachOnALineAndMoreAreCounted() {
        assertEquals(listOf(Line("敬拜主領", 22f, bold = true), Line("司琴", 22f, bold = true)), fit(day("敬拜主領", "司琴")).duties)
        assertEquals(listOf(Line("敬拜主領", 22f, bold = true)), fit(day("敬拜主領", "司琴", "招待")).duties)
        assertEquals(Line("另有 2 項", 15f, bold = true), fit(day("敬拜主領", "司琴", "招待")).others)
        assertEquals(null, fit(day("敬拜主領", "司琴")).others)
        val small = fit(day("司琴", "投影直播與音控支援"))
        assertEquals("司琴" to "另有 1 項", small.duties.single().text to small.others?.text)
    }

    @Test
    fun noDutyNamedItIsTheService() {
        val small = fit(day())
        assertEquals("青年崇拜", small.duties.single().text)
        assertEquals(null, small.title)
    }

    @Test
    fun tooHighTheServiceGoesOnOneLine() {
        val small = fit(day("投影直播與音控支援", title = "兒童主日學暨青少年聯合崇拜", who = "歐陽小美歐陽小美", second = "歐陽小美歐陽小美 · 41 天後"))
        assertEquals(1, small.title!!.lines)
        assertEquals(2, small.second.lines)
        assertEquals(2, small.duties.single().lines)
        assertTrue("${height(small)}", height(small) <= 126)
    }

    @Test
    fun atAnyTextSizeItAllFits() {
        for (scale in listOf(0.85f, 1f, 1.3f, 2f)) {
            val small = fit(day("投影直播與音控支援", "司琴", title = "兒童主日學暨青少年聯合崇拜", who = "歐陽小美", second = "歐陽小美 · 41 天後"), "恩典之家", scale)
            assertTrue("$scale: ${height(small)}", height(small) <= 126)
        }
        assertEquals(39f, fit(day("司琴"), scale = 1.3f).duties.single().size, 0.01f)
    }

    @Test
    fun nothingIsUnder11AndNoNameIsCut() {
        val crowded = day("投影直播與音控支援", "司琴", "招待", title = "兒童主日學暨青少年聯合崇拜",
            who = "歐陽小美歐陽小美", second = "歐陽小美歐陽小美 · 41 天後")
        for (scale in listOf(0.5f, 0.85f, 1f, 1.3f, 2f)) {
            val small = fit(crowded, "竹溪恩典之家教會", scale)
            for (line in lines(small)) assertTrue("$scale: $line", line.size >= 11f)
            assertTrue("$scale: ${height(small)}", height(small) <= 126)
            assertTrue("$scale", measure.of(small.second.text, small.second.size, true, 126f).lines <= small.second.lines)
        }
    }

    @Test
    fun theLowestThereIsStillHoldsIt() {
        val small = HomeWidgetSmall.fit(day("投影直播與音控支援", "司琴", who = "歐陽小美歐陽小美",
            second = "歐陽小美歐陽小美 · 41 天後"), "恩典之家", 78f, 78f, 1f, measure)
        val height = lines(small).map { minOf(measure.of(it.text, it.size, it.bold, 78f).lines, it.lines) * it.size * 1.2f }.sum()
        assertTrue("$height $small", height <= 78 && lines(small).all { it.size >= 11f })
    }

    @Test
    fun tooHighTheChurchGoesBeforeTheRestIsSmall() {
        assertEquals("恩典之家", fit(day("司琴"), "恩典之家").church?.text)
        val small = fit(day("投影直播與音控支援", "司琴", "招待", title = "兒童主日學暨青少年聯合崇拜",
            who = "歐陽小美歐陽小美", second = "歐陽小美歐陽小美 · 41 天後"), "竹溪恩典之家教會")
        assertEquals(null, small.church)
        assertTrue("${small.duties}", small.duties.first().size >= 17f)
    }

    @Test
    fun aMessageIsNotUnder11Either() {
        fun fit(scale: Float, note: String? = "上次更新：12月28日") =
            HomeWidgetSmall.message("打開 App 更新服事", note, 134f, 94f, scale, measure)
        assertEquals(Line("打開 App 更新服事", 15f, 1, true) to Line("上次更新：12月28日", 12f), fit(1f))
        assertEquals(null, fit(1f, null).second)
        for (scale in listOf(0.5f, 1.4f, 2f)) {
            val (text, note) = fit(scale)
            assertTrue("$text $note", text.size >= 11f && note!!.size >= 11f && note.lines == 1)
        }
        // Too long for a line: on two, not cut nor smaller.
        val long = fit(1f, "Zuletzt aktualisiert: 28. Dezember").second!!
        assertTrue("$long", long.lines == 2 && long.size >= 11f)
    }
}
