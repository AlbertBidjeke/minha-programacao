package br.pessoal.minha_programacao

import android.graphics.Color
import org.json.JSONObject

internal object WidgetTheme {
    val ink = 0xff3d203d.toInt()
    val plum = 0xff792b78.toInt()
    val green = 0xff276947.toInt()

    fun sky(hour: Int) = when (hour) {
        in 6..11 -> R.drawable.horizon_morning
        in 12..15 -> R.drawable.horizon_day
        in 16..17 -> R.drawable.horizon_evening
        else -> R.drawable.horizon_night
    }

    fun visible(tint: Int, dark: Boolean): Int {
        if (!dark || Color.luminance(tint) >= .32f) return tint
        fun lift(v: Int) = (v + (255-v)*.48).toInt()
        return Color.rgb(lift(Color.red(tint)),lift(Color.green(tint)),lift(Color.blue(tint)))
    }

    // New Android events can appear between Flutter synchronizations.
    fun marker(daily: JSONObject, e: Ev, style: JSONObject?): Int {
        val key = "${e.calendarId}:${e.eventId}"
        val markers = daily.optJSONObject("markers")
        if (markers != null && markers.has(key)) return markers.getLong(key).toInt()
        val text = (e.title+" "+e.desc).lowercase()
        return when {
            AgendaWidget.isTrip(e,style) -> 0xff19756f.toInt()
            Regex("folga|f[ée]rias|descanso|day ?off|feriado|recesso|formatura|cola[çc][ãa]o|gradua").containsMatchIn(text) -> 0xff357460.toInt()
            Regex("casamento|noivado|bodas|wedding|anivers[áa]rio|niver|birthday").containsMatchIn(text) -> 0xffad4269.toInt()
            Regex("m[ée]dic|consulta|exame|dentista|terapia").containsMatchIn(text) -> 0xff246499.toInt()
            Regex("reuni[ãa]o|meeting|treinamento|workshop|apresenta").containsMatchIn(text) -> 0xff634993.toInt()
            Regex("encontro|jantar|cinema|show").containsMatchIn(text) -> 0xffad4269.toInt()
            Regex("caf[eé]|manicure|unha|salão|pedicure|almoço|restaurante").containsMatchIn(e.title.lowercase()) -> 0xffa85833.toInt()
            e.eventColor != null -> Palette.forEvent(e)
            else -> plum
        }
    }
}
