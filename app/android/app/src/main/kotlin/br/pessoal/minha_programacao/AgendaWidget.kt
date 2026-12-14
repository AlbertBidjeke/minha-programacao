package br.pessoal.minha_programacao

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.View
import android.os.Bundle
import android.content.res.Configuration
import android.widget.RemoteViews
import java.time.LocalDate

/** Widget da tela inicial: mostra os próximos compromissos. Toque abre o app. */
class AgendaWidget : AppWidgetProvider() {
    override fun onEnabled(ctx: Context) = NewEvents.updateWatch(ctx)
    override fun onDisabled(ctx: Context) = NewEvents.updateWatch(ctx)

    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) {
        val pending = goAsync()
        Thread {
            try { refresh(ctx, mgr, ids) } finally { pending.finish() }
        }.start()
    }

    override fun onAppWidgetOptionsChanged(ctx: Context, mgr: AppWidgetManager, id: Int, options: Bundle) {
        onUpdate(ctx, mgr, intArrayOf(id))
    }

    companion object {
        private val rows = arrayOf(
            intArrayOf(R.id.row1, R.id.bar1, R.id.title1, R.id.sub1, R.id.when1),
            intArrayOf(R.id.row2, R.id.bar2, R.id.title2, R.id.sub2, R.id.when2),
            intArrayOf(R.id.row3, R.id.bar3, R.id.title3, R.id.sub3, R.id.when3),
            intArrayOf(R.id.row4, R.id.bar4, R.id.title4, R.id.sub4, R.id.when4),
        )

        fun count(ctx: Context): Int =
            AppWidgetManager.getInstance(ctx).getAppWidgetIds(ComponentName(ctx, AgendaWidget::class.java)).size

        fun updateAll(ctx: Context) {
            val mgr = AppWidgetManager.getInstance(ctx)
            val ids = mgr.getAppWidgetIds(ComponentName(ctx, AgendaWidget::class.java))
            if (ids.isEmpty()) return
            refresh(ctx, mgr, ids)
        }

        private fun refresh(ctx: Context, mgr: AppWidgetManager, ids: IntArray) {
            val heightKey = if (ctx.resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE)
                AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT else AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT
            ids.forEach { id ->
                val height = mgr.getAppWidgetOptions(id).getInt(heightKey, 290)
                val prefs = org.json.JSONObject(CalendarReader.prefs(ctx).getString("widget.$id", "{}") ?: "{}")
                val limit = ((height - 52) / 58).coerceIn(1, prefs.optInt("limit", 4).coerceIn(1,4))
                mgr.updateAppWidget(id, build(ctx, limit, prefs))
            }
        }

        private fun build(ctx: Context, limit: Int, prefs: org.json.JSONObject): RemoteViews {
            val v = RemoteViews(ctx.packageName, R.layout.agenda_widget)
            val accent = prefs.optLong("accent", 0xffd8b25c).toInt()
            v.setTextColor(R.id.today, accent)
            if (prefs.has("background")) {
                val alpha = prefs.optInt("opacity", 90) * 255 / 100
                v.setInt(R.id.root, "setBackgroundColor", (alpha shl 24) or (prefs.optInt("background") and 0xffffff))
            }
            val open = PendingIntent.getActivity(
                ctx, 0,
                Intent(ctx, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            v.setOnClickPendingIntent(R.id.root, open)

            val today = LocalDate.now()
            v.setTextViewText(R.id.today, "${Fmt.dw(today)}, ${Fmt.dm(today)}")

            fun message(text: String) {
                v.setViewVisibility(R.id.empty, View.VISIBLE)
                v.setTextViewText(R.id.empty, text)
                rows.forEach { v.setViewVisibility(it[0], View.GONE) }
            }

            if (!CalendarReader.granted(ctx)) {
                message("Toque aqui para abrir o app e permitir o acesso à agenda.")
                return v
            }
            val now = System.currentTimeMillis()
            val evs = try {
                CalendarReader.visibleEvents(ctx, now - 86_400_000L, now + 90L * 86_400_000L)
                    .filter { it.activeOrFuture(today, now) }
                    .sortedWith(compareBy<Ev> { maxOf(today, it.startDate) }
                        .thenBy { it.allDay }.thenBy { it.begin })
                    .filter { !prefs.optBoolean("today") || it.startDate <= today }
                    .filter { prefs.optLong("calendar", -1) == -1L || it.calendarId == prefs.optLong("calendar") }
                    .take(limit)
            } catch (e: Exception) {
                message("Falha ao ler a agenda. Toque para tentar novamente.")
                return v
            }

            if (evs.isEmpty()) { message(if (prefs.optBoolean("today")) "Sem compromissos restantes hoje" else "Sem compromissos nos próximos 90 dias"); return v }

            v.setViewVisibility(R.id.empty, View.GONE)
            rows.forEachIndexed { i, r ->
                if (i >= evs.size) { v.setViewVisibility(r[0], View.GONE); return@forEachIndexed }
                val e = evs[i]
                v.setViewVisibility(r[0], View.VISIBLE)
                v.setInt(r[1], "setColorFilter", Palette.forEvent(e))
                v.setTextColor(r[4], accent)
                v.setTextViewText(r[2], if (prefs.optBoolean("private")) "Ocupado" else e.title)
                v.setTextViewText(r[3], Fmt.date(e) + if (!prefs.optBoolean("private") && prefs.optBoolean("location", true) && e.location.isNotBlank()) " · ${e.location}" else "")
                val label = when {
                    !e.allDay && e.begin <= now && e.end > now -> "Agora"
                    !e.allDay && e.startDate == today -> Fmt.hm(e.begin)
                    e.allDay && e.startDate <= today -> "Dia todo"
                    else -> Fmt.whenLabel(e, today)
                }
                v.setTextViewText(r[4], label)
            }
            return v
        }
    }
}
