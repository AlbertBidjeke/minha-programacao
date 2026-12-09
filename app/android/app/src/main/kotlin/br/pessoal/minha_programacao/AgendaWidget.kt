package br.pessoal.minha_programacao

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import java.time.LocalDate

/** Widget da tela inicial: mostra os próximos compromissos. Toque abre o app. */
class AgendaWidget : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) {
        val v = build(ctx)
        ids.forEach { mgr.updateAppWidget(it, v) }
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
            val v = build(ctx)
            ids.forEach { mgr.updateAppWidget(it, v) }
        }

        fun build(ctx: Context): RemoteViews {
            val v = RemoteViews(ctx.packageName, R.layout.agenda_widget)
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
                    .filter { !it.lastDate.isBefore(today) }
                    .take(rows.size)
            } catch (e: Exception) { emptyList() }

            if (evs.isEmpty()) { message("Nenhum compromisso nos próximos dias ☀️"); return v }

            v.setViewVisibility(R.id.empty, View.GONE)
            rows.forEachIndexed { i, r ->
                if (i >= evs.size) { v.setViewVisibility(r[0], View.GONE); return@forEachIndexed }
                val e = evs[i]
                v.setViewVisibility(r[0], View.VISIBLE)
                v.setInt(r[1], "setColorFilter", Palette.forEvent(e))
                v.setTextViewText(r[2], e.title)
                v.setTextViewText(r[3], Fmt.date(e) + if (e.location.isNotBlank()) " · ${e.location}" else "")
                v.setTextViewText(r[4], Fmt.whenLabel(e, today))
            }
            return v
        }
    }
}
