package app.marthasit

import java.time.ZonedDateTime
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** What the home-screen widget shows, on which day, as HomeWidgetDataTests in RunnerTests.swift. */
class HomeWidgetDataTest {
    /** As features/home/home_widget.dart writes it. */
    private fun data(services: String, church: String = "null") = """
        {"state":"services","message":"接下來沒有你的服事","zone":"Asia/Taipei","updated":"2026-12-28",
         "stale":{"message":"打開 App 更新服事","note":"上次更新：12月28日"},
         "church":{"id":"grace","name":$church},
         "text":{"today":"今天","tomorrow":"明天","inDays":"{days} 天後","separator":"、","moreDuties":"{names}等 {count} 項","otherDuties":"另有 {count} 項"},
         "services":[$services]}
    """

    private fun service(vararg days: String, title: String = "主日崇拜", duties: String = "\"司琴\"", who: String = "null") = """
        {"title":"$title","duties":[$duties],"who":$who,"link":"https://marthasit.com/c/grace?to=$title","days":[${
        days.joinToString { """{"day":"$it","month":"${it.split('-')[1].toInt()}月","weekday":"週日","date":"$it 週日","short":"${it.takeLast(2)}日"}""" }
    }]}"""

    private fun at(time: String) = ZonedDateTime.parse(time).toInstant().toEpochMilli()

    private fun shown(data: String, time: String) = HomeWidgetData.of(data)!!.shown(at(time))

    private fun days(data: String, time: String) = (shown(data, time) as HomeWidgetShown.Days).days

    @Test
    fun howFarOffADayIsInTheChurchsTimeZone() {
        val data = data(service("2027-01-03"))
        assertEquals("6 天後", days(data, "2026-12-28T09:00+08:00").single().countdown)
        assertEquals("明天", days(data, "2027-01-02T23:59+08:00").single().countdown)
        val today = days(data, "2027-01-02T16:00Z").single()
        assertEquals("今天", today.countdown)
        assertEquals(true, today.isToday)
        assertEquals("3", today.number)
        assertEquals("1月", today.month)
    }

    @Test
    fun aDayPastIsGoneAndTheNextTakesItsPlace() {
        val data = data(listOf("2026-12-29", "2026-12-30", "2027-01-03", "2027-01-10").joinToString { service(it, title = it) })
        assertEquals(listOf("2026-12-29", "2026-12-30", "2027-01-03"), days(data, "2026-12-29T23:59+08:00").map { it.title })
        assertEquals(listOf("2026-12-30", "2027-01-03", "2027-01-10"), days(data, "2026-12-30T00:00+08:00").map { it.title })
        assertEquals(HomeWidgetShown.Message(HomeWidgetShown.Kind.EMPTY, "接下來沒有你的服事"),
            shown(data(service("2026-12-29")), "2026-12-30T00:00+08:00"))
    }

    @Test
    fun anEventOverDaysIsOnTheFirstStillAhead() {
        val data = data(service("2026-12-29", "2026-12-30"))
        assertEquals("29", days(data, "2026-12-28T09:00+08:00").single().number)
        assertEquals("今天", days(data, "2026-12-30T09:00+08:00").single().countdown)
    }

    @Test
    fun whatIsServedInOneLine() {
        fun line(duties: String, who: String = "null") =
            days(data(service("2027-01-03", duties = duties, who = who)), "2026-12-28T09:00+08:00").single().line
        assertEquals("週日 · 司琴", line("\"司琴\""))
        assertEquals("週日 · 司琴、招待 · 王小明", line("\"司琴\",\"招待\"", "\"王小明\""))
        assertEquals("週日 · 司琴、招待等 3 項", line("\"司琴\",\"招待\",\"音控\""))
        assertEquals("週日", line(""))
    }

    @Test
    fun theDayAndHowFarOffWhatMattersMoreFirst() {
        fun lines(time: String, who: String = "null") =
            days(data(service("2027-01-03", who = who)), time).single().let { it.first to it.second }
        assertEquals("2027-01-03 週日" to "6 天後", lines("2026-12-28T09:00+08:00"))
        assertEquals("明天" to "2027-01-03 週日", lines("2027-01-02T09:00+08:00"))
        assertEquals("今天" to "2027-01-03 週日", lines("2027-01-03T09:00+08:00"))
        assertEquals("2027-01-03 週日" to "王小明 · 6 天後", lines("2026-12-28T09:00+08:00", "\"王小明\""))
        assertEquals("今天" to "王小明 · 03日", lines("2027-01-03T09:00+08:00", "\"王小明\""))
    }

    @Test
    fun withTheChurchsNameThereIsRoomForTwo() {
        val data = data(listOf("2026-12-29", "2026-12-30", "2027-01-03").joinToString { service(it) }, church = "\"恩典之家\"")
        val shown = shown(data, "2026-12-28T09:00+08:00") as HomeWidgetShown.Days
        assertEquals("恩典之家", shown.church)
        assertEquals(2, shown.days.size)
    }

    @Test
    fun over14DaysOldItAsksForTheAppToBeOpened() {
        val data = data(service("2027-01-31"))
        assertEquals("20 天後", days(data, "2027-01-11T23:59+08:00").single().countdown)
        assertEquals(HomeWidgetShown.Message(HomeWidgetShown.Kind.STALE, "打開 App 更新服事", "上次更新：12月28日"),
            shown(data, "2027-01-12T00:00+08:00"))
    }

    @Test
    fun itTurnsAtTheChurchsMidnightUntilItIsStale() {
        val data = HomeWidgetData.of(data(service("2027-01-31")))!!
        assertEquals(at("2026-12-29T00:00+08:00"), data.turnsAfter(at("2026-12-28T09:00+08:00")))
        assertEquals(at("2026-12-30T00:00+08:00"), data.turnsAfter(at("2026-12-29T00:00+08:00")))
        assertEquals(at("2027-01-12T00:00+08:00"), data.turnsAfter(at("2027-01-11T09:00+08:00")))
        assertNull(data.turnsAfter(at("2027-01-12T00:00+08:00")))
    }

    @Test
    fun aClockTurnedOnAnHourAtMidnight() {
        // Lebanon, 2026-03-29: 00:00 is 01:00.
        val data = HomeWidgetData.of(data(service("2026-04-05")).replace("Asia/Taipei", "Asia/Beirut").replace("2026-12-28", "2026-03-27"))!!
        val turn = data.turnsAfter(at("2026-03-28T12:00+02:00"))!!
        assertEquals(at("2026-03-28T22:00Z"), turn)
        assertEquals("7 天後", (data.shown(turn) as HomeWidgetShown.Days).days.single().countdown)
    }

    @Test
    fun signedOutAndNoChurch() {
        val out = HomeWidgetData.of("""{"state":"signedOut","message":"登入後查看你的服事"}""")!!
        assertEquals(HomeWidgetShown.Message(HomeWidgetShown.Kind.SIGNED_OUT, "登入後查看你的服事"), out.shown(0))
        assertNull(out.turnsAfter(0))
        val none = HomeWidgetData.of("""{"state":"noChurch","message":"打開 App 加入教會"}""")!!
        assertEquals(HomeWidgetShown.Message(HomeWidgetShown.Kind.NO_CHURCH, "打開 App 加入教會"), none.shown(0))
    }

    @Test
    fun nothingOfWhatItCannotRead() {
        for (data in listOf("", "{", "[]", "{}", """{"state":"later"}""", data("{}"), data(service("soon-01-03")))) {
            assertNull(data, HomeWidgetData.of(data))
        }
    }
}
