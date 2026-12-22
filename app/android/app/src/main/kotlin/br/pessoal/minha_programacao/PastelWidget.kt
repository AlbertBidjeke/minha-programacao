package br.pessoal.minha_programacao

import android.app.Activity
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import android.widget.Toast
import java.time.LocalDate
import java.time.ZoneId
import java.time.temporal.ChronoUnit
import java.time.format.TextStyle
import java.util.Locale
import org.json.JSONObject

class MuseShortcut : Activity() {
    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        try { Links.openMuse(this) }
        catch (_: Exception) { Toast.makeText(this,"Não foi possível abrir o Muse.",Toast.LENGTH_SHORT).show() }
        finish()
    }
}

class TaskToggle : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        val key = intent.action?.takeIf { it.startsWith("toggle.") } ?: return
        val work = goAsync()
        CalendarReader.prefs(ctx).edit().putBoolean(key,intent.getBooleanExtra("value",true)).apply()
        Thread { try { AgendaWidget.updateAll(ctx) } finally { work.finish() } }.start()
    }
}

class WidgetData(val ctx: Context) {
    val now = System.currentTimeMillis()
    val today = LocalDate.now()
    private val prefs = CalendarReader.prefs(ctx)
    val styles by lazy { JSONObject(prefs.getString("styles","{}")!!) }
    val daily by lazy { JSONObject(prefs.getString("daily","{}")!!) }
    val visible by lazy { CalendarReader.calendars(ctx).filter { it["visible"]==true }
        .map { it["id"] as Long }.toSet() - CalendarReader.hidden(ctx) }
    private val marked by lazy {
        Owners.apply(CalendarReader.events(ctx,now-34L*86400000,now+91L*86400000)
            .filter { it.calendarId in visible }.sortedBy { it.begin }, Owners.pair(daily))
    }
    val items: List<Ev> get() = marked.first
    /** Meu / Dela / A dois por "calendário:evento". */
    val owners: Map<String,String> get() = marked.second
}

private fun Ev.on(day: LocalDate) = day in startDate..lastDate
private fun Ev.key() = "$calendarId:$eventId"

fun availableSlots(events: List<Ev>, day: LocalDate, now: Long, from: Int, until: Int): List<Pair<Long,Long>> {
    fun at(hour: Int) = day.atTime(hour,0).atZone(ZoneId.systemDefault()).toInstant().toEpochMilli()
    var start = maxOf(at(from),(now+59999)/60000*60000)
    val stop = at(until)
    val gaps = mutableListOf<Pair<Long,Long>>()
    for (e in events.filter { it.on(day) }.sortedBy { it.begin }) {
        if(e.allDay) return emptyList()
        if(e.end<=start || e.begin>=stop) continue
        if(e.begin>start) gaps.add(start to e.begin)
        start=maxOf(start,e.end)
    }
    if(start<stop) gaps.add(start to stop)
    return gaps
}

