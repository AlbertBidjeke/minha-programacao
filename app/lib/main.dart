import 'package:flutter/foundation.dart' show LicenseRegistry, LicenseEntryWithLineBreaks;
import 'week.dart';
import 'planning.dart';
import 'preferences_ui.dart';
import 'event_tools.dart';
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'model.dart';
import 'widgets.dart';
import 'share.dart';
import 'update.dart';
import 'look.dart';
import 'customize.dart';

import 'routine.dart';
import 'overview.dart';
import 'weather.dart';
part 'changes.dart';
part 'studio.dart';
part 'batch_editor.dart';
part 'trip_details.dart';
part 'week_planner.dart';
part 'alert_settings.dart';

const _ch = MethodChannel('agenda/calendar');

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(()async*{for(final name in ['inter','dmserifdisplay','caveat']){yield LicenseEntryWithLineBreaks([name],await rootBundle.loadString('assets/fonts/$name-OFL.txt'));}});
  runApp(const AgendaApp());
}

void applySystemBars() {
  final b = th.dark ? Brightness.light : Brightness.dark;
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
    statusBarColor: Colors.transparent, statusBarIconBrightness: b,
    systemNavigationBarColor: th.bg.last, systemNavigationBarIconBrightness: b,
  ));
}

class AgendaApp extends StatelessWidget {
  const AgendaApp({super.key});
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: lookChanged,
      builder: (context, _, _) {
        applySystemBars();
        final scheme = ColorScheme.fromSeed(seedColor: th.accent, brightness: th.dark ? Brightness.dark : Brightness.light)
            .copyWith(primary: th.accent, onPrimary: th.onAccent, surface: th.sheet, onSurface: th.fg);
        return MaterialApp(
          title: 'Minha Programação',
          locale: const Locale('pt','BR'),
          supportedLocales: const [Locale('pt','BR')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            colorScheme: scheme, useMaterial3: true,
            fontFamily: 'Inter',
            scaffoldBackgroundColor: th.bg[1],
            appBarTheme:AppBarTheme(backgroundColor:th.bg[1],foregroundColor:fg,centerTitle:false,scrolledUnderElevation:0,titleTextStyle:serif(25)),
            inputDecorationTheme:InputDecorationTheme(filled:true,fillColor:fg.withValues(alpha:.055),border:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:BorderSide.none),focusedBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:BorderSide(color:gold,width:1.5))),
            snackBarTheme:SnackBarThemeData(behavior:SnackBarBehavior.floating,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16))),
            bottomSheetTheme:BottomSheetThemeData(backgroundColor:th.sheet,showDragHandle:true),
          ),
          home: const Home(),
        );
      },
    );
  }
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  SharedPreferences? prefs;
  String perm = 'loading'; // loading | granted | ask | blocked
  bool _writing = false;
  List<String> homeOrder=initialOrder;
  int groupSize=4;
 String view='Completa';
 bool swipe=true, drag=true;
 Map<String,dynamic> local={};

  Future<void> _layout()async{
    final order=await organize(context,homeOrder);
    if(order==null||!mounted)return;
    setState(()=>homeOrder=order);
    await prefs?.setStringList('homeOrder',order);
  }

  Widget _group(String title,List<CalEvent> items){
    if(items.isEmpty)return const SizedBox.shrink();
    return Padding(padding:const EdgeInsets.only(bottom:14),child:Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(title,style:serif(22)),
      for(final e in items.take(groupSize))ListTile(contentPadding:EdgeInsets.zero,leading:Icon(e.type.icon,color:e.color),title:Text(e.title),subtitle:Text('${e.dateLabel().$1} · ${e.dateLabel().$2}'),onTap:()=>_cardOptions(e)),
    ])));
  }
  bool demo = false;
  List<CalEvent> all = [];
  List<Map> calendars = [];
  Set<int> hidden = {};
  late DateTime start;
  DateTime? lastSync;
  bool syncing = false, syncFailed = false, notificationsBlocked = false;
  int refreshId = 0;

  DateTime? rangeStart, rangeEnd;
  bool get covered => demo || (rangeStart != null && !start.isBefore(rangeStart!) &&
      !DateTime(start.year, start.month + 2).isAfter(rangeEnd!));
  final scroll = ScrollController();

  Map<String, String> photos = {};
  Map<String, EventStyle> styles = {};
  bool weekly = false;
  Set<int> newIds = {};
  bool notifyNew = false;
  final updater = Updater(_ch);
  UpdateInfo? upd;
  String updState = 'idle'; // idle | downloading | permission
  int tab = 0, selectedDay = 0;
  void _changeTab(int i) {
    if (i == 3) { _menu(); return; }
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() { tab = i; selectedDay = 0; });
    if (i == 0) _goToday();
  }

  String? updPath;
  bool returningFromSettings = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    lookChanged.addListener(_onLook);
    final t = today();
    start = DateTime(t.year, t.month);
    _init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    lookChanged.removeListener(_onLook);
    scroll.dispose();
    super.dispose();
  }

  void _onLook() { if (mounted) setState(() {}); }

  // Ao voltar para o app (ou das configurações), atualiza sozinho.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      _check();
      if (returningFromSettings && updPath != null) {
        returningFromSettings = false;
        _installUpdate(resumed: true);
      } else {
        _autoCheckUpdate();
      }
    }
  }

  Future<void> _init() async {
    prefs = await SharedPreferences.getInstance();
    hidden = (prefs!.getStringList('hidden') ?? []).map(int.parse).toSet();
    look.load(prefs!);
 try{local=jsonDecode(prefs!.getString('studio')??'{}');} on FormatException {local={};}
 view=local['view']??view;
 drag=local['drag']??true;
 swipe=local['swipe']??true;
    groupSize=prefs!.getInt('groupSize')??4;
    homeOrder=prefs!.getStringList('homeOrder')??initialOrder;
    customCategories.clear();
    try{customCategories.addAll(Map<String,Map>.from(jsonDecode(prefs!.getString('customCategories')??'{}')));}catch(_){}

    lookChanged.value++;
    try { photos = Map<String, String>.from(jsonDecode(prefs!.getString('photos') ?? '{}') as Map); } catch (_) {}
    try {
      final data = jsonDecode(prefs!.getString('eventStyles') ?? '{}') as Map;
      styles = {for (final entry in data.entries) entry.key as String: EventStyle.fromJson(entry.value)};
    } catch (_) { styles = {}; }
    try { await updater.loadInfo(); } catch (_) {}
    await _check();
    _autoCheckUpdate();
  }

  // Uma resposta antiga não deve substituir dados de uma atualização mais recente.
  Future<void> _check({bool request = false}) async {
    if (!mounted) return;
    final id = ++refreshId;
    bool current() => mounted && id == refreshId;
    setState(() => syncing = true);
    try {
      final p = await _ch.invokeMethod<String>(request ? 'request' : 'status');
      if (!current()) return;
      if (p == null) throw StateError('Permissão desconhecida');
      setState(() {
        perm = p;
        if (request) {
          demo = false;
          final t = today();
          start = DateTime(t.year, t.month);
        }
        if (p != 'granted') {
          all = [];
          calendars = [];
          lastSync = rangeStart = rangeEnd = null;
          newIds = {};
        }
      });
      if (p != 'granted') return;
      final t = today();
      final cals = await _ch.invokeListMethod<Map>('calendars');
      if (!current()) return;
      final from = DateTime(t.year, t.month - 6);
      final to = DateTime(t.year, t.month + 13);
      final focus = demo ? DateTime(t.year,t.month) : start;
      final end = DateTime(focus.year, focus.month + 2);
      Future<List<Map>> read(DateTime a, DateTime b) async =>
          await _ch.invokeListMethod<Map>('events', {
            'from': a.millisecondsSinceEpoch, 'to': b.millisecondsSinceEpoch,
          }) ?? (throw StateError('Agenda indisponível'));
      final rows = [...await read(from, to)];
      if (!current()) return;
      final outside = focus.isBefore(from) || end.isAfter(to);
      if (outside) {
        rows.addAll(await read(focus, end));
      }
      if (!current()) return;
      if (cals == null) throw StateError('Agenda indisponível');
      final loaded = colorize({for (final e in rows.map(CalEvent.fromMap)) e.id: e}.values.toList());
      setState(() {
        rangeStart = outside && tab != 0 ? focus : from;
        rangeEnd = outside && tab != 0 ? end : to;
        calendars = cals;
        all = loaded;
        if (tab == 0 && !demo) start = DateTime(t.year, t.month);
        lastSync = DateTime.now();
        syncFailed = false;
      });
    } catch (_) {
      if (current()) {
        setState(() {
          if (perm == 'loading') perm = 'ask';
          syncFailed = true;
        });
        if (perm != 'granted') _toast('Não consegui verificar a permissão da agenda.');
      }
      return;
    } finally {
      if (current()) setState(() => syncing = false);
    }

    // Os avisos podem falhar mesmo quando a agenda foi lida corretamente.
    _syncAppearance();
    try {
      final w = await _ch.invokeMapMethod<String, dynamic>('weeklyStatus');
      if (!current()) return;
      if (w != null) {
        setState(() {
          weekly = w['enabled'] == true;
          notificationsBlocked = w['notif'] == false;
        });
      }
      final n = await _ch.invokeMapMethod<String, dynamic>('newEvents');
      if (current() && n != null) {
        setState(() {
          newIds = ((n['ids'] as List?) ?? []).map((e) => int.tryParse('$e')).whereType<int>().toSet();
          notifyNew = n['notify'] == true;
        });
      }
    } catch (_) {
      if (current()) _toast('Não consegui verificar os avisos da agenda.');
    }
  }

  Future<void> _ask() => _check(request: true);

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m, style: const TextStyle(fontSize: 15)), behavior: SnackBarBehavior.floating));
  }

  /* ----- dados exibidos ----- */
  List<CalEvent> get events {
    if (demo) return demoCache ??= demoEvents();
    final visible = {for (final c in calendars) if (c['visible'] == true) (c['id'] as num).toInt()};
    return all.where((e) => visible.contains(e.calendarId) && !hidden.contains(e.calendarId))
        .map((e) => styles.containsKey(e.styleKey) ? e.styled(styles[e.styleKey]!) : e).toList();
  }
  List<CalEvent>? demoCache;

  void _navigate(DateTime month) {
    setState(() => start = month);
    if (!demo && (!covered || syncing)) _check();
  }

  void _shift(int n) => _navigate(DateTime(start.year, start.month + n));
  void _goToday() => _navigate(demo ? DateTime(2026, 11) : DateTime(today().year, today().month));

  void _focusDay(DateTime d, List<CalEvent> inRange) {
    final hits = inRange.where((e) => e.covers(d)).toList();
    if(hits.isEmpty){if(!demo)_edit(date:d);return;}
    if (hits.length == 1) return _cardOptions(hits.first);
    showModalBottomSheet(context: context, showDragHandle: true, builder: (ctx) =>
      SafeArea(child: ListView(shrinkWrap: true, children: [
        for (final e in hits) ListTile(
          leading: Icon(e.type.icon, color: e.color),
          title: Text(e.title), subtitle: Text(e.dateLabel().$2),
          onTap: () { Navigator.pop(ctx); _cardOptions(e); },
        ),
      ])));
  }

  void _open(CalEvent e) {
    if (demo) return;
    _ch.invokeMethod('openEvent', {'id': e.eventId, 'begin': e.beginMs, 'end': e.endMs}).catchError((_) => null);
  }

  /* ----- atualizações ----- */
  Future<void> _autoCheckUpdate() async {
    if (!updater.configured || updState != 'idle') return;
    final last = prefs?.getInt('lastUpdateCheck') ?? 0;
    if (DateTime.now().millisecondsSinceEpoch - last < 6 * 3600 * 1000 && upd == null) return;
    try {
      final u = await updater.check();
      prefs?.setInt('lastUpdateCheck', DateTime.now().millisecondsSinceEpoch);
      if (mounted) setState(() => upd = u);
    } catch (_) {/* sem internet: tenta depois */}
  }

  Future<void> _manualCheckUpdate() async {
    if (!updater.configured) { _toast('As atualizações ainda não foram configuradas.'); return; }
    _toast('Procurando atualização…');
    try {
      final u = await updater.check();
      prefs?.setInt('lastUpdateCheck', DateTime.now().millisecondsSinceEpoch);
      if (!mounted) return;
      setState(() => upd = u);
      if (u == null) _toast('Você já está com a versão mais nova (${updater.version}). ✅');
      if (u != null) scroll.animateTo(0, duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
    } on UnsupportedError {
      _toast('Esta atualização ainda não está disponível para este aparelho.');
    } catch (_) {
      _toast('Não consegui verificar agora. Confira a internet e tente de novo.');
    }
  }

  Future<void> _doUpdate() async {
    final u = upd; if (u == null) return;
    setState(() => updState = 'downloading');
    try {
      updPath = await updater.download(u);
      await _installUpdate();
    } catch (_) {
      if (mounted) setState(() => updState = 'idle');
      _toast('O download não deu certo. Confira a internet e tente de novo.');
    }
  }

  Future<void> _installUpdate({bool resumed = false}) async {
    final path = updPath; if (path == null) return;
    final r = await updater.install(path).catchError((_) => 'erro');
    if (!mounted) return;
    if (r == 'installing') { setState(() => updState = 'idle'); return; }
    if (r == 'needPermission') {
      setState(() => updState = 'permission');
      if (resumed) return;
      final proceed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Só falta uma permissão'),
        content: const Text('Na próxima tela, ligue a opção "Permitir desta fonte" e depois volte para o app. '
            'A atualização continua sozinha.\n\nIsso só é pedido uma vez.', style: TextStyle(fontSize: 16, height: 1.5)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Agora não')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Continuar')),
        ],
      ));
      if (proceed != true || !mounted) return;
      try { returningFromSettings = true; await updater.openPermission(); } catch (_) { returningFromSettings = false; _toast('Abra as permissões de instalação nas configurações.'); }
      return;
    }
    setState(() => updState = 'idle');
    _toast('Não consegui abrir a instalação. Tente de novo.');
  }

  Widget _updateCard() {
    final u = upd!;
    final downloading = updState == 'downloading';
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Panel(
        gradient: LinearGradient(colors: [Color.lerp(th.panelSolid, gold, .25)!, panelColor]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.system_update, color: gold, size: 30),
            const SizedBox(width: 10),
            Expanded(child: Text('Nova versão ${u.version} disponível',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: fg))),
          ]),
          if (u.notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(u.notes, style: TextStyle(fontSize: 15, height: 1.45, color: fgSoft)),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: onAccent,
                  padding: const EdgeInsets.symmetric(vertical: 14), textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              onPressed: downloading ? null : (updState == 'permission' ? _installUpdate : _doUpdate),
              icon: downloading
                  ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.5, color: onAccent))
                  : const Icon(Icons.download),
              label: Text(downloading ? 'Baixando… (${u.sizeMb})' : updState == 'permission' ? 'Continuar atualização' : 'Atualizar agora'),
            ),
          ),
          const SizedBox(height: 6),
          Text('Suas fotos e configurações continuam salvas.', style: TextStyle(fontSize: 13, color: fgSoft)),
        ]),
      ),
    );
  }

  void _savePhotos() => prefs?.setString('photos', jsonEncode(photos));

  Future<void> _pickPhoto(CalEvent e) async {
    final path = await _ch.invokeMethod<String>('pickPhoto').catchError((_) => null);
    if (path == null || !mounted) return;
    final old = photos[photoKey(e)];
    setState(() => photos[photoKey(e)] = path);
    _savePhotos();
    if (old != null) _ch.invokeMethod('deletePhoto', {'path': old}).catchError((_) => null);
  }

  void _removePhoto(CalEvent e) {
    final old = photos.remove(photoKey(e));
    setState(() {});
    _savePhotos();
    if (old != null) _ch.invokeMethod('deletePhoto', {'path': old}).catchError((_) => null);
  }

  Future<void> _search() async {
    final hit = await Navigator.push<CalEvent>(context, MaterialPageRoute(builder: (_) => EventSearch(events: events)));
    if (mounted && hit != null) {
      final selected = events.where((e) => e.id == hit.id).firstOrNull;
      if (selected != null) _cardOptions(selected);
    }
  }

  void _syncAppearance(){
    _ch.invokeMethod('setHidden', {'ids':hidden.map((e)=>'$e').toList(),'styles':jsonEncode({for(final pair in styles.entries)pair.key:{'category':pair.value.category??'', 'hide':pair.value.hideLocation,'name':pair.value.alias}})}).catchError((_){_toast('Não foi possível atualizar os widgets.');return null;});
  }
  Future<void> _style(CalEvent e) async {
    final result = await chooseStyle(context, e, styles[e.styleKey] ?? const EventStyle(),()async{
      await prefs?.setString('customCategories',jsonEncode(customCategories));
    });
    if (result == null || !mounted) return;
    final updated = {...styles, e.styleKey: result};
    if (result.isDefault) updated.remove(e.styleKey);
    try {
      if (await prefs?.setString('eventStyles', jsonEncode(updated)) != true) throw StateError('storage');
      if (mounted) {setState(() => styles = updated);_syncAppearance();}
      _toast(result.isDefault ? 'Padrão restaurado.' : 'Cartão personalizado.');
    } catch (_) {
      _toast('Não consegui salvar o cartão. Tente de novo.');
    }
  }

  void _cardOptions(CalEvent e) {
    final hasPhoto = photos.containsKey(photoKey(e));
    final (date, time) = e.dateLabel();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: th.sheet,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22)), side: BorderSide(color: goldSoft)),
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 8),
            child: Text(e.title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
          ),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 6),
              child: Text('$date · $time', style: TextStyle(color: gold))),
          if (!demo) ...[
            ListTile(leading:Icon(Icons.edit_outlined,color:gold),title:const Text('Editar aqui'),subtitle:const Text('Eventos individuais sem convidados'),onTap:(){Navigator.pop(ctx);_edit(event:e);}),
            ListTile(leading:Icon(Icons.copy,color:gold),title:const Text('Duplicar evento'),onTap:(){Navigator.pop(ctx);_edit(event:e,copy:true);}),
            ListTile(leading:const Icon(Icons.checklist),title:const Text('Tarefas, anexos e despesas'),subtitle:Text('Prioridade · ${_extra(e)['priority']??"Normal"}'),onTap:(){Navigator.pop(ctx);_details(e);}),
            ListTile(leading: Icon(Icons.palette_outlined, color: gold),
              title: const Text('Personalizar cartão'),
              subtitle: const Text('Categoria e cor neste app'),
              onTap: () { Navigator.pop(ctx); _style(e); }),
            ListTile(leading: Icon(Icons.edit_calendar_outlined, color: gold),
              title: const Text('Editar na agenda do celular'),
              subtitle: const Text('Nome, data, horário e local'),
              onTap: () {
                Navigator.pop(ctx);
                _ch.invokeMethod('editEvent', {'id': e.eventId, 'begin': e.beginMs, 'end': e.endMs}).catchError((_) {
                  _toast('Não foi possível abrir o editor. Confira o acesso à agenda.');
                  return null;
                });
              }),
          ],
          if (!demo)
            ListTile(
              leading: Icon(Icons.open_in_new, color: gold),
              title: const Text('Abrir no Google Agenda', style: TextStyle(fontSize: 16.5)),
              onTap: () { Navigator.pop(ctx); _open(e); },
            ),
          if (e.location.trim().isNotEmpty)
            ListTile(
              leading: Icon(Icons.directions, color: gold),
              title: const Text('Ver o caminho no mapa', style: TextStyle(fontSize: 16.5)),
              subtitle: Text(e.location, maxLines: 1, overflow: TextOverflow.ellipsis),
              onTap: () { Navigator.pop(ctx); _openMap(e); },
            ),
          ListTile(
            leading: Icon(Icons.photo_library_outlined, color: gold),
            title: Text(hasPhoto ? 'Trocar a foto' : 'Escolher uma foto', style: const TextStyle(fontSize: 16.5)),
            subtitle: const Text('Aparece no cartão e na imagem para compartilhar'),
            onTap: () { Navigator.pop(ctx); _pickPhoto(e); },
          ),
          if (hasPhoto)
            ListTile(
              leading: Icon(Icons.hide_image_outlined, color: fgSoft),
              title: const Text('Remover a foto', style: TextStyle(fontSize: 16.5)),
              onTap: () { Navigator.pop(ctx); _removePhoto(e); },
            ),
          if(!demo) ListTile(leading:const Icon(Icons.delete_outline),title:const Text('Excluir evento'),onTap:(){
            Navigator.pop(ctx);final source=all.where((x)=>x.id==e.id).firstOrNull;
            if(source!=null)_commit(Draft.fromEvent(source),source:source,remove:true);
          }),
          const SizedBox(height: 10),
        ]),
      ),
    );
  }

  /* ----- widget e resumo da semana ----- */
  Future<void> _pinWidget() async {
    prefs?.setBool('tipWidget', true);
    final ok = await _ch.invokeMethod<bool>('pinWidget').catchError((_) => false) ?? false;
    if (!mounted) return;
    setState(() {});
    if (!ok) {
      showDialog(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Colocar na tela inicial'),
        content: const Text('1. Toque e segure num espaço vazio da tela inicial\n'
            '2. Toque em "Widgets"\n'
            '3. Procure "Programação" e arraste para a tela',
            style: TextStyle(fontSize: 16, height: 1.6)),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Entendi'))],
      ));
    }
  }

  Future<void> _setWeekly(bool on) async {
    prefs?.setBool('tipWeekly', true);
    final res = await _ch.invokeMethod<bool>('setWeekly', {'on': on}).catchError((_) => false) ?? false;
    if (!mounted) return;
    setState(() { weekly = res; if (on) notificationsBlocked = !res; });
    if (on && res) _toast('Combinado! Toda segunda, às 8h, chega o resumo da sua semana.');
    if (on && !res) _toast('Para receber o resumo, permita as notificações do app.');
  }

  /* ----- Muse, novo evento, mapa ----- */
  Future<void> _openMuse() async {
    final r = await _ch.invokeMethod<String>('openMuse').catchError((_) => 'erro');
    if (r == 'store') _toast('Não encontrei o Muse neste celular. Abri a Play Store para instalar.');
    if (r == 'erro') _toast('Não consegui abrir o Muse.');
  }

  void _newEvent()=>_edit(date:plusDays(today(),selectedDay));

  void _openMap(CalEvent e) => _ch.invokeMethod('openMap', {'place': e.location}).catchError((_) { _toast('Não consegui abrir o mapa.'); return null; });

  Future<void> _setNotifyNew(bool on) async {
    prefs?.setBool('tipNew', true);
    final res = await _ch.invokeMethod<bool>('setNotifyNew', {'on': on}).catchError((_) => false) ?? false;
    if (!mounted) return;
    setState(() { notifyNew = res; if (on) notificationsBlocked = !res; });
    if (on && res) _toast('Combinado! Quando aparecer um compromisso novo, eu aviso. ✨');
    if (on && !res) _toast('Para receber o aviso, permita as notificações do app.');
  }

  void _clearNew() {
    _ch.invokeMethod('clearNew').catchError((_) => null);
    setState(() => newIds = {});
  }

  Widget _emptyAgenda()=>Padding(padding:const EdgeInsets.only(bottom:16),child:Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Icon(Icons.event_available_outlined,color:gold,size:30),const SizedBox(height:10),
   Text('Nenhum compromisso à frente',style:serif(23)),const SizedBox(height:6),
   Text('As agendas visíveis estão livres no período carregado.',style:TextStyle(color:fgSoft)),
   Wrap(spacing:8,children:[FilledButton.icon(onPressed:_newEvent,icon:const Icon(Icons.add),label:const Text('Criar compromisso')),TextButton(onPressed:_menu,child:const Text('Escolher agendas'))])
  ])));
  Widget _shortcuts() {
    Widget btn(IconData icon, String text, VoidCallback onTap) => Expanded(
          child: Material(
            color: panelColor,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: goldSoft, width: 1.5)),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 8),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(icon, color: gold, size: 22),
                  const SizedBox(width: 8),
                  Flexible(child: Text(text, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: fg))),
                ]),
              ),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(children: [
        btn(Icons.auto_awesome, 'Abrir o Muse', _openMuse),
        const SizedBox(width: 10),
        btn(Icons.add_circle_outline, 'Novo evento', _newEvent),
      ]),
    );
  }

  Widget _newCard(List<CalEvent> evs) {
    final now = DateTime.now();
    final list = evs.where((e) => newIds.contains(e.eventId) && (e.allDay ? !e.lastDay.isBefore(today()) : e.end.isAfter(now))).fold<Map<int, CalEvent>>({}, (m, e) => m..putIfAbsent(e.eventId, () => e)).values.toList();
    if (list.isEmpty) return const SizedBox.shrink();
    final n = list.length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Panel(
        gradient: LinearGradient(colors: [Color.lerp(th.panelSolid, gold, .22)!, panelColor]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.auto_awesome, color: gold, size: 28),
            const SizedBox(width: 10),
            Expanded(child: Text(n == 1 ? '1 compromisso novo na agenda' : '$n compromissos novos na agenda',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: fg))),
          ]),
          const SizedBox(height: 8),
          for (final e in list.take(4))
            InkWell(
              onTap: () => _cardOptions(e),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  Container(width: 12, height: 12, decoration: BoxDecoration(color: e.color, shape: BoxShape.circle)),
                  const SizedBox(width: 10),
                  Expanded(child: Text('${e.title} · ${e.dateLabel().$1}', style: TextStyle(fontSize: 15.5, color: fgSoft))),
                ]),
              ),
            ),
          if (n > 4) Text('+ ${n - 4} compromissos', style: TextStyle(fontSize: 14, color: fgSoft)),
          const SizedBox(height: 8),
          Text('Eles estão com a etiqueta NOVO na lista.', style: TextStyle(fontSize: 13.5, color: fgSoft)),
          const SizedBox(height: 10),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: onAccent),
            onPressed: _clearNew,
            child: const Text('Entendi'),
          ),
        ]),
      ),
    );
  }

  void _openShare(List<CalEvent> evs) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => SharePage(
      start: start, events: evs, photos: photos, prefs: prefs, channel: _ch)));
  }

  void _openCustomize() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => CustomizePage(prefs: prefs)));
  }

  Widget _tip({required IconData icon, required String title, required String text, required String action,
      required VoidCallback onAction, required VoidCallback onLater}) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(icon, color: gold, size: 28),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: fg))),
            ]),
            const SizedBox(height: 8),
            Text(text, style: TextStyle(fontSize: 15.5, height: 1.45, color: fgSoft)),
            const SizedBox(height: 12),
            Row(children: [
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: onAccent),
                onPressed: onAction, child: Text(action)),
              const SizedBox(width: 8),
              TextButton(onPressed: onLater, child: Text('Agora não', style: TextStyle(color: fgSoft))),
            ]),
          ]),
        ),
      );

  Widget? _currentTip() {
    if (demo || prefs == null) return null;
    if (prefs!.getBool('tipWidget') != true) {
      return _tip(icon: Icons.widgets_outlined, title: 'Sua agenda na tela inicial',
          text: 'Veja os próximos compromissos direto na tela do celular, sem precisar abrir o app.',
          action: 'Colocar na tela inicial', onAction: _pinWidget,
          onLater: () { prefs!.setBool('tipWidget', true); setState(() {}); });
    }
    if (!weekly && prefs!.getBool('tipWeekly') != true) {
      return _tip(icon: Icons.notifications_active_outlined, title: 'Resumo da semana',
          text: 'Quer receber toda segunda, às 8h, um aviso com os compromissos da semana?',
          action: 'Sim, quero', onAction: () => _setWeekly(true),
          onLater: () { prefs!.setBool('tipWeekly', true); setState(() {}); });
    }
    if (!notifyNew && prefs!.getBool('tipNew') != true) {
      return _tip(icon: Icons.auto_awesome, title: 'Aviso de compromisso novo',
          text: 'Quer um aviso no celular sempre que aparecer um compromisso novo na agenda (por exemplo, os que o Muse coloca)?',
          action: 'Sim, quero', onAction: () => _setNotifyNew(true),
          onLater: () { prefs!.setBool('tipNew', true); setState(() {}); });
    }
    return null;
  }

  /* ----- telas ----- */
  @override
  Widget build(BuildContext context) {
    if (perm == 'loading') return const Scaffold(body: Background(child: SizedBox.expand()));
    if (perm != 'granted' && !demo) {
      return PermissionScreen(blocked: perm == 'blocked', onAllow: _ask,
          onSettings: () => _ch.invokeMethod('openSettings'), onDemo: () => setState(() { demo = true; tab = selectedDay = 0; start = DateTime(2026, 11); }));
    }

    final evs = events;
    final m1 = start, m2 = DateTime(start.year, start.month + 1);
    final (:inRange, :byDay) = periodData(evs, start, look.months);
    final anchor = demo ? DateTime(2026, 11, 16) : today();
    final now=demo?anchor:DateTime.now();
    final next = nextEvent(evs,now);
    final upcoming=evs.where((e)=>e.activeAtOrAfter(now)).toList();
    final conflicts=conflictingEvents(upcoming);
    void share() => covered ? _openShare(evs) : _toast('Aguarde a leitura da agenda.');
    final noGoogle = !demo && lastSync != null && !syncFailed && !calendars.any((c) => c['google'] == true);

    return Scaffold(
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab, onDestinationSelected: _changeTab,
        backgroundColor: th.panelSolid, indicatorColor: gold.withValues(alpha: .23),
        height: 72,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Início'),
          NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: 'Agenda'),
          NavigationDestination(icon: Icon(Icons.insights), label: 'Resumo'),
          NavigationDestination(icon: Icon(Icons.tune), label: 'Ajustes'),
        ],
      ),
      body: Background(
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            color: gold,
            onRefresh: () async { if (!demo) await _check(); },
            child: ListView(
              controller: scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(14, 10, 14, 30 + MediaQuery.paddingOf(context).bottom),
              children: [
                if (tab == 0)
                  Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${dsem[anchor.weekday - 1].toUpperCase()}  ·  ${anchor.day} DE ${meses[anchor.month - 1].toUpperCase()}',
                          style: TextStyle(color: gold, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
                      const SizedBox(height: 5),
                      Text(look.title, style: serif(28),maxLines:2,overflow:TextOverflow.ellipsis),
                    ])),
                    IconButton.filledTonal(tooltip: 'Compartilhar como imagem', onPressed: share, icon: Icon(Icons.ios_share, color: fg)),
                    IconButton.filledTonal(tooltip: 'Buscar compromissos', onPressed: _search, icon: Icon(Icons.search, color: fg)),
                  ])
                else
                  Header(start: start, tagline: look.tagline, onPrev: () => _shift(-1), onNext: () => _shift(1),
                      onToday: _goToday, onMenu: _menu, onShare: share, onSearch: _search),
                if (!demo) SyncBar(lastSync: lastSync, busy: syncing, failed: syncFailed, onRefresh: _check),
                if (demo) _demoBar(),
                if (upd != null) _updateCard(),
                if (tab == 0) ...[
                  if(!demo&&next==null&&covered&&!syncFailed)_emptyAgenda(),
                  if(noGoogle)_noGoogleTip(),

                  for(final section in homeOrder)
                    switch(section){
                      'next' when next!=null&&look.showHero=>Padding(padding:const EdgeInsets.only(bottom:18),child:HeroCard(e:next,onTap:()=>_cardOptions(next),reference:anchor)),
                      'week' when covered=>Padding(padding:const EdgeInsets.only(bottom:16),child:WeekView(anchor:anchor,selected:selectedDay,events:evs,onSelect:(i)=>setState(()=>selectedDay=i),onOpen:_cardOptions)),
                      'links'=>Column(children:[if(!demo)_tools(),_shortcuts()]),
                      'new' when !demo&&newIds.isNotEmpty=>_newCard(evs),
                      'stars'=>_group('Favoritos',upcoming.where((e)=>e.appearance.favorite).toList()),
                      'conflicts'=>_group('Horários sobrepostos',conflicts),
                      'trips'=>_group('Próximas viagens',upcoming.where((e)=>e.type.key=='travel').toList()),
                      'tips' when !demo&&lastSync!=null=>_currentTip()??const SizedBox.shrink(),
                      _=>const SizedBox.shrink(),
                    },
                  TextButton.icon(onPressed:_layout,icon:const Icon(Icons.dashboard_customize_outlined),label:const Text('Editar início')),
                ],
                if (tab == 1 && !demo && !covered && syncFailed) const Text('Não foi possível carregar o período. Tente atualizar a agenda.'),
                if (covered && tab == 1) ...[
                  if(!demo)_tools(),
                  if(!demo)Padding(padding:const EdgeInsets.only(bottom:12),child:Wrap(spacing:6,children:[for(final v in ['Completa','Mês','Lista'])ChoiceChip(label:Text(v),selected:v==view,onSelected:(_){view=v;_persist();})])),
                  if(view!='Lista')...[
                  if(!demo&&drag) const Padding(padding: EdgeInsets.only(bottom:12),child:Text('Toque num dia livre para criar. Segure e arraste para remarcar.')),
                  GestureDetector(
                    onHorizontalDragEnd: !swipe?null:(d) {
                      final v = d.primaryVelocity ?? 0;
                      if (v.abs() > 250) _shift(v < 0 ? 1 : -1);
                    },
                    child: Column(children: [
                      MonthPanel(month: m1, byDay: byDay, onMove: demo||!drag?null:_move, onTapDay: (d) => _focusDay(d, inRange)),
                      if (look.months == 2) ...[
                        const SizedBox(height: 14),
                        MonthPanel(month: m2, byDay: byDay, onMove: demo||!drag?null:_move, onTapDay: (d) => _focusDay(d, inRange)),
                      ],
                    ]),
                  ),
                  const SizedBox(height: 14),
 ],
                  if(view!='Mês') TimelinePanel(
                    events: inRange, photos: photos, newIds: demo ? const {} : newIds,
                    onTap: _cardOptions,
                  ),
                  if (look.showLegend) ...[
                    const SizedBox(height: 14),
                    LegendPanel(events: inRange),
                  ],
                ],
                if (covered && tab == 2) ...[
                  if(!demo) FreeDays(start:start,months:look.months,events:inRange,onChoose:(d)=>_edit(date:d)),
                  if (look.showSummary) ...[
                    const SizedBox(height: 14),
                    SummaryPanel(events: inRange, byDay: byDay, busyDays: byDay.length, quote: look.quote),
                  ] else TextButton(onPressed: _openCustomize, child: const Text('Ativar resumo em Personalizar')),
                  const SizedBox(height: 16),
                  Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Dias livres', style: serif(24)),
                    const SizedBox(height: 12),
                    for (final m in [m1, if (look.months == 2) m2])
                      ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.event_available, color: gold),
                        title: Text(meses[m.month - 1]), trailing: Text('${DateTime(m.year,m.month+1,0).day - byDay.keys.where((k) => k.startsWith("${m.year}-${pad(m.month)}-")).length} dias', style: TextStyle(color: gold, fontSize: 18))),
                  ])),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _demoBar() => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          decoration: BoxDecoration(color: gold.withValues(alpha: .14), borderRadius: BorderRadius.circular(14), border: Border.all(color: gold)),
          child: Row(children: [
            Expanded(child: Text('Este é só um exemplo.', style: TextStyle(fontSize: 15.5, color: fg))),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: onAccent),
              onPressed: () { final t = today(); setState(() { demo = false; tab = selectedDay = 0; start = DateTime(t.year, t.month); }); _check(); },
              child: const Text('Ver minha agenda'),
            ),
          ]),
        ),
      );

  Widget _noGoogleTip() => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Não encontrei sua conta Google neste celular',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: fg)),
            const SizedBox(height: 6),
            Text('Para a agenda do Google aparecer aqui, ela precisa estar sincronizada no celular. '
                'Abra a sincronização, toque na sua conta Google e deixe "Agenda" ligada.',
                style: TextStyle(fontSize: 15, color: fgSoft, height: 1.45)),
            const SizedBox(height: 12),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: onAccent),
              onPressed: () => _ch.invokeMethod('openSync'),
              child: const Text('Abrir sincronização'),
            ),
          ]),
        ),
      );

  void _menu() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: th.sheet,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22)), side: BorderSide(color: goldSoft)),
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        final cals = calendars.where((c) => c['visible'] == true).toList();
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: DraggableScrollableSheet(
            expand: false, initialChildSize: .75, maxChildSize: .95,
            builder: (ctx, sc) => ListView(controller: sc, padding: const EdgeInsets.fromLTRB(20, 12, 20, 30), children: [
              Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: fgFaint, borderRadius: BorderRadius.circular(4)))),
              const SizedBox(height: 14),
              const Text('Ajustes', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
              ListTile(title:const Text('Eventos por lista no Início'),subtitle:const Text('Favoritos, conflitos e viagens'),trailing:DropdownButton<int>(value:groupSize,items:[for(final n in [1,2,4,8]) DropdownMenuItem(value:n,child:Text('$n'))],onChanged:(n){setState(()=>groupSize=n!);setSheet((){});prefs?.setInt('groupSize',groupSize);})),
              ListTile(leading:Icon(Icons.dashboard_customize_outlined,color:gold),title:const Text('Editar início'),onTap:(){Navigator.pop(ctx);_layout();}),
              if(!demo)ListTile(leading:Icon(Icons.widgets,color:gold),title:const Text('Editar widgets'),onTap:()async{Navigator.pop(ctx);try{await widgetEditor(context,_ch,cals.where((c)=>!hidden.contains(c['id'])).toList(),_pinWidget);}catch(_){_toast('Não consegui atualizar o widget.');}}),

              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.palette_outlined, color: gold),
                title: const Text('Personalizar o visual'),
                subtitle: Text('Cores, 1 ou 2 meses, textos e o que aparece', style: TextStyle(fontSize: 12.5, color: fgSoft)),
                onTap: () { Navigator.pop(ctx); _openCustomize(); },
              ),
              if (cals.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text('Agendas que aparecem', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                for (final c in cals)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: !hidden.contains((c['id'] as num).toInt()),
                    activeColor: gold,
                    secondary: CircleAvatar(radius: 8, backgroundColor: Color((c['color'] as num).toInt() | 0xFF000000)),
                    title: Text('${c['name']}'),
                    subtitle: Text('${c['account']}', style: TextStyle(fontSize: 12.5, color: fgSoft)),
                    onChanged: (v) {
                      final id = (c['id'] as num).toInt();
                      setState(() => v == true ? hidden.remove(id) : hidden.add(id));
                      prefs?.setStringList('hidden', hidden.map((e) => '$e').toList());
                      _syncAppearance();
                      setSheet(() {});
                    },
                  ),
              ],
              if (!demo) ...[
                const SizedBox(height: 8),
                if (notificationsBlocked)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.notifications_off_outlined, color: gold),
                    title: const Text('Notificações desativadas no Android'),
                    subtitle: const Text('Toque para abrir as configurações de avisos'),
                    onTap: () {
                      Navigator.pop(ctx);
                      _ch.invokeMethod('openNotifications').catchError((_) {
                        _toast('Abra as notificações do app nas configurações do Android.');
                        return null;
                      });
                    },
                  ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: gold,
                  value: weekly,
                  title: const Text('Resumo da semana'),
                  subtitle: const Text('Um aviso toda segunda, às 8h'),
                  onChanged: (v) async { await _setWeekly(v); if (ctx.mounted) setSheet(() {}); },
                ),
                if (weekly && !notificationsBlocked)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () async {
                        try {
                          await _ch.invokeMethod('testWeekly');
                        } catch (_) {
                          _toast('Não consegui mostrar o resumo da semana.');
                        }
                      },
                      child: Text('Ver como fica o aviso agora', style: TextStyle(color: gold)),
                    ),
                  ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: gold,
                  value: notifyNew,
                  title: const Text('Aviso de compromisso novo'),
                  subtitle: const Text('Quando o Muse (ou você) colocar algo na agenda'),
                  onChanged: (v) async { await _setNotifyNew(v); if (ctx.mounted) setSheet(() {}); },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.widgets_outlined, color: gold),
                  title: const Text('Colocar a agenda na tela inicial'),
                  onTap: () { Navigator.pop(ctx); _pinWidget(); },
                ),
              ],
              const SizedBox(height: 8),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text('Dicas para seus eventos ficarem bonitos', style: TextStyle(fontWeight: FontWeight.w600)),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Crie os eventos aqui ou na agenda do celular. O app mostra sozinho:\n\n'
                      '✈️  Viagem: use "Viagem" ou "Auditoria" no nome\n'
                      '🛏️  Folga: "Folga", "Férias" ou "Feriado"\n'
                      '🎓  Formatura   💍  Casamento   🎂  Aniversário\n'
                      '🎨  A cor que você escolher no evento aparece aqui\n'
                      '📍  O local do evento aparece em destaque\n'
                      '👆  Toque num cartão para abrir no Google Agenda ou escolher uma foto\n'
                      '📤  Botão de compartilhar (no topo): manda a programação como imagem\n'
                      '✨  Botão "Abrir o Muse": peça ao Muse para mudar a agenda; o que for novo ganha a etiqueta NOVO\n'
                      '🗺️  Toque num cartão com endereço e escolha "Ver o caminho no mapa"',
                      style: TextStyle(fontSize: 14.5, height: 1.55, color: fgSoft),
                    ),
                  ),
                ],
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.system_update, color: gold),
                title: const Text('Procurar atualização'),
                subtitle: Text(updater.version.isEmpty ? '' : 'Versão instalada: ${updater.version}',
                    style: TextStyle(fontSize: 12.5, color: fgSoft)),
                onTap: () { Navigator.pop(ctx); _manualCheckUpdate(); },
              ),
              const SizedBox(height: 10),
              if (!demo)
                OutlinedButton(
                  onPressed: () { Navigator.pop(ctx); setState(() { demo = true; tab = selectedDay = 0; start = DateTime(2026, 11); }); },
                  child: const Text('Ver o exemplo'),
                ),
              const SizedBox(height: 8),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: onAccent),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Fechar'),
              ),
            ]),
          ),
        );
      }),
    );
  }
}

