package br.pessoal.minha_programacao

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.provider.CalendarContract

/** Atalhos para outros apps: Muse, novo evento no Google Agenda e rota no Google Maps. */
object Links {
    /**
     * Abre o app Muse (da Meta). Procura entre os apps instalados pelo nome, então funciona
     * mesmo sem saber o nome técnico do pacote. Se não achar, abre a Play Store.
     * Devolve "opened" ou "store".
     */
    fun openMuse(act: Activity): String {
        val pm = act.packageManager
        val launchers = pm.queryIntentActivities(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER), 0)
        val candidates = launchers.mapNotNull { ri ->
            val pkg = ri.activityInfo.packageName
            val label = ri.loadLabel(pm).toString().trim()
            val l = label.lowercase()
            val score = when {
                l == "muse" || l == "muse from meta" || l == "meta muse" -> 3
                l.startsWith("muse") && (pkg.contains("meta") || pkg.contains("facebook")) -> 3
                l.contains("muse") && (pkg.contains("meta") || pkg.contains("facebook")) -> 2
                l.startsWith("muse") -> 1
                else -> 0
            }
            if (score > 0 && pkg != act.packageName) Pair(score, pkg) else null
        }.sortedByDescending { it.first }
        for ((_, pkg) in candidates) {
            val launch = pm.getLaunchIntentForPackage(pkg) ?: continue
            act.startActivity(launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            return "opened"
        }
        openUrl(act, "market://search?q=Muse%20from%20Meta&c=apps", "https://play.google.com/store/search?q=Muse%20from%20Meta&c=apps")
        return "store"
    }

    // A simple launcher-name prefix is not sufficient to receive a personal request.
    fun museTarget(act: Activity): String? {
        val pm = act.packageManager
        val launch = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        return pm.queryIntentActivities(launch,0).filter { candidate ->
            candidate.loadLabel(pm).toString().trim().lowercase() in setOf("muse","muse from meta","meta muse")
        }.map { it.activityInfo.packageName }.distinct().singleOrNull()?.takeIf { pkg ->
            pm.queryIntentActivities(textIntent(pkg),0).any { it.activityInfo.exported && it.activityInfo.packageName==pkg }
        }
    }

    private fun textIntent(pkg: String) = Intent(Intent.ACTION_SEND).apply {
        type="text/plain"
        setPackage(pkg)
    }

    fun sendMuse(act: Activity, target: String, text: String): Boolean {
        if(text.isBlank() || target.isBlank() || museTarget(act)!=target) return false
        return try {
            val send=textIntent(target).putExtra(Intent.EXTRA_TEXT,text)
            act.startActivity(Intent.createChooser(send,"Enviar ao Muse"))
            true
        } catch (_: Exception) { false }
    }

    /** Tela de novo evento do Google Agenda (ou do app de agenda do celular). */
    fun newEvent(act: Activity) {
        act.startActivity(Intent(Intent.ACTION_INSERT).setData(CalendarContract.Events.CONTENT_URI))
    }

    /** Google Maps com a rota até o local do compromisso. */
    fun openMap(act: Activity, place: String) {
        val q = Uri.encode(place)
        openUrl(act, "https://www.google.com/maps/dir/?api=1&destination=$q", "geo:0,0?q=$q")
    }

    private fun openUrl(act: Activity, first: String, fallback: String) {
        try {
            act.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(first)))
        } catch (e: ActivityNotFoundException) {
            act.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(fallback)))
        }
    }
}
