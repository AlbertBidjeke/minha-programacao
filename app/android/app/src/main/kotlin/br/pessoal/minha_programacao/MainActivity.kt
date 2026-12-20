package br.pessoal.minha_programacao

import android.Manifest
import android.app.Activity
import android.app.NotificationManager
import android.appwidget.AppWidgetManager
import android.content.ClipData
import android.content.ComponentName
import android.content.ContentUris
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.net.Uri
import android.os.Build
import android.provider.CalendarContract
import android.provider.MediaStore
import android.provider.Settings
import android.speech.RecognizerIntent
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import kotlin.math.max
import kotlin.math.min

/**
 * Ponte entre o app (Flutter) e o Android.
 * Lê a agenda que já está no celular (o Android sincroniza o Google Agenda sozinho):
 * sem login e sem servidor, só a permissão "Agenda" do próprio Android.
 */
class MainActivity : FlutterActivity() {
    private val speechReq = 4061
    private var speechReply: MethodChannel.Result? = null
    private var writeResult: MethodChannel.Result? = null
    private val calReq = 4021
    private val notifReq = 4022
    private var fileResult: MethodChannel.Result? = null
    private val pickReq = 4031
    private var calResult: MethodChannel.Result? = null
    private var notifResult: MethodChannel.Result? = null
    private var notifThen: (() -> Unit)? = null
    private var pickResult: MethodChannel.Result? = null

