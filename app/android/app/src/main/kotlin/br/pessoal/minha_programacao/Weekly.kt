package br.pessoal.minha_programacao

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import java.time.DayOfWeek
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZonedDateTime
import java.time.temporal.TemporalAdjusters

/** Resumo da semana: uma notificação toda segunda, às 8h. */
object Weekly {
    const val ACTION = "br.pessoal.minha_programacao.RESUMO_SEMANA"
    private const val CHANNEL = "resumo_semana"

    fun enabled(ctx: Context) = CalendarReader.prefs(ctx).getBoolean("weekly", false)

    fun enable(ctx: Context, on: Boolean) {
        CalendarReader.prefs(ctx).edit().putBoolean("weekly", on).apply()
        if (on) schedule(ctx) else cancel(ctx)
    }

    private fun pending(ctx: Context) = PendingIntent.getBroadcast(
        ctx, 1, Intent(ctx, WeeklyReceiver::class.java).setAction(ACTION),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    fun schedule(ctx: Context) {
        val now = ZonedDateTime.now()
        var t = now.with(TemporalAdjusters.nextOrSame(DayOfWeek.MONDAY)).withHour(8).withMinute(0).withSecond(0).withNano(0)
        if (!t.isAfter(now)) t = t.plusWeeks(1)
        val am = ctx.getSystemService(AlarmManager::class.java)
        am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, t.toInstant().toEpochMilli(), pending(ctx))
    }

    fun cancel(ctx: Context) = ctx.getSystemService(AlarmManager::class.java).cancel(pending(ctx))

    /** Monta e mostra a notificação com os compromissos de hoje até domingo. */
    fun post(ctx: Context) {
        val nm = ctx.getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(NotificationChannel(CHANNEL, "Resumo da semana", NotificationManager.IMPORTANCE_DEFAULT).apply {
            description = "Toda segunda de manhã, os compromissos da semana"
        })

        val today = LocalDate.now()
        val nextMonday = today.with(TemporalAdjusters.next(DayOfWeek.MONDAY))
        val from = today.atStartOfDay(ZoneId.systemDefault()).toInstant().toEpochMilli()
        val to = nextMonday.atStartOfDay(ZoneId.systemDefault()).toInstant().toEpochMilli()
        val evs = CalendarReader.visibleEvents(ctx, from, to)
            .filter { !it.lastDate.isBefore(today) && it.startDate.isBefore(nextMonday) }

        val title: String
        val text: String
        val big: String
        if (evs.isEmpty()) {
            title = "Sua semana 📅"
            text = "Semana livre! Nenhum compromisso na agenda ☀️"
            big = text
        } else {
            title = if (evs.size == 1) "Sua semana: 1 compromisso 📅" else "Sua semana: ${evs.size} compromissos 📅"
            text = evs.take(3).joinToString(" · ") { it.title }
            big = evs.take(8).joinToString("\n") { e ->
                val a = e.startDate; val b = e.lastDate
                val day = if (a == b) "${Fmt.dw(a)} ${a.dayOfMonth}" else "${Fmt.dw(a)} ${a.dayOfMonth} a ${Fmt.dw(b)} ${b.dayOfMonth}"
                val time = if (e.allDay) "" else " · ${Fmt.hm(e.begin)}"
                "• $day — ${e.title}$time"
            } + if (evs.size > 8) "\n+ ${evs.size - 8} compromissos" else ""
        }

        val open = PendingIntent.getActivity(
            ctx, 2,
            Intent(ctx, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val n = Notification.Builder(ctx, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_agenda)
            .setColor(0xFFD8B25C.toInt())
            .setContentTitle(title)
            .setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(big))
            .setContentIntent(open)
            .setAutoCancel(true)
            .build()
        nm.notify(7, n)
    }
}

class WeeklyReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        when (intent.action) {
            Weekly.ACTION -> if (Weekly.enabled(ctx)) {
                // Uma falha de leitura nesta semana não cancela o próximo resumo.
                Weekly.schedule(ctx)
                val pending = goAsync()
                Thread {
                    try {
                        if (Weekly.enabled(ctx) && CalendarReader.granted(ctx)) Weekly.post(ctx)
                        AgendaWidget.updateAll(ctx)
                    } catch (e: Exception) {
                        android.util.Log.w("Weekly", "Resumo indisponível", e)
                    } finally {
                        pending.finish()
                    }
                }.start()
            }
            Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED -> {
                if (Weekly.enabled(ctx)) Weekly.schedule(ctx)
                if (NewEvents.notifyEnabled(ctx)) NewEvents.watch(ctx)
                AgendaWidget.updateAll(ctx)
            }
        }
    }
}
