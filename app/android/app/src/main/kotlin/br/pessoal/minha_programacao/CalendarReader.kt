package br.pessoal.minha_programacao

import android.Manifest
import android.content.ContentUris
import android.content.Context
import android.content.pm.PackageManager
import android.provider.CalendarContract
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZoneOffset

/** Um compromisso lido da agenda do celular. */
data class Ev(
    val eventId: Long, val title: String, val location: String, val desc: String,
    val begin: Long, val end: Long, val allDay: Boolean, val calendarId: Long,
    val eventColor: Int?, val calendarColor: Int,
) {
    // Dia inteiro: o Android guarda meia-noite em UTC.
    val startDate: LocalDate
        get() = Instant.ofEpochMilli(begin).atZone(if (allDay) ZoneOffset.UTC else ZoneId.systemDefault()).toLocalDate()
    val lastDate: LocalDate
        get() {
            val e = if (allDay) Instant.ofEpochMilli(end).atZone(ZoneOffset.UTC).toLocalDate().minusDays(1)
                    else Instant.ofEpochMilli(end - 1).atZone(ZoneId.systemDefault()).toLocalDate()
            return if (e.isBefore(startDate)) startDate else e
        }

    fun activeOrFuture(today: LocalDate, now: Long) =
        if (allDay) !lastDate.isBefore(today) else end > now || begin >= now

    fun toMap(): Map<String, Any?> = mapOf(
        "eventId" to eventId, "title" to title, "location" to location, "desc" to desc,
        "begin" to begin, "end" to end, "allDay" to allDay, "calendarId" to calendarId,
        "eventColor" to eventColor, "calendarColor" to calendarColor,
    )
}

object CalendarReader {
    fun prefs(ctx: Context) = ctx.getSharedPreferences("agenda", Context.MODE_PRIVATE)

    fun granted(ctx: Context) =
        ctx.checkSelfPermission(Manifest.permission.READ_CALENDAR) == PackageManager.PERMISSION_GRANTED

    /** Agendas escondidas pela pessoa no menu do app. */
    fun hidden(ctx: Context): Set<Long> =
        (prefs(ctx).getStringSet("hidden", emptySet()) ?: emptySet()).mapNotNull { it.toLongOrNull() }.toSet()

    fun calendars(ctx: Context): List<Map<String, Any?>> {
        check(granted(ctx)) { "Sem acesso à agenda" }
        val out = mutableListOf<Map<String, Any?>>()
        val proj = arrayOf(
            CalendarContract.Calendars._ID,
            CalendarContract.Calendars.CALENDAR_DISPLAY_NAME,
            CalendarContract.Calendars.ACCOUNT_NAME,
            CalendarContract.Calendars.ACCOUNT_TYPE,
            CalendarContract.Calendars.CALENDAR_COLOR,
            CalendarContract.Calendars.VISIBLE,
            CalendarContract.Calendars.CALENDAR_ACCESS_LEVEL,
            CalendarContract.Calendars.SYNC_EVENTS,
        )
        ctx.contentResolver.query(CalendarContract.Calendars.CONTENT_URI, proj, null, null, null).use { c ->
            checkNotNull(c) { "O Android não retornou a agenda" }
            while (c.moveToNext()) {
                out.add(mapOf(
                    "id" to c.getLong(0),
                    "name" to (c.getString(1) ?: ""),
                    "account" to (c.getString(2) ?: ""),
                    "google" to (c.getString(3) == "com.google"),
                    "color" to c.getInt(4),
                    // Agendas compartilhadas (de outra pessoa) costumam vir sincronizadas sem a marca
                    // VISIBLE: o Google Agenda novo guarda a caixinha do menu por conta própria.
                    "visible" to (c.getInt(5) == 1 || c.getInt(7) == 1),
                    "synced" to (c.getInt(7) == 1),
                    "writable" to (c.getInt(6) >= CalendarContract.Calendars.CAL_ACCESS_EDITOR),
                ))
            }
        }
        return out
    }