    override fun onNewIntent(incoming: Intent) {
        super.onNewIntent(incoming)
        setIntent(incoming)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "agenda/calendar").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    // --- agenda ---
                    "writePermission" -> {
                        if (checkSelfPermission(Manifest.permission.WRITE_CALENDAR) == PackageManager.PERMISSION_GRANTED)
                            result.success(true)
                        else if (writeResult != null) result.success(false)
                        else {
                            writeResult = result
                            requestPermissions(arrayOf(Manifest.permission.WRITE_CALENDAR), 4032)
                        }
                    }
                    "saveEvent" -> background(result) { CalendarWriter.save(this, call) }
                    "shiftEvents" -> background(result) { CalendarWriter.shift(this, call) }
                    "taskChanges" -> result.success(CalendarReader.prefs(this).all.filterKeys { it.startsWith("toggle.") })
                    "ackTasks" -> {
                        val prefs = CalendarReader.prefs(this)
                        val edit = prefs.edit()
                        call.argument<Map<String,Boolean>>("values")?.forEach { (key,v) ->
                            if(key.startsWith("toggle.") && prefs.all[key]==v) edit.remove(key)
                        }
                        edit.apply()
                        result.success(true)
                    }
                    "widgetAction" -> {
                        val action = intent?.action?.takeIf { it.startsWith("agenda.widget.") }
                        if(action!=null) intent.action=null
                        result.success(action?.removePrefix("agenda.widget."))
                    }
                    "widgetIds" -> result.success(WidgetCatalog.ids(this).toList())
                    "widgetStyle" -> {
                        val key = "widget." + call.argument<Number>("id")!!.toInt()
                        val prefs = CalendarReader.prefs(this)
                        val value = call.argument<String>("value")
                        if (value != null) prefs.edit().putString(key, value).apply()
                        background(result) {
                            if (value != null) AgendaWidget.updateAll(this)
                            prefs.getString(key, null) ?: org.json.JSONObject().put("mode",WidgetCatalog.mode(this,call.argument<Number>("id")!!.toInt())).toString()
                        }
                    }
                    "status" -> result.success(status())
                    "request" -> requestCalendar(result)
                    "openSettings" -> { startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null))); result.success(true) }
                    "openCalendarApp" -> {
                        val launch = packageManager.getLaunchIntentForPackage("com.google.android.calendar")
                        startActivity(launch?.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) ?: Intent(Settings.ACTION_SYNC_SETTINGS))
                        result.success(true)
                    }
                    "enableCalendar" -> {
                        val id = call.argument<Number>("id")!!.toLong()
                        if (checkSelfPermission(Manifest.permission.WRITE_CALENDAR) != PackageManager.PERMISSION_GRANTED) result.success(false)
                        else background(result) { CalendarReader.enableCalendar(this, id) }
                    }
                    "syncCalendars" -> result.success(CalendarReader.requestSync(this))
                    "openSync" -> { startActivity(Intent(Settings.ACTION_SYNC_SETTINGS)); result.success(true) }
                    "openNotifications" -> {
                        startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                            .putExtra(Settings.EXTRA_APP_PACKAGE, packageName))
                        result.success(true)
                    }
                    "calendars" -> background(result) {
                        CalendarReader.calendars(this)
                    }
                    "events" -> {
                        val from = call.argument<Number>("from")!!.toLong()
                        val to = call.argument<Number>("to")!!.toLong()
                        background(result) {
                            CalendarReader.events(this, from, to).map { it.toMap() }
                        }
                    }
                    "openEvent", "editEvent" -> {
                        val id = call.argument<Number>("id")!!.toLong()
                        val action = if (call.method == "editEvent") Intent.ACTION_EDIT else Intent.ACTION_VIEW
                        startActivity(Intent(action, ContentUris.withAppendedId(CalendarContract.Events.CONTENT_URI, id))
                            .putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME, call.argument<Number>("begin")!!.toLong())
                            .putExtra(CalendarContract.EXTRA_EVENT_END_TIME, call.argument<Number>("end")!!.toLong()))
                        result.success(true)
                    }
                    "setHidden" -> {
                        val ids = (call.argument<List<Any>>("ids") ?: emptyList()).map { it.toString() }.toSet()
                        val update = CalendarReader.prefs(this).edit().putStringSet("hidden", ids)
                        call.argument<String>("styles")?.let { update.putString("styles",it) }
                        call.argument<String>("daily")?.let { update.putString("daily",it) }
                        update.apply()
                        background(result) { AgendaWidget.updateAll(this); true }
                    }

                    // --- widget ---
                    "refreshWidget" -> { AgendaWidget.updateAll(this); result.success(true) }
                    "widgetCount" -> result.success(AgendaWidget.count(this))
                    "pinWidget" -> {
                        val mgr = getSystemService(AppWidgetManager::class.java)
                        if (mgr != null && mgr.isRequestPinAppWidgetSupported) {
                            val provider = WidgetCatalog.providers[call.argument<String>("mode")] ?: DayWidget::class.java
                            result.success(mgr.requestPinAppWidget(ComponentName(this, provider), null, null))
                        } else result.success(false)
                    }

                    // --- resumo da semana ---
                    "alerts" -> {
                        val raw = call.argument<String>("settings")!!
                        if (notifGranted() || !RoutineJob.enabled(org.json.JSONObject(raw))) {
                            RoutineJob.configure(this,raw); result.success(true)
                        } else askNotif(result) { RoutineJob.configure(this,raw) }
                    }
                    "weeklyStatus" -> result.success(mapOf("enabled" to Weekly.enabled(this), "notif" to notifGranted()))
                    "setWeekly" -> {
                        val on = call.argument<Boolean>("on") == true
                        when {
                            !on -> { Weekly.enable(this, false); result.success(false) }
                            notifGranted() -> { Weekly.enable(this, true); result.success(true) }
                            else -> askNotif(result) { Weekly.enable(this, true) }
                        }
                    }

                    // --- compromissos novos ---
                    "newEvents" -> background(result) {
                        NewEvents.scanAndNotify(this)
                        mapOf("ids" to NewEvents.newIds(this).toList(), "notify" to NewEvents.notifyEnabled(this))
                    }
                    "clearNew" -> { NewEvents.clear(this); result.success(true) }
                    "setNotifyNew" -> {
                        val on = call.argument<Boolean>("on") == true
                        when {
                            !on -> { NewEvents.setNotify(this, false); result.success(false) }
                            notifGranted() -> { NewEvents.setNotify(this, true); result.success(true) }
                            else -> askNotif(result) { NewEvents.setNotify(this, true) }
                        }
                    }

                    // --- atalhos ---
                    "listen" -> {
                        if(speechReply!=null) {
                            result.error("busy","Reconhecimento em andamento",null)
                        } else {
                            val ask = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                                .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL,RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                                .putExtra(RecognizerIntent.EXTRA_LANGUAGE,"pt-BR")
                                .putExtra(RecognizerIntent.EXTRA_MAX_RESULTS,1)
                                .putExtra(RecognizerIntent.EXTRA_PROMPT,"Diga o pedido para o Muse ou o compromisso")
                            speechReply=result
                            try {
                                startActivityForResult(ask,speechReq)
                            } catch (_: Exception) {
                                speechReply=null
                                result.error("unavailable","Reconhecimento de voz indisponível",null)
                            }
                        }
                    }
                    "museTarget" -> result.success(Links.museTarget(this))
                    "sendMuse" -> result.success(Links.sendMuse(this,call.argument<String>("target").orEmpty(),call.argument<String>("text").orEmpty()))
                    "openMuse" -> result.success(Links.openMuse(this))
                    "newEvent" -> { Links.newEvent(this); result.success(true) }
                    "openMap" -> { Links.openMap(this, call.argument<String>("place")!!); result.success(true) }
                    "testWeekly" -> background(result) { Weekly.post(this); true }

                    // --- fotos ---
                    "attach" -> {
                        check(fileResult == null)
                        val picker = Intent(Intent.ACTION_OPEN_DOCUMENT).setType("*/*")
                            .addCategory(Intent.CATEGORY_OPENABLE)
                            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
                        @Suppress("DEPRECATION") startActivityForResult(picker, 4051)
                        fileResult = result
                    }
                    "releaseFile" -> {
                        val file = Uri.parse(call.argument<String>("uri")!!)
                        contentResolver.releasePersistableUriPermission(file,Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        result.success(true)
                    }
                    "openFile" -> {
                        val uri = Uri.parse(call.argument<String>("uri")!!)
                        require(uri.scheme == "content")
                        startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(uri, contentResolver.getType(uri) ?: "*/*")
                            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
                        result.success(true)
                    }
                    "pickPhoto" -> {
                        pickResult = result
                        val i = if (Build.VERSION.SDK_INT >= 33) Intent(MediaStore.ACTION_PICK_IMAGES)
                                else Intent(Intent.ACTION_GET_CONTENT).setType("image/*").addCategory(Intent.CATEGORY_OPENABLE)
                        @Suppress("DEPRECATION") startActivityForResult(i, pickReq)
                    }
                    "deletePhoto" -> {
                        val p = call.argument<String>("path")
                        if (p != null && p.startsWith(File(filesDir, "photos").absolutePath)) File(p).delete()
                        result.success(true)
                    }

                    // --- compartilhar imagem ---
                    "shareImage" -> {
                        val pdf = call.argument<Boolean>("pdf") == true
                        val rows = call.argument<List<String>>("rows")
                        val bytes = call.argument<ByteArray>("png")
                        Thread {
                            try {
                                val file = AgendaExport.write(File(cacheDir,"share"),bytes,pdf,rows)
                                val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider",file)
                                val send = Intent(Intent.ACTION_SEND).setType(if (pdf) "application/pdf" else "image/png")
                                    .putExtra(Intent.EXTRA_STREAM,uri).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                send.clipData=ClipData.newRawUri("",uri)
                                runOnUiThread {
                                    try {
                                        startActivity(Intent.createChooser(send,"Compartilhar programação"))
                                        result.success(true)
                                    } catch (_: Exception) { result.error("share","Falha ao compartilhar",null) }
                                }
                            } catch (_: Exception) { runOnUiThread { result.error("share","Falha ao exportar",null) } }
                        }.start()
                    }
                    // --- atualizações (GitHub) ---
                    "appInfo" -> result.success(mapOf("version" to Updater.versionName(this), "abi" to Updater.abi()))
                    "checkUpdate" -> {
                        val repo = call.argument<String>("repo")!!
                        background(result) { Updater.latest(repo) }
                    }
                    "downloadUpdate" -> {
                        val url = call.argument<String>("url")!!
                        background(result) { Updater.download(this, url) }
                    }
                    "installUpdate" -> {
                        val path = call.argument<String>("path")!!
                        if (!Updater.canInstall(this)) result.success("needPermission")
                        else { Updater.install(this, path); result.success("installing") }
                    }
                    "openInstallPermission" -> { Updater.openInstallPermission(this); result.success(true) }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("erro", e.message, null)
            }
        }
    }

    /** Roda fora da tela principal e devolve o resultado ao app. */
    private fun background(result: MethodChannel.Result, work: () -> Any?) {
        Thread {
            try {
                val r = work()
                runOnUiThread { result.success(r) }
            } catch (e: Exception) {
                runOnUiThread { result.error("rede", e.message, null) }
            }
        }.start()
    }

    /* ---------------- permissões ---------------- */
    private fun askNotif(result: MethodChannel.Result, then: () -> Unit) {
        if (Build.VERSION.SDK_INT < 33 || notifResult != null) {
            result.success(false)
            return
        }
        notifResult = result
        notifThen = then
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), notifReq)
    }

    private fun notifGranted() = getSystemService(NotificationManager::class.java).areNotificationsEnabled() &&
        (Build.VERSION.SDK_INT < 33 ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED)

    /** "granted", "ask" (ainda dá para pedir) ou "blocked" (só pelas configurações) */
    private fun status(): String {
        if (CalendarReader.granted(this)) return "granted"
        val askedBefore = CalendarReader.prefs(this).getBoolean("asked", false)
        val rationale = shouldShowRequestPermissionRationale(Manifest.permission.READ_CALENDAR)
        return if (askedBefore && !rationale) "blocked" else "ask"
    }

    private fun requestCalendar(result: MethodChannel.Result) {
        if (CalendarReader.granted(this)) { result.success("granted"); return }
        calResult = result
        CalendarReader.prefs(this).edit().putBoolean("asked", true).apply()
        requestPermissions(arrayOf(Manifest.permission.READ_CALENDAR), calReq)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        when (requestCode) {
            4032 -> {
                writeResult?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
                writeResult = null
            }
            calReq -> {
                calResult?.success(status()); calResult = null
                AgendaWidget.updateAll(this)
            }
            notifReq -> {
                val ok = notifGranted()
                if (ok) try { notifThen?.invoke() } catch (_: Exception) {
                    notifResult?.error("avisos","Falha ao configurar avisos",null)
                    notifResult = null
                }
                notifThen = null
                notifResult?.success(ok); notifResult = null
            }
        }
    }

    /* ---------------- fotos ---------------- */
    @Deprecated("startActivityForResult")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION") super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == speechReq) {
            val reply = speechReply
            speechReply = null
            when (resultCode) {
                Activity.RESULT_CANCELED -> reply?.success(null)
                Activity.RESULT_OK -> reply?.success(data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)?.firstOrNull().orEmpty())
                else -> reply?.error("speech","Não consegui ouvir o pedido",null)
            }
            return
        }
        if (requestCode == 4051) {
            val reply = fileResult
            fileResult = null
            val file = data?.data
            if (resultCode != Activity.RESULT_OK || file == null) { reply?.success(null); return }
            try {
                contentResolver.takePersistableUriPermission(file, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                val name = contentResolver.query(file, arrayOf(android.provider.OpenableColumns.DISPLAY_NAME), null, null, null)
                    ?.use { if (it.moveToFirst()) it.getString(0) else null } ?: "Arquivo"
                reply?.success(mapOf("name" to name, "uri" to file.toString()))
            } catch (_: Exception) { reply?.error("arquivo","Sem acesso ao arquivo",null) }
            return
        }
        if (requestCode != pickReq) return
        val res = pickResult; pickResult = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) { res?.success(null); return }
        Thread {
            val path = try { savePhoto(uri) } catch (e: Exception) { null }
            runOnUiThread { res?.success(path) }
        }.start()
    }

    /** Copia a foto escolhida para dentro do app, menor (até 900 px) e na posição certa. */
    private fun savePhoto(uri: Uri): String? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        contentResolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, bounds) }
        var sample = 1
        while (max(bounds.outWidth, bounds.outHeight) / (sample * 2) >= 900) sample *= 2
        val bmp = contentResolver.openInputStream(uri)?.use {
            BitmapFactory.decodeStream(it, null, BitmapFactory.Options().apply { inSampleSize = sample })
        } ?: return null
        val orientation = try {
            contentResolver.openInputStream(uri)?.use { ExifInterface(it).getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL) }
                ?: ExifInterface.ORIENTATION_NORMAL
        } catch (e: Exception) { ExifInterface.ORIENTATION_NORMAL }
        val degrees = when (orientation) {
            ExifInterface.ORIENTATION_ROTATE_90 -> 90f
            ExifInterface.ORIENTATION_ROTATE_180 -> 180f
            ExifInterface.ORIENTATION_ROTATE_270 -> 270f
            else -> 0f
        }
        val scale = min(1f, 900f / max(bmp.width, bmp.height))
        val m = Matrix().apply { postScale(scale, scale); postRotate(degrees) }
        val out = Bitmap.createBitmap(bmp, 0, 0, bmp.width, bmp.height, m, true)
        val dir = File(filesDir, "photos").apply { mkdirs() }
        val f = File(dir, "${System.currentTimeMillis()}.jpg")
        FileOutputStream(f).use { out.compress(Bitmap.CompressFormat.JPEG, 85, it) }
        return f.absolutePath
    }
}
