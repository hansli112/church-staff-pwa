package app.marthasit

/** Measures [of] a text, in one size and weight, in a width. */
fun interface TextMeasure {
    fun of(text: String, size: Float, bold: Boolean, width: Float): Measured

    /** [whole]: no word is broken over two lines. */
    data class Measured(val lines: Int, val lineHeight: Float, val whole: Boolean)
}

/**
 * The small widget's lines and their sizes, so that they fit: what is served
 * is the largest, the day over it, the 聚會 under. As HomeWidgetSmall.swift.
 */
data class HomeWidgetSmall(
    val church: Line?,
    val first: Line,
    val second: Line,
    val duties: List<Line>,
    /** How many more, for those not among [duties]. */
    val others: Line?,
    val title: Line?,
) {
    data class Line(val text: String, val size: Float, val lines: Int = 1, val bold: Boolean = false)

    companion object {
        /** Kept between the day and what is served. */
        private const val GAP = 4f

        /** The largest the text gets, over the sizes here. */
        const val LARGEST = 1.4f

        /** No text is smaller (docs/design-principles.md). */
        private const val SMALLEST = 11f

        /** [size] at the phone's text size, [scale]. */
        fun sized(size: Float, scale: Float) = maxOf(SMALLEST, size * scale)

        /** From [scale] down to [least] of the sizes here, a twentieth of it at a time. */
        private fun scales(scale: Float, least: Float) = minOf(scale, LARGEST).let { from ->
            (0..19).map { from * (1 - it * 0.05f) }.filter { it == from || it >= least }
        }

        /**
         * As large as the phone's text size, [scale], has it. Too high for
         * that: a little smaller, then the 聚會 on one line and smaller,
         * then the same without the church's name, then without the 聚會,
         * and last with what is served on one line.
         */
        fun fit(day: HomeWidgetShown.Day, church: String?, width: Float, height: Float, scale: Float, measure: TextMeasure): HomeWidgetSmall {
            fun tries(church: String?, least: Float) = scales(scale, least).let { all ->
                all.take(3).map { Triple(church, 2, it) } + all.map { Triple(church, 1, it) }
            }
            val tries = (if (church == null) emptyList() else tries(church, 0.8f)) +
                tries(null, 0.6f) + scales(scale, 0.5f).map { Triple(null, 0, it) }
            val laid = tries.asSequence().map { (church, lines, by) -> Laying(width, by, measure).lay(day, church, lines, 2) } +
                sequence { yield(Laying(width, 0.5f, measure).lay(day, null, 0, 1)) }
            return (laid.firstOrNull { it.second <= height } ?: laid.last()).first
        }

        /**
         * The two lines there are with no day to show, in the [height] under
         * the icon. The second is on one line if it can be, else on two.
         */
        fun message(text: String, note: String?, width: Float, height: Float, scale: Float, measure: TextMeasure): Pair<Line, Line?> {
            val tries = (1..2).flatMap { lines -> scales(scale, 0.7f).map { lines to it } }
            fun laid(noteLines: Int, by: Float): Pair<Line, Line?>? {
                val size = sized(15f, by)
                val high = measure.of(text, size, true, width)
                val noteSize = sized(12f, by)
                val noteHigh = note?.let { measure.of(it, noteSize, false, width) }
                val fits = high.whole && high.lines * high.lineHeight + (noteHigh?.let { 4 + it.lines * it.lineHeight } ?: 0f) <= height
                if (!fits || (noteHigh != null && noteHigh.lines > noteLines)) return null
                return Line(text, size, high.lines, true) to note?.let { Line(it, noteSize, noteLines) }
            }
            return tries.firstNotNullOfOrNull { (lines, by) -> laid(lines, by) }
                ?: (Line(text, SMALLEST, 3, true) to note?.let { Line(it, SMALLEST, 2) })
        }
    }

    private class Laying(val width: Float, val scale: Float, val measure: TextMeasure) {
        /** The first of [sizes] it fits [lines] in whole, or the last. */
        private fun line(text: String, sizes: List<Float>, lines: Int = 1, bold: Boolean = false): Line {
            val size = sizes.firstOrNull { fits(text, it, lines, bold) } ?: sizes.last()
            return Line(text, sized(size, scale), lines, bold)
        }

        private fun fits(text: String, size: Float, lines: Int, bold: Boolean) =
            measure.of(text, sized(size, scale), bold, width).let { it.lines <= lines && it.whole }

        private fun height(line: Line) = measure.of(line.text, line.size, line.bold, width).let {
            minOf(it.lines, line.lines) * it.lineHeight
        }

        /** One on its own: on one line if it can be. */
        private fun large(duty: String, sizes: List<Float>, lines: Int): Line =
            sizes.firstOrNull { fits(duty, it, 1, true) }?.let { Line(duty, sized(it, scale), 1, true) }
                ?: line(duty, listOf(22f, 20f, 18f, 16f, 14f), lines, true)

        fun lay(day: HomeWidgetShown.Day, church: String?, titleLines: Int, dutyLines: Int): Pair<HomeWidgetSmall, Float> {
            // An event may have no duty named: it is what is served at.
            val duties = day.duties.ifEmpty { listOf(day.title) }
            val served = when {
                duties.size == 1 -> listOf(large(duties[0], listOf(30f, 24f), dutyLines))
                duties.size == 2 && duties.all { fits(it, 22f, 1, true) } -> duties.map { Line(it, sized(22f, scale), 1, true) }
                else -> listOf(large(duties[0], listOf(22f), dutyLines))
            }
            val others = if (served.size == duties.size) null else line(day.others, listOf(15f), bold = true)
            val small = HomeWidgetSmall(
                church = church?.let { Line(it, sized(11f, scale)) },
                first = line(day.first, listOf(17f, 15f, 13f), bold = true),
                // A family member's name is never cut.
                second = line(day.second, listOf(13f, 12f, 11f), if (day.who == null) 1 else 2, day.who != null),
                duties = served,
                others = others,
                title = if (day.duties.isEmpty() || titleLines == 0) null else line(day.title, listOf(14f), titleLines),
            )
            val all = listOfNotNull(small.church, small.first, small.second) + served + listOfNotNull(others, small.title)
            return small to all.map { height(it) }.sum() + GAP
        }
    }
}