    /**
     * Pede ao Android para sincronizar agora a agenda de cada conta Google do celular.
     * Agendas compartilhadas recém-adicionadas só entram na lista do Android depois disso.
     * Devolve quantas contas foram pedidas (0 se nenhuma).
     */
    fun requestSync(ctx: Context): Int {
        check(granted(ctx)) { "Sem acesso à agenda" }
        val accounts = mutableSetOf<String>()
        ctx.contentResolver.query(
            CalendarContract.Calendars.CONTENT_URI,
            arrayOf(CalendarContract.Calendars.ACCOUNT_NAME, CalendarContract.Calendars.ACCOUNT_TYPE),
            null, null, null,
        )?.use { c ->
            while (c.moveToNext()) {
                val name = c.getString(0) ?: continue
                if (c.getString(1) == "com.google") accounts.add(name)
            }
        }
        var asked = 0
        for (name in accounts) {
            try {
                val extras = android.os.Bundle().apply {
                    putBoolean(android.content.ContentResolver.SYNC_EXTRAS_MANUAL, true)
                    putBoolean(android.content.ContentResolver.SYNC_EXTRAS_EXPEDITED, true)
                }
                android.content.ContentResolver.requestSync(
                    android.accounts.Account(name, "com.google"), CalendarContract.AUTHORITY, extras)
                asked++
            } catch (_: Exception) {
                // um celular pode recusar o pedido: o app continua e mostra o caminho manual
            }
        }
        return asked
    }

    /**
     * Liga a sincronização de uma agenda no Android (SYNC_EVENTS e VISIBLE), como faziam os
     * apps de agenda antigos, e pede a sincronização da conta dela. Só mexe na agenda escolhida.
     * Precisa da permissão de escrever na agenda.
     */
    fun enableCalendar(ctx: Context, id: Long): Boolean {
        val values = android.content.ContentValues().apply {
            put(CalendarContract.Calendars.SYNC_EVENTS, 1)
            put(CalendarContract.Calendars.VISIBLE, 1)
        }
        val uri = ContentUris.withAppendedId(CalendarContract.Calendars.CONTENT_URI, id)
        val changed = ctx.contentResolver.update(uri, values, null, null) > 0
        var account: String? = null
        ctx.contentResolver.query(uri, arrayOf(CalendarContract.Calendars.ACCOUNT_NAME, CalendarContract.Calendars.ACCOUNT_TYPE), null, null, null)?.use { c ->
            if (c.moveToFirst() && c.getString(1) == "com.google") account = c.getString(0)
        }
        account?.let { name ->
            try {
                val extras = android.os.Bundle().apply {
                    putBoolean(android.content.ContentResolver.SYNC_EXTRAS_MANUAL, true)
                    putBoolean(android.content.ContentResolver.SYNC_EXTRAS_EXPEDITED, true)
                }
                android.content.ContentResolver.requestSync(android.accounts.Account(name, "com.google"), CalendarContract.AUTHORITY, extras)
            } catch (_: Exception) {}
        }
        return changed
    }

    fun events(ctx: Context, from: Long, to: Long): List<Ev> {
        check(granted(ctx)) { "Sem acesso à agenda" }
        val out = mutableListOf<Ev>()
        val uri = CalendarContract.Instances.CONTENT_URI.buildUpon().also {
            ContentUris.appendId(it, from); ContentUris.appendId(it, to)
        }.build()
        val proj = arrayOf(
            CalendarContract.Instances.EVENT_ID,             // 0
            CalendarContract.Instances.TITLE,                // 1
            CalendarContract.Instances.EVENT_LOCATION,       // 2
            CalendarContract.Instances.DESCRIPTION,          // 3
            CalendarContract.Instances.BEGIN,                // 4
            CalendarContract.Instances.END,                  // 5
            CalendarContract.Instances.ALL_DAY,              // 6
            CalendarContract.Instances.CALENDAR_ID,          // 7
            CalendarContract.Instances.EVENT_COLOR,          // 8
            CalendarContract.Instances.CALENDAR_COLOR,       // 9
            CalendarContract.Instances.STATUS,               // 10
            CalendarContract.Instances.SELF_ATTENDEE_STATUS, // 11
        )
        ctx.contentResolver.query(uri, proj, null, null, "${CalendarContract.Instances.BEGIN} ASC").use { c ->
            checkNotNull(c) { "O Android não retornou a agenda" }
            while (c.moveToNext()) {
                if (c.getInt(10) == CalendarContract.Events.STATUS_CANCELED) continue
                if (c.getInt(11) == CalendarContract.Attendees.ATTENDEE_STATUS_DECLINED) continue
                val desc = c.getString(3) ?: ""
                val title = (c.getString(1) ?: "").trim()
                out.add(Ev(
                    eventId = c.getLong(0),
                    title = title.ifEmpty { "(Sem título)" },
                    location = c.getString(2) ?: "",
                    desc = if (desc.length > 300) desc.substring(0, 300) else desc,
                    begin = c.getLong(4), end = c.getLong(5),
                    allDay = c.getInt(6) == 1,
                    calendarId = c.getLong(7),
                    eventColor = if (c.isNull(8) || c.getInt(8) == 0) null else c.getInt(8),
                    calendarColor = c.getInt(9),
                ))
            }
        }
        return out
    }