class PastelWidget(private val ctx: Context, private val data: WidgetData,
                   private val mode: String, private val settings: JSONObject,
                   private val height: Int, private val id: Int) {
    private val today=data.today
    private val now=data.now
    private val hide=settings.optBoolean("private")
    private val dark=settings.has("background") || mode=="minimal"
    private val ink=if(dark) Color.WHITE else WidgetTheme.ink
    private val flags=PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
    private val panel=RemoteViews(ctx.packageName,R.layout.pastel_widget)
    private val compact=height<160
    private val scale=ctx.resources.configuration.fontScale.coerceAtLeast(1f)
    private val width=android.appwidget.AppWidgetManager.getInstance(ctx).getAppWidgetOptions(id)
        .getInt(android.appwidget.AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH,260)
    private val wide=width>=255*scale
    private val limit=((height-54)/(49*scale)).toInt().coerceIn(1,settings.optInt("limit",4).coerceIn(1,4))
    private val selected=settings.optLong("calendar",-1)
    private val who=settings.optString("who","all")
    private val items by lazy { data.items.filter { (selected==-1L || it.calendarId==selected) && Owners.keep(data.owners[it.key()],who) } }
    private fun launch(action: String) = PendingIntent.getActivity(ctx,id,
        Intent(ctx,MainActivity::class.java).setAction("agenda.widget.$action")
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),flags)
    private fun muse() = PendingIntent.getActivity(ctx,id,Intent(ctx,MuseShortcut::class.java),flags)
    private fun title(text: String) = panel.setTextViewText(R.id.caption,text)
    private fun notice(text: String) {
        panel.setViewVisibility(R.id.notice,View.VISIBLE)
        panel.setTextViewText(R.id.notice,text)
    }
    private fun add(view: RemoteViews) = panel.addView(R.id.blocks,view)
    private fun note(text: String) {
        val row=RemoteViews(ctx.packageName,R.layout.daily_text)
        row.setTextViewText(R.id.note,text)
        row.setTextColor(R.id.note,ink)
        add(row)
    }
    private fun line(hour:String, glyph:Int, name:CharSequence, detail:String, tint:Int,
                     current:Boolean=false, action:PendingIntent=launch("today")) {
        val row=RemoteViews(ctx.packageName,R.layout.daily_line)
        if (current) row.setInt(R.id.band,"setBackgroundResource",if(dark) R.drawable.daily_dark else R.drawable.daily_mint)
        row.setImageViewResource(R.id.glyph,glyph)
        row.setInt(R.id.glyph,"setColorFilter",WidgetTheme.visible(tint,dark))
        row.setOnClickPendingIntent(R.id.band,action)
        for((key,text) in mapOf(R.id.hour to hour,R.id.subject to name,R.id.detail to detail)){
            row.setTextViewText(key,text)
            row.setTextColor(key,ink)
            if(text.isEmpty()) row.setViewVisibility(key,View.GONE)
        }
        if(settings.has("accent")) row.setTextColor(R.id.hour,settings.optLong("accent").toInt())
        if(current && wide) row.setViewVisibility(R.id.current,View.VISIBLE)
        add(row)
    }
    private fun drawEvent(e:Ev){
        val style=data.styles.optJSONObject(e.key())
        val current=!e.allDay && e.begin<=now && e.end>now
        val tint=if(hide) WidgetTheme.plum else WidgetTheme.marker(data.daily,e,style)
        val name=if(hide) "Ocupado" else style?.optString("name").orEmpty().ifBlank { e.title }
        val date=when {
            mode=="tomorrow" -> ""
            e.startDate>today -> Fmt.dm(e.startDate)
            current && !wide -> "Agora"
            else -> ""
        }
        val minutes=(e.begin-now+59999)/60000
        val info=when {
            mode=="now" && current -> "Termina às ${Fmt.hm(e.end)}"
            mode in listOf("next","travel","special") && minutes>0 && !e.allDay && minutes<1440 ->
                if(minutes<60) "Em $minutes min" else "Em ${minutes/60}h${(minutes%60).toString().padStart(2,'0')}"
            mode=="travel" && e.startDate>today -> "Faltam ${ChronoUnit.DAYS.between(today,e.startDate)} d"
            !hide && settings.optBoolean("location",true) && style?.optBoolean("hide")!=true -> e.location
            else -> ""
        }
        val hour=if(e.allDay) "Dia todo" else Fmt.hm(e.begin)
        line(hour,R.drawable.agenda_dot,Owners.label(name,data.owners[e.key()]),listOf(date,info).filter { it.isNotBlank() }.joinToString(" · "),tint,current,
            launch("day:${maxOf(today,e.startDate)}"))
    }

    private fun calendar(){
        val week=mode=="week"
        val months=if(mode=="two") 2 else 1
        if(!week && height < (if(months==2) 360 else 214)*scale){
            notice("Amplie o widget para ver a grade.")
            return
        }
        val keys=intArrayOf(R.id.date0,R.id.date1,R.id.date2,R.id.date3,R.id.date4,R.id.date5,R.id.date6)
        repeat(months){ index ->
            val start=if(week) today else today.withDayOfMonth(1).plusMonths(index.toLong())
            val month=start.month.getDisplayName(TextStyle.FULL,Locale("pt","BR")).replaceFirstChar { it.uppercase() }
            if(!week){
                if(months==1) title("$month ${start.year}") else note("$month ${start.year}")
            }
            var monday=if(week) start else start.minusDays(start.dayOfWeek.value-1L)
            val last=if(week) today.plusDays(6) else start.withDayOfMonth(start.lengthOfMonth())
            var first=true
            while(monday<=last){
                val row=RemoteViews(ctx.packageName,R.layout.date_strip)
                for((i,key) in keys.withIndex()){
                    val d=monday.plusDays(i.toLong())
                    val count=items.count { it.on(d) }
                    val suffix=if(week && count>0) "\n"+"•".repeat(minOf(count,3)) else ""
                    val prefix=if(first) (if(week && wide) Fmt.dw(d) else Fmt.dw(d).take(1))+"\n" else ""
                    val number=if(d<start || d>last) "" else d.dayOfMonth.toString()
                    row.setTextViewText(key,prefix+number+suffix)
                    row.setTextColor(key,if(d==today) Color.WHITE else ink)
                    if(number.isNotEmpty()){
                        if(d==today || count>0) row.setInt(key,"setBackgroundResource",when {
                            d==today -> R.drawable.daily_purple
                            dark -> R.drawable.daily_dark
                            else -> R.drawable.daily_grape
                        })
                        row.setOnClickPendingIntent(key,launch("day:$d"))
                    }
                }
                first=false
                add(row)
                monday=monday.plusDays(7)
            }
        }
    }

    private fun tasks(){
        val prefs=CalendarReader.prefs(ctx)
        val tasks=data.daily.optJSONObject("tasks") ?: JSONObject()
        var shown=0
        for(e in items.filter { it.activeOrFuture(today,now) }.distinctBy { it.key() }){
            val list=tasks.optJSONArray(e.key()) ?: continue
            for(i in 0 until list.length()){
                val task=list.getJSONObject(i)
                val key="toggle."+task.getString("id")
                val checked=prefs.getBoolean(key,task.optBoolean("done"))
                val intent=Intent(ctx,TaskToggle::class.java).setAction(key).putExtra("value",!checked)
                line("",if(checked) R.drawable.agenda_done else R.drawable.agenda_todo,if(hide) "Tarefa" else task.getString("name"),Fmt.dm(e.startDate),
                    if(checked) WidgetTheme.green else WidgetTheme.plum,false,
                    PendingIntent.getBroadcast(ctx,id,intent,flags))
                if(++shown>=limit) return
            }
        }
        if(shown==0) notice("Adicione tarefas a um compromisso.")
    }

    private fun slots(){
        val prefs=data.daily
        val source=if(mode=="pair"){
            val ids=prefs.optJSONArray("pair")
            if(ids==null || ids.length()!=2 || (0..1).any { ids.getLong(it) !in data.visible }){
                notice("Selecione duas agendas em Rotina → Agenda a dois.")
                return
            }
            data.items.filter { it.calendarId==ids.getLong(0) || it.calendarId==ids.getLong(1) }
        } else items
        for(i in 0L..6L){
            val d=today.plusDays(i)
            val gap=availableSlots(source,d,now,prefs.optInt("from",9),prefs.optInt("until",18))
                .filter { it.second-it.first>=1800000 }.maxByOrNull { it.second-it.first } ?: continue
            val (a,b)=gap
            val minutes=(b-a)/60000
            line("",R.drawable.agenda_clock,"${Fmt.hm(a)} – ${Fmt.hm(b)}","${if(i==0L) "Hoje" else Fmt.dm(d)} · ${minutes/60}h ${minutes%60}min livres",WidgetTheme.green,false,launch("day:$d"))
            return
        }
        notice("Sem intervalos de 30 min nos próximos 7 dias.")
    }

    fun render(): RemoteViews {
        if(mode=="muse") return RemoteViews(ctx.packageName,R.layout.muse_widget).apply {
            setOnClickPendingIntent(R.id.muse_button,muse())
        }
        panel.setViewVisibility(R.id.notice,View.GONE)
        panel.setViewVisibility(R.id.elapsed,View.GONE)
        panel.setViewVisibility(R.id.widget_muse,View.GONE)
        panel.setViewVisibility(R.id.add,View.VISIBLE)
        panel.setTextViewText(R.id.datestamp,"")
        panel.setTextViewText(R.id.add,"+")
        panel.setContentDescription(R.id.add,"Novo evento")
        panel.setInt(R.id.pastel,"setBackgroundResource",R.drawable.daily_cream)
        panel.setOnClickPendingIntent(R.id.pastel,launch("today"))
        panel.setOnClickPendingIntent(R.id.add,launch("new"))
        panel.setOnClickPendingIntent(R.id.widget_muse,muse())
        if(mode in listOf("next","slot","upcoming","pair")){
            panel.setTextViewText(R.id.add,"✦")
            panel.setContentDescription(R.id.add,"Abrir o Muse")
            panel.setOnClickPendingIntent(R.id.add,muse())
            if(height>=164 && mode=="upcoming") {
                panel.setViewVisibility(R.id.widget_muse,View.VISIBLE)
                panel.setViewVisibility(R.id.add,View.GONE)
            }
        }
        if(dark){
            val opacity=settings.optInt("opacity",if(mode=="minimal") 0 else 90)
            panel.setInt(R.id.pastel,"setBackgroundColor",((opacity*255/100) shl 24) or (settings.optInt("background",0x251934) and 0xffffff))
        }
        val hour=java.time.LocalTime.now().hour
        val showSky=wide && mode in listOf("day","morning","timeline","now","next")
        panel.setViewVisibility(R.id.horizon,if(showSky) View.VISIBLE else View.GONE)
        if(showSky) panel.setImageViewResource(R.id.horizon,WidgetTheme.sky(hour))
        for(key in listOf(R.id.caption,R.id.datestamp,R.id.notice,R.id.widget_muse)) panel.setTextColor(key,ink)
        panel.removeAllViews(R.id.blocks)
        val heading=when(mode) {
            "day" -> "Minha agenda"
            "next" -> if(wide) "Próximo compromisso" else "Próximo"
            "now" -> "Agora"
            "upcoming" -> "A seguir"
            "week" -> "Minha semana"
            "two" -> "Dois meses"
            "tomorrow" -> "Amanhã"
            "slot" -> "Tempo livre"
            "travel" -> "Viagens"
            "tasks" -> "Checklist"
            "pair" -> "Nosso tempo"
            "special" -> "Datas especiais"
            "morning" -> when(hour){ in 6..11 -> "Bom dia!"; in 12..17 -> "Boa tarde!"; else -> "Boa noite!" }
            "timeline" -> "Linha do tempo"
            else -> "Agenda"
        }
        title(heading)
        if(mode in listOf("day","morning","timeline") && wide)
            panel.setTextViewText(R.id.datestamp,"${Fmt.dw(today)}, ${today.dayOfMonth}")
        if(!CalendarReader.granted(ctx)){
            notice("Abra o app para permitir o acesso à agenda.")
            return panel
        }
        try {
            when(mode){
                "month","week","two" -> calendar()
                "tasks" -> tasks()
                "slot","pair" -> slots()
                else -> schedule()
            }
        } catch (_: Exception){
            panel.removeAllViews(R.id.blocks)
            notice("Abra o app para atualizar a agenda.")
        }
        return panel
    }

    private fun schedule(){
        val active=items.filter { it.activeOrFuture(today,now) }
        val future=active.filter { if(it.allDay) it.startDate>today else it.begin>now }
        val remaining=active.filter { it.on(today) }
        val events=when(mode){
            "day" -> items.filter { it.on(today) }.let { if(it.size<=limit) it else remaining.ifEmpty { it.takeLast(limit) } }
            "timeline","morning" -> remaining
            "now" -> remaining.filter { !it.allDay && it.begin<=now }.ifEmpty { remaining.filter { it.allDay } }.take(1)
            "tomorrow" -> items.filter { it.on(today.plusDays(1)) }
            "travel","special" -> active.filter {
                val category=data.styles.optJSONObject(it.key())?.optString("category").orEmpty()
                if(mode=="travel") AgendaWidget.isTrip(it, data.styles.optJSONObject(it.key()))
                else category in listOf("bday","wedding") || Regex("aniversário|aniversario|casamento|bodas|niver|birthday",RegexOption.IGNORE_CASE).containsMatchIn(it.title)
            }
            "next" -> future.take(1)
            "minimal" -> active.take(1)
            else -> future
        }
        if(mode=="morning" && !hide && !compact) {
            val weather=data.daily.optJSONObject("forecast")?.optString(today.toString()).orEmpty()
            if(weather.isNotBlank()) note(weather)
        }
        if(events.isEmpty()) { notice(if(mode=="now") "Horário livre" else "Sem compromissos neste período"); return }
        val rows=if(mode=="upcoming" && height>=164) ((height-92)/(49*scale)).toInt().coerceIn(1,limit) else limit
        val count=if(mode=="morning" && !compact) minOf(rows,((height-82)/49).coerceAtLeast(1)) else rows
        events.take(count).forEach { drawEvent(it) }
        if(mode in listOf("now","timeline")){
            val e=events.firstOrNull { !it.allDay && it.begin<=now && it.end>now }
            if(e!=null && height>=(minOf(count,events.size)*49+70)){
                panel.setViewVisibility(R.id.elapsed,View.VISIBLE)
                panel.setProgressBar(R.id.elapsed,100,((now-e.begin)*100/(e.end-e.begin)).toInt(),false)
            }
        }
    }
}
