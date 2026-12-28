package app.marthasit

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Typeface
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.text.Layout
import android.text.SpannableString
import android.text.StaticLayout
import android.text.TextPaint
import android.text.style.StyleSpan
import android.util.AtomicFile
import android.util.SizeF
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import java.io.File
import java.io.FileNotFoundException

/**
 * The home-screen widget (#318): my next days of serving. Drawn from what
 * the app last gave it, at every size either of the two is dragged to.
 */
open class HomeWidget : AppWidgetProvider() {
    // Also once the phone has started, and after the app is updated: both
    // forget the alarm.
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = draw(context)

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) =
        draw(context)

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_TURN || intent.action == Intent.ACTION_TIME_CHANGED) draw(context)
        super.onReceive(context, intent)
    }

    companion object {
        private const val ACTION_TURN = "app.marthasit.HOME_WIDGET_TURN"

        /** Narrower than this, one day is shown. */
        private const val MEDIUM = 230f

        // Not backed up: another phone's own app says what is on it.
        private fun file(context: Context) = AtomicFile(File(context.noBackupFilesDir, "home_widget.json"))

        /** What it was given last, empty for nothing. */
        fun shown(context: Context): String = try {
            file(context).readFully().decodeToString()
        } catch (_: FileNotFoundException) {
            ""
        }

        /** Gives it [data] in place of that, empty for nothing. */
        fun show(context: Context, data: String) {
            val file = file(context)
            if (data.isEmpty()) {
                file.delete()
            } else {
                val out = file.startWrite()
                try {
                    out.write(data.encodeToByteArray())
                    file.finishWrite(out)
                } catch (e: Exception) {
                    file.failWrite(out)
                    throw e
                }
            }
            draw(context)
        }

        private fun draw(context: Context) {
            val manager = AppWidgetManager.getInstance(context) ?: return
            val ids = listOf(HomeWidget::class.java, HomeWidgetSmallProvider::class.java)
                .flatMap { manager.getAppWidgetIds(ComponentName(context, it)).asList() }
            val now = System.currentTimeMillis()
            val data = if (ids.isEmpty()) null else runCatching { HomeWidgetData.of(shown(context)) }.getOrNull()
            // Never told anything, or cleared.
            val shown = data?.shown(now)
                ?: HomeWidgetShown.Message(HomeWidgetShown.Kind.STALE, context.getString(R.string.widget_open_app))
            for (id in ids) manager.updateAppWidget(id, atItsSizes(context, shown, manager.getAppWidgetOptions(id)))
            wake(context, data?.turnsAfter(now))
        }

        /** Draws it again [at] the next day, or not at all. The phone is not woken for it. */
        private fun wake(context: Context, at: Long?) {
            val alarms = context.getSystemService(AlarmManager::class.java)
            val turn = PendingIntent.getBroadcast(
                context, 0, Intent(ACTION_TURN).setClass(context, HomeWidget::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            if (at == null) alarms.cancel(turn) else alarms.setWindow(AlarmManager.RTC, at, 10 * 60_000L, turn)
        }

        private fun atItsSizes(context: Context, shown: HomeWidgetShown, options: Bundle): RemoteViews {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                @Suppress("DEPRECATION")
                val sizes = options.getParcelableArrayList<SizeF>(AppWidgetManager.OPTION_APPWIDGET_SIZES)
                if (!sizes.isNullOrEmpty()) {
                    // As many as it can hold.
                    return RemoteViews(sizes.take(16).associateWith { views(context, shown, it.width, it.height) })
                }
            }
            fun size(name: String, otherwise: Int) = options.getInt(name).takeIf { it > 0 }?.toFloat() ?: otherwise.toFloat()
            val upright = views(context, shown,
                size(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 110), size(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 110))
            val sideways = views(context, shown,
                size(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, 110), size(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 110))
            return RemoteViews(sideways, upright)
        }

        private fun views(context: Context, shown: HomeWidgetShown, width: Float, height: Float) = when (shown) {
            is HomeWidgetShown.Message -> message(context, shown, width, height)
            is HomeWidgetShown.Days ->
                if (width < MEDIUM) small(context, shown, width, height) else medium(context, shown, width, height)
        }

        private fun message(context: Context, shown: HomeWidgetShown.Message, width: Float, height: Float): RemoteViews {
            val measure = Measure(context)
            fun fits(by: Float): Boolean {
                val text = measure.of(shown.text, 15 * by, true, width - 24)
                val note = shown.note?.let { measure.of(it, 12 * by, false, width - 24) }
                val high = text.lines * text.lineHeight + if (note == null) 0f else 4 + note.lineHeight
                return text.whole && (note == null || note.lines == 1) && high <= height - 24 - 32
            }
            val scale = generateSequence(measure.scale.coerceAtMost(HomeWidgetSmall.LARGEST)) { it - 0.05f }
                .takeWhile { it >= 0.7f }.firstOrNull(::fits) ?: 0.7f
            return RemoteViews(context.packageName, R.layout.widget_message).apply {
                setImageViewResource(R.id.message_icon, when (shown.kind) {
                    HomeWidgetShown.Kind.EMPTY -> R.drawable.widget_empty
                    HomeWidgetShown.Kind.SIGNED_OUT -> R.drawable.widget_signed_out
                    HomeWidgetShown.Kind.NO_CHURCH -> R.drawable.widget_no_church
                    HomeWidgetShown.Kind.STALE -> R.drawable.widget_stale
                })
                text(R.id.message_text, shown.text, 15 * scale)
                text(R.id.message_note, shown.note, 12 * scale)
                opens(context, android.R.id.background, null)
            }
        }

        private fun small(context: Context, shown: HomeWidgetShown.Days, width: Float, height: Float): RemoteViews {
            val day = shown.days.first()
            val measure = Measure(context)
            val small = HomeWidgetSmall.fit(day, shown.church, width - 32, height - 32, measure.scale, measure)
            return RemoteViews(context.packageName, R.layout.widget_small).apply {
                line(R.id.small_church, small.church)
                line(R.id.small_first, small.first)
                line(R.id.small_second, small.second, boldened = true)
                line(R.id.small_duty, small.duties[0])
                line(R.id.small_more, small.duties.getOrNull(1))
                line(R.id.small_title, small.title)
                setContentDescription(android.R.id.background, day.spoken)
                opens(context, android.R.id.background, day.link)
            }
        }

        private fun medium(context: Context, shown: HomeWidgetShown.Days, width: Float, height: Float): RemoteViews {
            val measure = Measure(context)
            val scale = measure.scale.coerceAtMost(HomeWidgetSmall.LARGEST)
            val church = shown.church
            // As many as there is height for; the block sets that, or larger text.
            val text = measure.of("0字", 15 * scale, true, width).lineHeight + measure.of("0字", 12 * scale, false, width).lineHeight
            val room = height - 16 - if (church == null) 0f else measure.of(church, 11 * scale, true, width).lineHeight
            val row = maxOf(BLOCK, text)
            val fitting = (room / (row + 4)).toInt().coerceIn(1, shown.days.size)
            val gap = ((room / fitting - row) / 2).coerceIn(0f, if (fitting == 3) 6f else 8f)
            return RemoteViews(context.packageName, R.layout.widget_medium).apply {
                text(R.id.medium_church, church, 11 * scale)
                removeAllViews(R.id.medium_days)
                for (day in shown.days.take(fitting)) {
                    addView(R.id.medium_days, RemoteViews(context.packageName, R.layout.widget_day).apply {
                        setViewVisibility(R.id.day_block, if (day.isToday) View.GONE else View.VISIBLE)
                        setViewVisibility(R.id.today_block, if (day.isToday) View.VISIBLE else View.GONE)
                        setTextViewText(if (day.isToday) R.id.today_block_month else R.id.day_block_month, day.month)
                        setTextViewText(if (day.isToday) R.id.today_block_number else R.id.day_block_number, day.number)
                        text(R.id.day_title, day.title, 15 * scale)
                        text(R.id.day_line, day.line, 12 * scale)
                        text(R.id.day_countdown, day.countdown, 12 * scale)
                        val pixels = (gap * context.resources.displayMetrics.density).toInt()
                        setViewPadding(R.id.day, 0, pixels, 0, pixels)
                        setContentDescription(R.id.day, day.spoken)
                        opens(context, R.id.day, day.link)
                    })
                }
                opens(context, android.R.id.background, null)
            }
        }

        /** The height of a day's block (widget_day.xml). */
        private const val BLOCK = 41f

        /** In dp, as it was measured: the phone's text size is in [size] already. */
        private fun RemoteViews.text(id: Int, text: CharSequence?, size: Float) {
            setViewVisibility(id, if (text == null) View.GONE else View.VISIBLE)
            setTextViewText(id, text ?: "")
            setTextViewTextSize(id, TypedValue.COMPLEX_UNIT_DIP, size)
        }

        private fun RemoteViews.line(id: Int, line: HomeWidgetSmall.Line?, boldened: Boolean = false) {
            val text = if (line != null && line.bold && boldened) {
                SpannableString(line.text).apply { setSpan(StyleSpan(Typeface.BOLD), 0, length, 0) }
            } else line?.text
            text(id, text, line?.size ?: 11f)
            if (line != null) setInt(id, "setMaxLines", line.lines)
        }

        /** The day's page, or 首頁. */
        private fun RemoteViews.opens(context: Context, id: Int, link: String?) {
            // Straight to the app, whether or not Android has its links verified.
            val open = Intent(Intent.ACTION_VIEW, Uri.parse(link ?: HOME), context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            setOnClickPendingIntent(id, PendingIntent.getActivity(
                context, 0, open, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
        }

        /** Only its path counts. */
        private const val HOME = "https://marthasit.com/home"
    }

    /** As a TextView draws it, in dp. */
    private class Measure(context: Context) : TextMeasure {
        private val density = context.resources.displayMetrics.density
        val scale = context.resources.configuration.fontScale

        override fun of(text: String, size: Float, bold: Boolean, width: Float): TextMeasure.Measured {
            val paint = TextPaint(TextPaint.ANTI_ALIAS_FLAG)
            paint.textSize = size * density
            paint.typeface = if (bold) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
            // A pixel less: the launcher may round the other way.
            val room = (width * density).toInt() - 1
            val layout = StaticLayout.Builder.obtain(text, 0, text.length, paint, room)
                .setIncludePad(false)
                .setAlignment(Layout.Alignment.ALIGN_NORMAL)
                .apply { if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) setUseLineSpacingFromFallbacks(true) }
                .build()
            val whole = text.split(' ', '\n').all { word -> word.any { it in '\u2E80'..'\u9FFF' } || paint.measureText(word) <= room }
            return TextMeasure.Measured(layout.lineCount, layout.height / density / layout.lineCount, whole)
        }
    }
}

/** Its small one in the phone's list, 2 × 2. */
class HomeWidgetSmallProvider : HomeWidget()
