package br.pessoal.minha_programacao

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.provider.CalendarContract
import java.time.LocalDate
import java.time.ZoneId

/**
 * Compromissos novos (por exemplo, os que o Muse coloca na agenda).
 * O app guarda quais compromissos já conhecia; o que aparecer depois é "novo".
 * Um "vigia" do Android avisa quando a agenda muda, sem gastar bateria à toa.
 */
object NewEvents {
    private const val CHANNEL = "novos"
    private const val JOB_ID = 51

    private fun p(ctx: Context) = CalendarReader.prefs(ctx)
    fun notifyEnabled(ctx: Context) = p(ctx).getBoolean("notifyNew", false)

    fun setNotify(ctx: Context, on: Boolean) {
        p(ctx).edit().putBoolean("notifyNew", on).apply()
        updateWatch(ctx)
    }

    /** Ids dos compromissos destacados como NOVO no app. */
    fun newIds(ctx: Context): Set<String> = p(ctx).getStringSet("newIds", emptySet()) ?: emptySet()
    @Synchronized
    fun clear(ctx: Context) = p(ctx).edit().putStringSet("newIds", emptySet()).apply()

    /** Compara a agenda com a última vez e devolve o que apareceu de novo. */
    @Synchronized
    fun scanAndNotify(ctx: Context) {
        // A tela e o JobService disputam a mesma lista de conhecidos.
        val added = scan(ctx)
        if (notifyEnabled(ctx) && ctx.getSystemService(NotificationManager::class.java).areNotificationsEnabled()) {
            post(ctx, added)
        }
    }

    private fun scan(ctx: Context): List<Ev> {
        if (!CalendarReader.granted(ctx)) return emptyList()
        val today = LocalDate.now()
        val zone = ZoneId.systemDefault()
        val from = today.minusDays(1).atStartOfDay(zone).toInstant().toEpochMilli()
        val to = today.plusMonths(13).atStartOfDay(zone).toInstant().toEpochMilli()
        // Ocultar e reexibir uma agenda não transforma os eventos antigos em novidades.
        val visible = CalendarReader.calendars(ctx).filter { it["visible"] == true }
            .map { it["id"] as Long }.toSet() - CalendarReader.hidden(ctx)
        val now = System.currentTimeMillis()
        val upcoming = CalendarReader.events(ctx, from, to).filter { it.activeOrFuture(today, now) }
        val evs = upcoming.filter { it.calendarId in visible }
        val ids = upcoming.map { it.eventId.toString() }.toSet()
        val visibleIds = evs.map { it.eventId.toString() }.toSet()
        val prefs = p(ctx)
        if (!prefs.getBoolean("knownInit", false)) {
            // primeira vez: tudo que já existe é "conhecido"
            prefs.edit().putStringSet("known", ids).putBoolean("knownInit", true).apply()
            return emptyList()
        }
        val known = prefs.getStringSet("known", emptySet()) ?: emptySet()
        val added = evs.filter { it.eventId.toString() !in known }.distinctBy { it.eventId }
        val highlighted = (newIds(ctx) + added.map { it.eventId.toString() }).filter { it in visibleIds }.toSet()
        prefs.edit().putStringSet("known", ids).putStringSet("newIds", highlighted).apply()
        return added
    }

    /** Pede ao Android para chamar o app quando a agenda mudar. */
    fun updateWatch(ctx: Context) {
        if (!notifyEnabled(ctx) && AgendaWidget.count(ctx) == 0) {
            ctx.getSystemService(JobScheduler::class.java).cancel(JOB_ID)
            return
        }
        val job = JobInfo.Builder(JOB_ID, ComponentName(ctx, CalendarWatchJob::class.java))
            .addTriggerContentUri(JobInfo.TriggerContentUri(CalendarContract.Events.CONTENT_URI, JobInfo.TriggerContentUri.FLAG_NOTIFY_FOR_DESCENDANTS))
            .setTriggerContentUpdateDelay(60_000) // espera a sincronização terminar
            .setTriggerContentMaxDelay(10 * 60_000)
            .build()
        ctx.getSystemService(JobScheduler::class.java).schedule(job)
    }

    private fun post(ctx: Context, added: List<Ev>) {
        if (added.isEmpty() || RoutineJob.quiet(ctx)) return
        val nm = ctx.getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(NotificationChannel(CHANNEL, "Compromissos novos", NotificationManager.IMPORTANCE_DEFAULT).apply {
            description = "Quando aparece um compromisso novo na agenda"
        })
        val sorted = added.sortedBy { it.begin }
        val title = if (sorted.size == 1) "Novo compromisso na agenda ✨" else "${sorted.size} compromissos novos na agenda ✨"
        val lines = sorted.take(6).joinToString("\n") { "• ${it.title} — ${Fmt.date(it)}" } +
            if (sorted.size > 6) "\n+ ${sorted.size - 6} compromissos" else ""
        val text = if (sorted.size == 1) "${sorted[0].title} — ${Fmt.date(sorted[0])}" else sorted.take(3).joinToString(" · ") { it.title }
        val open = PendingIntent.getActivity(
            ctx, 3,
            Intent(ctx, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        nm.notify(8, Notification.Builder(ctx, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_agenda)
            .setColor(0xFFD8B25C.toInt())
            .setContentTitle(title)
            .setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(lines))
            .setContentIntent(open)
            .setAutoCancel(true)
            .build())
    }
}

/** Roda quando a agenda muda: procura compromissos novos, avisa e atualiza o widget. */
class CalendarWatchJob : JobService() {
    override fun onStartJob(params: JobParameters): Boolean {
        Thread {
            try {
                if (NewEvents.notifyEnabled(this)) NewEvents.scanAndNotify(this)
                AgendaWidget.updateAll(this)
            } catch (_: Exception) {
            } finally {
                NewEvents.updateWatch(this) // o vigia vale uma vez: renova
                jobFinished(params, false)
            }
        }.start()
        return true
    }

    override fun onStopJob(params: JobParameters) = true
}