    /** Só as agendas que aparecem no Google Agenda e que a pessoa não escondeu no app. */
    fun visibleEvents(ctx: Context, from: Long, to: Long): List<Ev> {
        val hide = hidden(ctx)
        val show = calendars(ctx).filter { it["visible"] == true }.map { it["id"] as Long }.filter { it !in hide }.toSet()
        return events(ctx, from, to).filter { it.calendarId in show }
    }
}

/* ---------------- Meu / Dela / A dois nos widgets ---------------- */
object Owners {
    /** (minha, dela) como o app gravou em "daily"; nulo sem duas agendas escolhidas. */
    fun pair(daily: org.json.JSONObject): Pair<Long, Long>? {
        val a = daily.optJSONArray("pairOwners") ?: return null
        if (a.length() != 2) return null
        return a.getLong(0) to a.getLong(1)
    }

    private fun twin(e: Ev) = "${e.begin}|${e.end}|${e.title.trim().lowercase()}"

    /**
     * Marca cada compromisso das duas agendas como "me", "her" ou "both" (chave calendário:evento).
     * O que está nas duas agendas (mesmo início, fim e título) fica uma vez só, como "both".
     */
    fun apply(list: List<Ev>, pair: Pair<Long, Long>?): Pair<List<Ev>, Map<String, String>> {
        if (pair == null) return list to emptyMap()
        val (mine, hers) = pair
        val hersKeys = list.filter { it.calendarId == hers }.map(::twin).toSet()
        val shared = list.filter { it.calendarId == mine && twin(it) in hersKeys }.map(::twin).toSet()
        val owners = mutableMapOf<String, String>()
        val out = list.filter { e ->
            when (e.calendarId) {
                mine -> { owners["${e.calendarId}:${e.eventId}"] = if (twin(e) in shared) "both" else "me"; true }
                hers -> if (twin(e) in shared) false else { owners["${e.calendarId}:${e.eventId}"] = "her"; true }
                else -> true
            }
        }
        return out to owners
    }

    /**
     * Opção "De quem" de cada widget: "mine" esconde só os compromissos Dela;
     * "hers" mostra só Dela e A dois; qualquer outro valor mostra todos.
     */
    fun keep(owner: String?, who: String): Boolean = when (who) {
        "mine" -> owner != "her"
        "hers" -> owner == "her" || owner == "both"
        else -> true
    }

