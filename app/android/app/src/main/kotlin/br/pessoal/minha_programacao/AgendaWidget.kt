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
open class AgendaWidget : AppWidgetProvider() {
    override fun onDeleted(ctx: Context, ids: IntArray) {
        val edit = CalendarReader.prefs(ctx).edit()
        ids.forEach { edit.remove("widget.$it") }
        edit.apply()
    }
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
        fun isTrip(e: Ev) = TripDetector.matches(e.title, e.desc, e.location)
        fun isTrip(e: Ev, style: org.json.JSONObject?): Boolean {
            val category = style?.optString("category").orEmpty()
            return if (category.isBlank() || category == "null") isTrip(e) else category == "travel"
        }

        private val rows = arrayOf(
            intArrayOf(R.id.row1, R.id.bar1, R.id.title1, R.id.sub1, R.id.when1),
            intArrayOf(R.id.row2, R.id.bar2, R.id.title2, R.id.sub2, R.id.when2),
            intArrayOf(R.id.row3, R.id.bar3, R.id.title3, R.id.sub3, R.id.when3),
            intArrayOf(R.id.row4, R.id.bar4, R.id.title4, R.id.sub4, R.id.when4),
        )

        fun count(ctx: Context): Int =
            WidgetCatalog.ids(ctx).size

        fun updateAll(ctx: Context) {
            val mgr = AppWidgetManager.getInstance(ctx)
            val ids = WidgetCatalog.ids(ctx)
            if (ids.isEmpty()) return
            refresh(ctx, mgr, ids)
        }

