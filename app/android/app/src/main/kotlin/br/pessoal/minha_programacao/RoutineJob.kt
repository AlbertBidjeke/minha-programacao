package br.pessoal.minha_programacao

import android.app.*
import android.app.job.*
import android.content.*
import android.provider.CalendarContract
import org.json.JSONObject
import java.time.ZonedDateTime
import java.security.MessageDigest

/** Android owns delivery timing. Each scan deduplicates reminders by occurrence. */
class RoutineJob : JobService() {
    override fun onStartJob(params: JobParameters): Boolean {
        Thread {
            try { scan(this) } catch (_: Exception) { } finally { jobFinished(params, false) }
        }.start()
        return true
    }
    override fun onStopJob(params: JobParameters) = true

    companion object {
        private const val JOB = 17402
        private const val CHANNEL = "rotina"
        private val work = Regex("reuni[ãa]o|meeting|treinamento|workshop|apresenta", RegexOption.IGNORE_CASE)
        private val health = Regex("m[ée]dic|consulta|exame|dentista|terapia", RegexOption.IGNORE_CASE)
        fun enabled(o: JSONObject) = o.keys().asSequence().any { it!="quiet" && o.optBoolean(it) }
        private val patterns = linkedMapOf(
            "off" to "folga|f[ée]rias|descanso|day ?off|feriado|recesso",
            "grad" to "formatura|cola[çc][ãa]o|gradua",
            "wedding" to "casamento|noivado|bodas|wedding",
            "bday" to "anivers[áa]rio|niver|birthday",
            "health" to health.pattern, "work" to work.pattern,
            "love" to "encontro|jantar|cinema|show"
        ).mapValues { Regex(it.value,RegexOption.IGNORE_CASE) }
        private fun category(e: Ev, style: JSONObject?): String {
            val explicit = style?.optString("category").orEmpty()
            if (explicit.isNotBlank() && explicit != "null") return explicit
            if (AgendaWidget.isTrip(e)) return "travel"
            return patterns.entries.firstOrNull { it.value.containsMatchIn(e.title+" "+e.desc) }?.key ?: "other"
        }
        fun quiet(ctx: Context) = JSONObject(CalendarReader.prefs(ctx).getString("alerts","{}")!!).optBoolean("quiet") &&
            ZonedDateTime.now().hour !in 7..21

        @Synchronized fun configure(ctx: Context, raw: String) {
            val settings = JSONObject(raw)
            val scheduler = ctx.getSystemService(JobScheduler::class.java)
            if (enabled(settings)) {
                val job = JobInfo.Builder(JOB,ComponentName(ctx,RoutineJob::class.java))
                    .setPeriodic(900000L).setPersisted(true).build()
                check(scheduler.schedule(job)==JobScheduler.RESULT_SUCCESS)
            } else scheduler.cancel(JOB)
            CalendarReader.prefs(ctx).edit().putString("alerts",raw).remove("snapshot").apply()
            if (enabled(settings)) Thread { runCatching { scan(ctx) } }.start()
        }

        @Synchronized private fun scan(ctx: Context) {
            val p = CalendarReader.prefs(ctx)
            val settings = JSONObject(p.getString("alerts","{}")!!)
            if (!enabled(settings) || !CalendarReader.granted(ctx)) return
            val nm = ctx.getSystemService(NotificationManager::class.java)
            if (!nm.areNotificationsEnabled()) return
            val now = ZonedDateTime.now()
            val day = now.toLocalDate()
            val ms = now.toInstant().toEpochMilli()
            val list = CalendarReader.visibleEvents(ctx,ms-2*86400000L,ms+30L*86400000L)
                .filter { it.lastDate >= day }.sortedBy { it.begin }
            val edit = p.edit()
            val silent = quiet(ctx)
            nm.createNotificationChannel(NotificationChannel(CHANNEL,"Minha rotina",NotificationManager.IMPORTANCE_DEFAULT))
            fun post(id: Int,title: String,body: String,event: Ev? = null) {
                val flags = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
                val open = PendingIntent.getActivity(ctx, 90, Intent(ctx,MainActivity::class.java),flags)
                val n = Notification.Builder(ctx,CHANNEL).setSmallIcon(R.drawable.ic_stat_agenda)
                    .setContentTitle(title).setContentText(body).setStyle(Notification.BigTextStyle().bigText(body))
                    .setContentIntent(open).setAutoCancel(true).setVisibility(Notification.VISIBILITY_PRIVATE)
                n.addAction(Notification.Action.Builder(null,"Abrir app",open).build())
                if (event!=null) {
                    val uri = ContentUris.withAppendedId(CalendarContract.Events.CONTENT_URI,event.eventId)
                    val show = Intent(Intent.ACTION_VIEW,uri).putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME,event.begin)
                        .putExtra(CalendarContract.EXTRA_EVENT_END_TIME,event.end)
                    n.addAction(Notification.Action.Builder(null,"Ver na agenda",PendingIntent.getActivity(ctx,id,show,flags)).build())
                }
                nm.notify(id,n.build())
            }
            if (!silent && settings.optBoolean("daily") && now.hour in 8..18 && p.getString("lastDaily","")!=day.toString()) {
                val items = list.filter { it.startDate <= day }
                post(170,"Hoje · ${items.size} compromisso(s)",items.take(5).joinToString("\n") { Fmt.date(it)+" · "+it.title }.ifEmpty { "Dia livre" })
                edit.putString("lastDaily",day.toString())
            }
            val styles=JSONObject(p.getString("styles","{}")!!)
            val old = JSONObject(p.getString("snapshot","{}")!!)
            val snapshot = JSONObject()
            val sent = p.getStringSet("sent",emptySet()).orEmpty()
            val keep = mutableSetOf<String>()
            val hash = MessageDigest.getInstance("SHA-256")
            for (e in list) {
                val key = "${e.calendarId}:${e.eventId}"
                if (settings.optBoolean("changes") && !snapshot.has(key)) {
                    val sig = android.util.Base64.encodeToString(hash.digest("${e.begin}|${e.end}|${e.title}|${e.location}".toByteArray()),android.util.Base64.NO_WRAP)
                    val date = e.startDate.toEpochDay()
                    if (!silent && old.has(key) && old.getJSONObject(key).optLong("day")>=day.toEpochDay() && old.getJSONObject(key).optString("hash")!=sig)
                        post(1000+(key.hashCode() and 0xffff),"Compromisso alterado",e.title+" · "+Fmt.date(e),e)
                    snapshot.put(key,JSONObject().put("hash",sig).put("day",date))
                }
                val occurrence = "$key:${e.begin}"
                if (occurrence in sent) { keep.add(occurrence); continue }
                if (silent || e.allDay || e.begin<=ms || e.begin-ms>settings.optInt("lead",60)*60000L) continue
                val style=styles.optJSONObject(key)
                if (settings.optBoolean("all") || settings.optBoolean(category(e,style))) {
                    post(80000+(occurrence.hashCode() and 0xffff),"Começa às "+Fmt.hm(e.begin),style?.optString("name").orEmpty().ifBlank { e.title },e)
                    keep.add(occurrence)
                }
            }
            edit.putStringSet("sent",keep).putString("snapshot",snapshot.toString()).apply()
        }
    }
}
