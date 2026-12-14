package br.pessoal.minha_programacao

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context

class DayWidget : AgendaWidget()
class NextWidget : AgendaWidget()
class NowWidget : AgendaWidget()
class UpcomingWidget : AgendaWidget()
class WeekWidget : AgendaWidget()
class MonthWidget : AgendaWidget()
class TwoWidget : AgendaWidget()
class MuseWidget : AgendaWidget()
class TomorrowWidget : AgendaWidget()
class SlotWidget : AgendaWidget()
class TravelWidget : AgendaWidget()
class TasksWidget : AgendaWidget()
class PairWidget : AgendaWidget()
class SpecialWidget : AgendaWidget()
class MinimalWidget : AgendaWidget()
class MorningWidget : AgendaWidget()
class TimelineWidget : AgendaWidget()

object WidgetCatalog {
    val providers = mapOf(
        "day" to DayWidget::class.java,
        "next" to NextWidget::class.java,
        "now" to NowWidget::class.java,
        "upcoming" to UpcomingWidget::class.java,
        "week" to WeekWidget::class.java,
        "month" to MonthWidget::class.java,
        "two" to TwoWidget::class.java,
        "muse" to MuseWidget::class.java,
        "tomorrow" to TomorrowWidget::class.java,
        "slot" to SlotWidget::class.java,
        "travel" to TravelWidget::class.java,
        "tasks" to TasksWidget::class.java,
        "pair" to PairWidget::class.java,
        "special" to SpecialWidget::class.java,
        "minimal" to MinimalWidget::class.java,
        "morning" to MorningWidget::class.java,
        "timeline" to TimelineWidget::class.java,
        "list" to AgendaWidget::class.java
    )
    fun ids(ctx: Context): IntArray {
        val manager = AppWidgetManager.getInstance(ctx)
        return providers.values.flatMap { manager.getAppWidgetIds(ComponentName(ctx,it)).toList() }.toIntArray()
    }
    fun mode(ctx: Context, id: Int): String {
        val name = AppWidgetManager.getInstance(ctx).getAppWidgetInfo(id)?.provider?.className
        return providers.entries.firstOrNull { it.value.name == name }?.key ?: "list"
    }
}