/* ---------------------------------------------------------------------------
   Primeira tela: pedir permissão para ler a agenda
   --------------------------------------------------------------------------- */
class PermissionScreen extends StatelessWidget {
  final bool blocked;
  final VoidCallback onAllow, onSettings, onDemo;
  const PermissionScreen({super.key, required this.blocked, required this.onAllow, required this.onSettings, required this.onDemo});

  @override
  Widget build(BuildContext context) {
    Widget step(int n, String text) => Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(color: fg.withValues(alpha: .06), borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            CircleAvatar(radius: 15, backgroundColor: gold,
                child: Text('$n', style: TextStyle(color: onAccent, fontWeight: FontWeight.w700))),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: TextStyle(fontSize: 17, height: 1.35, color: fg))),
          ]),
        );

    return Scaffold(
      body: Background(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(children: [
                  Container(
                    width: 68, height: 68,
                    decoration: BoxDecoration(border: Border.all(color: fg, width: 3), borderRadius: BorderRadius.circular(16)),
                    child: Icon(Icons.calendar_view_month, color: fg, size: 38),
                  ),
                  const SizedBox(height: 18),
                  Text('Minha Programação', textAlign: TextAlign.center, style: serif(40)),
                  const SizedBox(height: 10),
                  Text('Sua agenda do Google, bonita e organizada, sempre atualizada.',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 18, height: 1.45, color: fgSoft)),
                  const SizedBox(height: 26),
                  if (!blocked) ...[
                    step(1, 'Toque no botão dourado abaixo'),
                    step(2, 'Na pergunta do celular, toque em "Permitir"'),
                    const SizedBox(height: 10),
                    _big('Permitir acesso à agenda', onAllow),
                  ] else ...[
                    Text('O acesso à agenda está desligado. É rapidinho ligar:',
                        textAlign: TextAlign.center, style: TextStyle(fontSize: 16.5, color: fg)),
                    const SizedBox(height: 16),
                    step(1, 'Toque no botão dourado abaixo'),
                    step(2, 'Toque em "Permissões"'),
                    step(3, 'Toque em "Agenda" e escolha "Permitir"'),
                    step(4, 'Volte para cá'),
                    const SizedBox(height: 10),
                    _big('Abrir configurações', onSettings),
                  ],
                  const SizedBox(height: 16),
                  Text('🔒 O app só olha a agenda que já está no seu celular. Ele não muda, não apaga e não envia nada para ninguém.',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, height: 1.5, color: fgSoft)),
                  const SizedBox(height: 10),
                  TextButton(onPressed: onDemo,
                      child: Text('Ver um exemplo antes', style: TextStyle(fontSize: 15.5, color: fgSoft, decoration: TextDecoration.underline))),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _big(String text, VoidCallback onTap) => SizedBox(
        width: double.infinity,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: gold, foregroundColor: onAccent,
            padding: const EdgeInsets.symmetric(vertical: 18),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            textStyle: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
          ),
          onPressed: onTap,
          child: Text(text),
        ),
      );
}
