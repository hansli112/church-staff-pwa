package app.marthasit

/** Measures [of] a text, in one size and weight, in a width. */
fun interface TextMeasure {
    fun of(text: String, size: Float, bold: Boolean, width: Float): Measured

    /** [whole]: no word is broken over two lines. */
    data class Measured(val lines: Int, val lineHeight: Float, val whole: Boolean)
}

/**
 * The small widget's lines and their sizes, so that they fit: what is served
 * is the largest, the day over it, the gathering under. As HomeWidgetSmall.swift.
 */
data class HomeWidgetSmall(
    val church: Line?,
    val first: Line,
    val second: Line,
    val duties: List<Line>,
    val title: Line?,
) {
    data class Line(val text: String, val size: Float, val lines: Int = 1, val bold: Boolean = false)

    companion object {
        /** Kept between the day and what is served. */
        private const val GAP = 4f

        /** The largest the text gets, over the sizes here. */
        const val LARGEST = 1.4f

        /**
         * As large as the phone's text size, [scale], has it. Too high for
         * that: a little smaller, then the gathering on one line, then
         * smaller still.
         */
        fun fit(day: HomeWidgetShown.Day, church: String?, width: Float, height: Float, scale: Float, measure: TextMeasure): HomeWidgetSmall {
            val tries = listOf(1f, 0.95f, 0.9f).map { it to 2 } +
                listOf(1f, 0.95f, 0.9f, 0.85f, 0.8f, 0.75f, 0.7f, 0.65f, 0.6f, 0.55f, 0.5f).map { it to 1 }
            val laid = tries.asSequence().map { (by, lines) -> Laying(width, minOf(scale, LARGEST) * by, measure).lay(day, church, lines) }
            return (laid.firstOrNull { it.second <= height } ?: laid.last()).first
        }
    }

    private class Laying(val width: Float, val scale: Float, val measure: TextMeasure) {
        /** The first of [sizes] it fits [lines] in whole, or the last. */
        private fun line(text: String, sizes: List<Float>, lines: Int = 1, bold: Boolean = false): Line {
            val size = sizes.firstOrNull { fits(text, it, lines, bold) } ?: sizes.last()
            return Line(text, size * scale, lines, bold)
        }

        private fun fits(text: String, size: Float, lines: Int, bold: Boolean) =
            measure.of(text, size * scale, bold, width).let { it.lines <= lines && it.whole }

        private fun height(line: Line) = measure.of(line.text, line.size, line.bold, width).let {
            minOf(it.lines, line.lines) * it.lineHeight
        }

        /** One on its own: on one line if it can be. */
        private fun large(duty: String, sizes: List<Float>): Line =
            sizes.firstOrNull { fits(duty, it, 1, true) }?.let { Line(duty, it * scale, 1, true) }
                ?: line(duty, listOf(22f, 20f, 18f, 16f, 14f), 2, true)

        fun lay(day: HomeWidgetShown.Day, church: String?, titleLines: Int): Pair<HomeWidgetSmall, Float> {
            // An event may have no duty named: it is what is served at.
            val duties = day.duties.ifEmpty { listOf(day.title) }
            val served = when {
                duties.size == 1 -> listOf(large(duties[0], listOf(30f, 24f)))
                duties.size == 2 && duties.all { fits(it, 22f, 1, true) } -> duties.map { Line(it, 22f * scale, 1, true) }
                else -> listOf(large(duties[0], listOf(22f)), line(day.others, listOf(15f), bold = true))
            }
            val small = HomeWidgetSmall(
                church = church?.let { Line(it, 11f * scale) },
                first = line(day.first, listOf(17f, 15f, 13f), bold = true),
                // A family member's name is never cut.
                second = line(day.second, listOf(13f, 12f, 11f), if (day.who == null) 1 else 2, day.who != null),
                duties = served,
                title = if (day.duties.isEmpty()) null else line(day.title, listOf(14f), titleLines),
            )
            val all = listOfNotNull(small.church, small.first, small.second) + served + listOfNotNull(small.title)
            return small to all.map { height(it) }.sum() + GAP
        }
    }
}
