package app.marthasit

import java.util.Calendar
import java.util.GregorianCalendar
import java.util.TimeZone
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject

/** What the home-screen widget shows, at one time. */
sealed interface HomeWidgetShown {
    enum class Kind { EMPTY, SIGNED_OUT, NO_CHURCH, STALE }

    data class Message(val kind: Kind, val text: String, val note: String? = null) : HomeWidgetShown

    /** The church's name only where there is another. */
    data class Days(val church: String?, val days: List<Day>) : HomeWidgetShown

    data class Day(
        val title: String,
        val duties: List<String>,
        val who: String?,
        val link: String,
        val number: String,
        val month: String,
        /** The day and how far off it is, what matters more first. */
        val first: String,
        val second: String,
        val isToday: Boolean,
        val countdown: String,
        /** All but the title and the countdown, in one line. */
        val line: String,
        /** Those besides the first. */
        val others: String,
        /** All of it, read out. */
        val spoken: String,
    )
}

/**
 * What the app last gave the home-screen widget (features/home/home_widget.dart),
 * and what of it shows when: the app is not there as the days go by. As
 * HomeWidgetData.swift, which has the same tests.
 */
class HomeWidgetData private constructor(private val data: JSONObject) {
    private val kind = when (data.getString("state")) {
        "services" -> HomeWidgetShown.Kind.EMPTY
        "signedOut" -> HomeWidgetShown.Kind.SIGNED_OUT
        "noChurch" -> HomeWidgetShown.Kind.NO_CHURCH
        else -> throw JSONException("state")
    }
    private val message = HomeWidgetShown.Message(kind, data.getString("message"))
    private val services = if (kind == HomeWidgetShown.Kind.EMPTY) Services() else null

    private inner class Services {
        val zone: TimeZone = TimeZone.getTimeZone(data.getString("zone"))
        val updated = dayNumber(data.getString("updated"))
        val stale = data.getJSONObject("stale").let {
            HomeWidgetShown.Message(HomeWidgetShown.Kind.STALE, it.getString("message"), it.getString("note"))
        }
        val church = data.getJSONObject("church").text("name")
        val text: JSONObject = data.getJSONObject("text")
        val list = data.getJSONArray("services").objects().map { Service(it) }
    }

    private inner class Service(service: JSONObject) {
        val title: String = service.getString("title")
        val duties = service.getJSONArray("duties").let { all -> List(all.length()) { all.getString(it) } }
        val who = service.text("who")
        val link: String = service.getString("link")
        val days = service.getJSONArray("days").objects().map { dayNumber(it.getString("day")) to it }
    }

    fun shown(now: Long): HomeWidgetShown {
        val services = services ?: return message
        val today = today(now, services.zone)
        if (today - services.updated > GOOD_FOR) return services.stale
        val days = services.list.mapNotNull { service ->
            service.days.firstOrNull { it.first >= today }?.let { (day, words) ->
                day(service, words, services.text, (day - today).toInt())
            }
        }
        if (days.isEmpty()) return message
        return HomeWidgetShown.Days(services.church, days.take(if (services.church == null) 3 else 2))
    }

    private fun day(service: Service, words: JSONObject, text: JSONObject, away: Int): HomeWidgetShown.Day {
        val date = words.getString("date")
        val countdown = when (away) {
            0 -> text.getString("today")
            1 -> text.getString("tomorrow")
            else -> text.getString("inDays").replace("{days}", "$away")
        }
        val duties = service.duties
        val named = duties.take(2).joinToString(text.getString("separator"))
        val line = listOfNotNull(
            words.getString("weekday"),
            if (duties.size > 2) {
                text.getString("moreDuties")
                    .replace("{count}", "${duties.size}").replace("{others}", "${duties.size - 2}")
                    .replace("{names}", named)
            } else named.ifEmpty { null },
            service.who,
        ).joinToString(DOT)
        return HomeWidgetShown.Day(
            title = service.title,
            duties = duties,
            who = service.who,
            link = service.link,
            number = "${words.getString("day").substringAfterLast('-').toInt()}",
            month = words.getString("month"),
            first = if (away < 2) countdown else date,
            second = listOfNotNull(
                service.who,
                when {
                    away >= 2 -> countdown
                    service.who != null -> words.getString("short")
                    else -> date
                },
            ).joinToString(DOT),
            isToday = away == 0,
            countdown = countdown,
            line = line,
            others = text.getString("otherDuties").replace("{count}", "${duties.size - 1}"),
            spoken = (listOfNotNull(countdown, date, service.title, service.who) + duties).joinToString(", "),
        )
    }

    /** When it next shows another day: the church's midnight, until it is stale. */
    fun turnsAfter(now: Long): Long? {
        val services = services ?: return null
        if (today(now, services.zone) - services.updated > GOOD_FOR) return null
        return GregorianCalendar(services.zone).apply {
            timeInMillis = now
            add(Calendar.DATE, 1)
            // Where midnight is skipped, the hour after.
            set(get(Calendar.YEAR), get(Calendar.MONTH), get(Calendar.DATE), 0, 0, 0)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis
    }

    companion object {
        /** homeWidgetGoodFor in Dart. */
        private const val GOOD_FOR = 14
        private const val DOT = " · "
        private const val DAY = 86_400_000L

        /** Null for nothing, and for what it cannot read. */
        fun of(data: String): HomeWidgetData? = try {
            HomeWidgetData(JSONObject(data))
        } catch (_: JSONException) {
            null
        } catch (_: NumberFormatException) {
            null
        }

        private fun JSONArray.objects() = List(length()) { getJSONObject(it) }

        private fun JSONObject.text(name: String) = if (isNull(name)) null else getString(name)

        private fun today(now: Long, zone: TimeZone) = GregorianCalendar(zone).run {
            timeInMillis = now
            number(get(Calendar.YEAR), get(Calendar.MONTH) + 1, get(Calendar.DATE))
        }

        private fun dayNumber(day: String): Long {
            val parts = day.split('-').map { it.toInt() }
            if (parts.size != 3) throw NumberFormatException(day)
            return number(parts[0], parts[1], parts[2])
        }

        /** Days counted from one another, whatever the clocks do in between. */
        private fun number(year: Int, month: Int, day: Int): Long =
            Math.floorDiv(GregorianCalendar(TimeZone.getTimeZone("UTC")).apply {
                clear()
                set(year, month - 1, day)
            }.timeInMillis, DAY)
    }
}
