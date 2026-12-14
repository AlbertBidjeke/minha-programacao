package br.pessoal.minha_programacao

import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.provider.CalendarContract.Events
import android.provider.CalendarContract.Attendees
import io.flutter.plugin.common.MethodCall
import java.util.TimeZone

/** Only standalone events. Re-read identity and permissions at the time of writing. */
object CalendarWriter {
    @Synchronized
    fun save(ctx: Context, call: MethodCall): Long {
        fun number(key: String) = requireNotNull(call.argument<Number>(key)).toLong()
        val calendar = number("calendar")
        check(CalendarReader.calendars(ctx).any { it["id"] == calendar && it["writable"] == true })
        val id = call.argument<Number>("id")?.toLong()
        val resolver = ctx.contentResolver
        val uri = id?.let { ContentUris.withAppendedId(Events.CONTENT_URI, it) }
        var zone = TimeZone.getDefault().id
        if (uri != null) {
            val cols = arrayOf(Events.CALENDAR_ID, Events.DTSTART, Events.DTEND, Events.RRULE,
                Events.RDATE, Events.ORIGINAL_ID, Events.EVENT_LOCATION, Events.EVENT_TIMEZONE, Events.TITLE, Events.DELETED, Events.ORIGINAL_SYNC_ID)
            resolver.query(uri, cols, null, null, null).use { c ->
                check(c != null && c.moveToFirst() && c.getLong(0) == calendar &&
                    c.getLong(1) == number("originalBegin") && c.getLong(2) == number("originalEnd") &&
                    c.getString(3).isNullOrEmpty() && c.getString(4).isNullOrEmpty() &&
                    c.isNull(5) && c.getString(6).orEmpty() == call.argument<String>("originalLocation") && c.getInt(9) == 0 && c.isNull(10))
                check(c.getString(8)?.trim().orEmpty().ifEmpty { "(Sem título)" } == call.argument<String>("originalTitle"))
                if (!c.getString(7).isNullOrBlank()) zone = c.getString(7)
            }
            resolver.query(Attendees.CONTENT_URI, arrayOf(Attendees.ATTENDEE_RELATIONSHIP),
                "${Attendees.EVENT_ID} = ?", arrayOf(id.toString()), null).use { guests ->
                checkNotNull(guests)
                while (guests.moveToNext()) check(guests.getInt(0) == Attendees.RELATIONSHIP_ORGANIZER)
            }
            if (call.argument<Boolean>("delete") == true) {
                check(resolver.delete(uri, null, null) == 1)
                return requireNotNull(id)
            }
        }
        val start = number("begin")
        val end = number("end")
        val title = requireNotNull(call.argument<String>("title")).trim()
        val allDay = call.argument<Boolean>("allDay") == true
        require(end > start && title.isNotEmpty())
        val data = ContentValues().apply {
            if (uri == null) put(Events.CALENDAR_ID, calendar)
            put(Events.DTSTART, start)
            put(Events.DTEND, end)
            put(Events.ALL_DAY, if (allDay) 1 else 0)
            put(Events.EVENT_TIMEZONE, if (allDay) "UTC" else zone)
            put(Events.TITLE, title)
            put(Events.EVENT_LOCATION, call.argument<String>("location").orEmpty())
        }
        if (uri == null) return ContentUris.parseId(checkNotNull(resolver.insert(Events.CONTENT_URI, data)))
        check(resolver.update(uri, data, null, null) == 1)
        return requireNotNull(id)
    }
}