        private fun refresh(ctx: Context, mgr: AppWidgetManager, ids: IntArray) {
            val heightKey = if (ctx.resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE)
                AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT else AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT
            val data = WidgetData(ctx)
            ids.forEach { id ->
                val height = mgr.getAppWidgetOptions(id).getInt(heightKey, 290)
                val prefs = org.json.JSONObject(CalendarReader.prefs(ctx).getString("widget.$id", "{}") ?: "{}")
                val mode = prefs.optString("mode",WidgetCatalog.mode(ctx,id))
                if (mode in WidgetCatalog.providers && mode != "list") {
                    val view = PastelWidget(ctx, data, mode, prefs, height, id).render()
                    mgr.updateAppWidget(id,view)
                    return@forEach
                }
                val limit = ((height - 52) / 58).coerceIn(1, prefs.optInt("limit", 4).coerceIn(1,4))
                val width = mgr.getAppWidgetOptions(id).getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH,180)
                val scale = ctx.resources.configuration.fontScale.coerceAtLeast(1f)
                mgr.updateAppWidget(id, build(ctx, limit, prefs, width >= 215*scale && height >= 218*scale))
            }
        }

        private fun build(ctx: Context, limit: Int, prefs: org.json.JSONObject, fullGrid: Boolean): RemoteViews {
            val v = RemoteViews(ctx.packageName, R.layout.agenda_widget)
            val accent = prefs.optLong("accent", 0xffedb9f5).toInt()
            v.setTextColor(R.id.today, accent)
            if (!prefs.has("background")) v.setInt(R.id.root,"setBackgroundResource",R.drawable.widget_bg)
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
            val mode = prefs.optString("mode","list")
            val grid = mode=="month" && fullGrid
            v.setViewVisibility(R.id.month_grid,View.GONE)
            val loaded = try {
                CalendarReader.visibleEvents(ctx, now - (if (grid) 33L else 2L) * 86_400_000L, now + 90L * 86_400_000L)

                    .sortedWith(compareBy<Ev> { maxOf(today, it.startDate) }
                        .thenBy { it.allDay }.thenBy { it.begin })
                    .filter { !prefs.optBoolean("today") || it.startDate <= today }
                    .filter { prefs.optLong("calendar", -1) == -1L || it.calendarId == prefs.optLong("calendar") }

            } catch (e: Exception) {
                message("Falha ao ler a agenda. Toque para tentar novamente.")
                return v
            }

            val styles = org.json.JSONObject(CalendarReader.prefs(ctx).getString("styles","{}")!!)
            val daily = org.json.JSONObject(CalendarReader.prefs(ctx).getString("daily","{}")!!)
            val (marked, owners) = Owners.apply(loaded, Owners.pair(daily))
            val who = prefs.optString("who","all")
            val active = marked.filter { it.activeOrFuture(today,now) && Owners.keep(owners["${it.calendarId}:${it.eventId}"], who) }
            fun style(e: Ev) = styles.optJSONObject("${e.calendarId}:${e.eventId}")
            val travel = active.filter { isTrip(it, style(it)) }
            val evs = when (mode) {
                "week" -> active.filter { it.startDate <= today.plusDays(7L-today.dayOfWeek.value) }
                "month" -> active.filter { it.startDate < today.withDayOfMonth(1).plusMonths(1) }
                "travel" -> travel
                "auto" -> travel.filter { it.startDate <= today }.ifEmpty {
                    active.filter { it.startDate <= today }.ifEmpty { active.take(1) }
                }
                "next", "count" -> active.take(1)
                else -> active
            }
            val title = when(mode) {
                "week" -> "Semana · ${evs.size} restantes"
                "month" -> "${today.month.getDisplayName(java.time.format.TextStyle.FULL,java.util.Locale("pt","BR"))} · ${evs.size} restantes"
                "travel" -> "Viagens · 90 dias"
                "next" -> "Agora e a seguir"
                "count" -> "Contagem regressiva"
                "free" -> "Dias livres · 30 dias"
                else -> "${Fmt.dw(today)}, ${Fmt.dm(today)}"
            }
            v.setTextViewText(R.id.today,title)
            if (grid) {
                val text = android.text.SpannableStringBuilder(" S  T  Q  Q  S  S  D\n")
                text.append("   ".repeat(today.withDayOfMonth(1).dayOfWeek.value-1))
                for (n in 1..today.lengthOfMonth()) {
                    val day = today.withDayOfMonth(n)
                    val first = text.length
                    text.append(n.toString().padStart(2))
                    if (loaded.any { it.startDate <= day && it.lastDate >= day }) {
                        text.setSpan(android.text.style.ForegroundColorSpan(accent),first,first+2,33)
                        text.setSpan(android.text.style.StyleSpan(android.graphics.Typeface.BOLD),first,first+2,33)
                    }
                    if (day == today) text.setSpan(android.text.style.UnderlineSpan(),first,first+2,33)
                    if (n < today.lengthOfMonth()) text.append(if (day.dayOfWeek.value==7) "\n" else " ")
                }
                v.setViewVisibility(R.id.month_grid,View.VISIBLE)
                v.setTextViewText(R.id.month_grid,text)
                v.setViewVisibility(R.id.empty,View.GONE)
                rows.forEach { v.setViewVisibility(it[0], View.GONE) }
                return v
            }
            if (mode == "free") {
                v.setViewVisibility(R.id.empty, View.GONE)
                val days = (0L..29L).map { today.plusDays(it) }.filter { d -> loaded.none { it.startDate <= d && it.lastDate >= d } }
                if (days.isEmpty()) { message("Nenhum dia livre"); return v }
                v.setViewVisibility(R.id.empty,View.GONE)
                rows.forEachIndexed { i,r ->
                    v.setViewVisibility(r[0],if(i < minOf(limit,days.size)) View.VISIBLE else View.GONE)
                    if(i < minOf(limit,days.size)){
                        v.setTextViewText(r[2],Fmt.dw(days[i]))
                        v.setTextViewText(r[3],"Dia livre")
                        v.setTextViewText(r[4],Fmt.dm(days[i]))
                        v.setInt(r[1],"setColorFilter",accent)
                    }
                }
                return v
            }
            if (evs.isEmpty()) { message("Sem compromissos neste período"); return v }

            v.setViewVisibility(R.id.empty, View.GONE)
            rows.forEachIndexed { i, r ->
                if (i >= minOf(limit,evs.size)) { v.setViewVisibility(r[0], View.GONE); return@forEachIndexed }
                val e = evs[i]
                v.setViewVisibility(r[0], View.VISIBLE)
                v.setInt(r[1], "setColorFilter", if(prefs.optBoolean("private")) accent else WidgetTheme.visible(WidgetTheme.marker(daily,e,style(e)),true))
                v.setTextColor(r[4], accent)
                v.setTextViewText(r[2], Owners.label(if (prefs.optBoolean("private")) "Ocupado" else style(e)?.optString("name").orEmpty().ifBlank { e.title }, owners["${e.calendarId}:${e.eventId}"]))
                v.setTextViewText(r[3], (if (mode=="count" && !e.allDay && e.begin>now && e.startDate==today) "Em cerca de ${(e.begin-now+59999)/60000} min" else Fmt.date(e)) + if (!prefs.optBoolean("private") && prefs.optBoolean("location", true) && style(e)?.optBoolean("hide")!=true && e.location.isNotBlank()) " · ${e.location}" else "")
                val label = when {
                    mode=="count" && e.startDate>today -> "${java.time.temporal.ChronoUnit.DAYS.between(today,e.startDate)} d"
                    mode=="count" && !e.allDay && e.begin>now -> Fmt.hm(e.begin)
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