    /** Título com a etiqueta colorida na frente: "Meu · ", "Dela · " ou "♥ A dois · ". */
    fun label(title: String, owner: String?): CharSequence {
        val (tag, color) = when (owner) {
            "me" -> "Meu" to 0xFF2F6FCF.toInt()
            "her" -> "Dela" to 0xFFC4457F.toInt()
            "both" -> "♥ A dois" to 0xFF8A5CC9.toInt()
            else -> return title
        }
        val s = android.text.SpannableString("$tag · $title")
        s.setSpan(android.text.style.ForegroundColorSpan(color), 0, tag.length, android.text.Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
        s.setSpan(android.text.style.StyleSpan(android.graphics.Typeface.BOLD), 0, tag.length, android.text.Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
        return s
    }
}

/* ---------------- textos curtos em português ---------------- */
object Fmt {
    private val dsem = arrayOf("Seg", "Ter", "Qua", "Qui", "Sex", "Sáb", "Dom")
    fun dw(d: LocalDate) = dsem[d.dayOfWeek.value - 1]
    fun dm(d: LocalDate) = "%02d/%02d".format(d.dayOfMonth, d.monthValue)
    fun hm(ms: Long): String {
        val t = Instant.ofEpochMilli(ms).atZone(ZoneId.systemDefault())
        return "%02d:%02d".format(t.hour, t.minute)
    }

    /** "12/12 (Sáb)", "17 a 19/11 (Ter – Qui)", "09/12 (Qua) · 15:00" */
    fun date(e: Ev): String {
        val a = e.startDate; val b = e.lastDate
        val base = if (a == b) "${dm(a)} (${dw(a)})"
        else {
            val two = b == a.plusDays(1)
            val main = if (a.monthValue == b.monthValue) "%02d%s%s".format(a.dayOfMonth, if (two) " e " else " a ", dm(b)) else "${dm(a)} a ${dm(b)}"
            "$main (${dw(a)}${if (two) " e " else " – "}${dw(b)})"
        }
        return if (e.allDay) base else "$base · ${hm(e.begin)}"
    }

    /** "Hoje", "Agora", "Amanhã", "em 3 dias" */
    fun whenLabel(e: Ev, today: LocalDate): String {
        val diff = java.time.temporal.ChronoUnit.DAYS.between(today, e.startDate)
        return when {
            diff <= 0 -> if (e.startDate == e.lastDate) "Hoje" else "Agora"
            diff == 1L -> "Amanhã"
            else -> "em $diff dias"
        }
    }
}

/* ---------------- cores (as mesmas do app) ---------------- */
object Palette {
    private val google = mapOf(
        0xFFD50000.toInt() to 0xFFFF6B6B.toInt(), 0xFFE67C73.toInt() to 0xFFF8A9C8.toInt(),
        0xFFF4511E.toInt() to 0xFFFFA53A.toInt(), 0xFFF6BF26.toInt() to 0xFFFFD54A.toInt(),
        0xFF33B679.toInt() to 0xFF7BD35A.toInt(), 0xFF0B8043.toInt() to 0xFF3FAE5A.toInt(),
        0xFF039BE5.toInt() to 0xFF4FC3F7.toInt(), 0xFF3F51B5.toInt() to 0xFF1565D8.toInt(),
        0xFF7986CB.toInt() to 0xFFA7A9F5.toInt(), 0xFF8E24AA.toInt() to 0xFFC79BF5.toInt(),
        0xFF616161.toInt() to 0xFFB0B7C3.toInt(),
    )
    private val palette = intArrayOf(
        0xFF1565D8.toInt(), 0xFF7BD35A.toInt(), 0xFFFFD54A.toInt(), 0xFFC79BF5.toInt(), 0xFFF8A9C8.toInt(),
        0xFFFFA53A.toInt(), 0xFF4FC3F7.toInt(), 0xFFFF6B6B.toInt(), 0xFF3FAE5A.toInt(), 0xFFA7A9F5.toInt(),
    )

    private fun ch(c: Int, s: Int) = (c shr s) and 0xFF

    private fun pretty(argb: Int): Int {
        var best = 0; var bestD = Int.MAX_VALUE
        for (g in google.keys) {
            val d = listOf(16, 8, 0).sumOf { s -> val x = ch(argb, s) - ch(g, s); x * x }
            if (d < bestD) { bestD = d; best = g }
        }
        if (bestD < 1950) return google[best]!!
        // cor desconhecida: clareia um pouco
        fun mix(s: Int) = ch(argb, s) + ((255 - ch(argb, s)) * 15 / 100)
        return (0xFF shl 24) or (mix(16) shl 16) or (mix(8) shl 8) or mix(0)
    }

    fun titleHash(t: String): Int {
        var h = 0
        for (c in t.lowercase()) h = (h * 31 + c.code) and 0x7fffffff
        return h
    }

    fun forEvent(e: Ev): Int = e.eventColor?.let { pretty(it) } ?: palette[titleHash(e.title) % palette.size]

}
