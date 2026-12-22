import 'travel.dart';
import 'package:material_ui/material_ui.dart';

/* ---------------------------------------------------------------------------
   Cores
   --------------------------------------------------------------------------- */

/// Cores de evento do Google Agenda → versão "pastel vibrante" da arte.
const _googleToPretty = <int, int>{
  0xFFD50000: 0xFFFF6B6B, // Tomate
  0xFFE67C73: 0xFFF8A9C8, // Flamingo
  0xFFF4511E: 0xFFFFA53A, // Tangerina
  0xFFF6BF26: 0xFFFFD54A, // Banana
  0xFF33B679: 0xFF7BD35A, // Sálvia
  0xFF0B8043: 0xFF3FAE5A, // Manjericão
  0xFF039BE5: 0xFF4FC3F7, // Pavão
  0xFF3F51B5: 0xFF1565D8, // Mirtilo
  0xFF7986CB: 0xFFA7A9F5, // Lavanda
  0xFF8E24AA: 0xFFC79BF5, // Uva
  0xFF616161: 0xFFB0B7C3, // Grafite
};

const palette = <Color>[
  Color(0xFF1565D8), Color(0xFF7BD35A), Color(0xFFFFD54A), Color(0xFFC79BF5), Color(0xFFF8A9C8),
  Color(0xFFFFA53A), Color(0xFF4FC3F7), Color(0xFFFF6B6B), Color(0xFF3FAE5A), Color(0xFFA7A9F5),
];

Color prettyColor(int argb) {
  final c = Color(argb | 0xFF000000);
  int? best;
  double bestD = double.infinity;
  for (final g in _googleToPretty.keys) {
    final o = Color(g);
    final d = (c.r - o.r) * (c.r - o.r) + (c.g - o.g) * (c.g - o.g) + (c.b - o.b) * (c.b - o.b);
    if (d < bestD) { bestD = d; best = g; }
  }
  if (bestD < 0.03) return Color(_googleToPretty[best]!);
  return Color.lerp(c, Colors.white, .15)!; // cor desconhecida: só clareia um pouco
}

Color textOn(Color c) => c.computeLuminance() < .38 ? Colors.white : const Color(0xFF111111);

/* ---------------------------------------------------------------------------
   Tipos de compromisso (descobertos pelo nome do evento)
   --------------------------------------------------------------------------- */
enum Scene { beach, sunset, wedding, party, none }

class EvType {
  final String key;
  final RegExp? re;
  final IconData icon;
  final Scene scene;
  final String one, many;
  final bool countDays, note;
  const EvType(this.key, this.re, this.icon, this.scene, this.one, this.many, {this.countDays = false, this.note = false});
}

final types = <EvType>[
  EvType('travel', null,
      Icons.flight, Scene.beach, 'viagem', 'viagens'),
  EvType('off', RegExp(r'folga|f[ée]rias|descanso|day ?off|feriado|recesso', caseSensitive: false),
      Icons.hotel, Scene.none, 'dia de folga', 'dias de folga', countDays: true),
  EvType('grad', RegExp(r'formatura|cola[çc][ãa]o|gradua', caseSensitive: false),
      Icons.school, Scene.sunset, 'formatura', 'formaturas'),
  EvType('wedding', RegExp(r'casamento|noivado|bodas|wedding', caseSensitive: false),
      Icons.diamond_outlined, Scene.wedding, 'casamento', 'casamentos', note: true),
  EvType('bday', RegExp(r'anivers[áa]rio|niver|birthday', caseSensitive: false),
      Icons.cake, Scene.party, 'aniversário', 'aniversários'),
  EvType('health', RegExp(r'm[ée]dic|consulta|exame|dentista|terapia', caseSensitive: false),
      Icons.medical_services, Scene.none, 'consulta', 'consultas'),
  EvType('work', RegExp(r'reuni[ãa]o|meeting|treinamento|workshop|apresenta', caseSensitive: false),
      Icons.work, Scene.none, 'reunião', 'reuniões'),
  EvType('love', RegExp(r'encontro|jantar|cinema|show', caseSensitive: false),
      Icons.favorite, Scene.party, 'programa a dois', 'programas a dois'),
];
const otherType = EvType('other', null, Icons.event, Scene.none, 'outro compromisso', 'outros compromissos');

EvType typeOf(String title, String desc, [String location = '']) =>
    types.firstWhere((t) => t.key == 'travel' ? isTravel(title, desc, location) : t.re!.hasMatch('$title $desc'), orElse: () => otherType);

/* ---------------------------------------------------------------------------
   Datas
   --------------------------------------------------------------------------- */
const meses = ['Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho', 'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro'];
const dsem = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom']; // DateTime.weekday 1..7

DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime today() => dayOnly(DateTime.now());
bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
String pad(int n) => n.toString().padLeft(2, '0');
String dayKey(DateTime d) => '${d.year}-${pad(d.month)}-${pad(d.day)}';
int daysBetween(DateTime a, DateTime b) => DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

/* ---------------------------------------------------------------------------
   Evento
   --------------------------------------------------------------------------- */
const categoryIcons=[Icons.star,Icons.sports_soccer,Icons.pets,Icons.business_center,Icons.flight,Icons.home,Icons.restaurant,Icons.favorite,Icons.school,Icons.music_note];
final customCategories=<String,Map>{};
EvType? customType(String? key){
 final c=customCategories[key];
 if(c==null)return null;
 return EvType(key!,null,categoryIcons[c['icon']],Scene.none,c['name'],c['name']);
}

class CalEvent {
  final String id;
  final int eventId, calendarId, beginMs, endMs;
  final String title, location, desc;
  final bool allDay;
  final DateTime start, end, startDay, lastDay;
  final int? eventColor;
  late Color color;
  EventStyle appearance=const EventStyle();
  /// De quem é, quando há duas agendas na Agenda a dois: 'me' (meu), 'her' (dela) ou 'both' (a dois).
  String? owner;
  String? originalTitle;
  String? originalLocation;
  final EvType? _overrideType;
  late final EvType type = _overrideType ?? typeOf(originalTitle ?? title, desc, originalLocation ?? location);

  String get styleKey => '$calendarId:$eventId';

  bool activeAtOrAfter(DateTime now) => allDay
      ? !lastDay.isBefore(dayOnly(now))
      : end.isAfter(now) || !start.isBefore(now);

  CalEvent styled(EventStyle style) {
    final copy = CalEvent._(id, eventId, calendarId, beginMs, endMs, style.alias.isEmpty ? originalTitle??title : style.alias, style.hideLocation ? "" : originalLocation??location, desc,
        allDay, start, end, startDay, lastDay, eventColor,
        customType(style.category)??[...types, otherType].where((t) => t.key == style.category).firstOrNull);
    copy.appearance=style;
    copy.originalTitle=originalTitle??title;
    copy.originalLocation=originalLocation??location;
    final index = style.color??customCategories[style.category]?['color'] as int?;
    copy.color = index != null && index >= 0 && index < palette.length
        ? palette[index] : copy.defaultColor;
    return copy;
  }

  Color get defaultColor => EventAppearance.colorFor(this);

  CalEvent._(this.id, this.eventId, this.calendarId, this.beginMs, this.endMs, this.title, this.location, this.desc,
      this.allDay, this.start, this.end, this.startDay, this.lastDay, this.eventColor, [this._overrideType]);

  factory CalEvent.fromMap(Map m) {
    final allDay = m['allDay'] == true;
    final b = (m['begin'] as num).toInt(), e = (m['end'] as num).toInt();
    DateTime start, end;
    if (allDay) {
      // dia inteiro: o Android guarda meia-noite em UTC
      final su = DateTime.fromMillisecondsSinceEpoch(b, isUtc: true), eu = DateTime.fromMillisecondsSinceEpoch(e, isUtc: true);
      start = DateTime(su.year, su.month, su.day);
      end = DateTime(eu.year, eu.month, eu.day);
    } else {
      start = DateTime.fromMillisecondsSinceEpoch(b);
      end = DateTime.fromMillisecondsSinceEpoch(e);
    }
    final startDay = dayOnly(start);
    DateTime lastDay;
    if (allDay) {
      final n = daysBetween(start, end);
      lastDay = DateTime(start.year, start.month, start.day + (n < 1 ? 0 : n - 1));
    } else {
      final x = dayOnly(end.subtract(const Duration(milliseconds: 1)));
      lastDay = x.isBefore(startDay) ? startDay : x;
    }
    final title = (m['title'] as String?)?.trim();
    return CalEvent._(
      '${m['calendarId']}-${m['eventId']}-$b', (m['eventId'] as num).toInt(), (m['calendarId'] as num).toInt(), b, e,
      (title == null || title.isEmpty) ? '(Sem título)' : title, (m['location'] as String?) ?? '', (m['desc'] as String?) ?? '',
      allDay, start, end, startDay, lastDay, (m['eventColor'] as num?)?.toInt(),
    );
  }

  int get days => daysBetween(startDay, lastDay) + 1;
  bool covers(DateTime d) => !d.isBefore(startDay) && !d.isAfter(lastDay);

  /// ("17 a 19/11", "Ter – Qui · 14:00")
  (String, String) dateLabel() {
    final a = startDay, b = lastDay;
    String main, dw;
    if (sameDay(a, b)) {
      main = '${pad(a.day)}/${pad(a.month)}';
      dw = dsem[a.weekday - 1];
    } else {
      final two = daysBetween(a, b) == 1;
      main = a.month == b.month
          ? '${pad(a.day)}${two ? ' e ' : ' a '}${pad(b.day)}/${pad(b.month)}'
          : '${pad(a.day)}/${pad(a.month)} a ${pad(b.day)}/${pad(b.month)}';
      dw = '${dsem[a.weekday - 1]}${two ? ' e ' : ' – '}${dsem[b.weekday - 1]}';
    }
    if (!allDay) {
      String hm(DateTime d) => '${pad(d.hour)}:${pad(d.minute)}';
      dw += ' · ${hm(start)}${sameDay(start, end) ? '–${hm(end)}' : ''}';
    }
    return (main, dw);
  }
}

/// Chave da foto de um compromisso: vale para todos os eventos com o mesmo nome.
String photoKey(CalEvent e) => (e.originalTitle??e.title).toLowerCase();

/// Resolve a cor-base antes de aplicar os ajustes individuais.
List<CalEvent> colorize(List<CalEvent> list) {
  for (final e in list) {
    e.color = e.defaultColor;
  }
  list.sort((a, b) => a.start.compareTo(b.start));
  return list;
}

/// Exemplo (os mesmos dados da arte original)
List<CalEvent> demoEvents() {
  Map ad(String s, String e, String title, String loc, int color) {
    final sd = DateTime.parse(s), ed = DateTime.parse(e).add(const Duration(days: 1));
    return {
      'eventId': title.hashCode, 'calendarId': 0, 'title': title, 'location': loc, 'desc': '', 'allDay': true,
      'begin': DateTime.utc(sd.year, sd.month, sd.day).millisecondsSinceEpoch,
      'end': DateTime.utc(ed.year, ed.month, ed.day).millisecondsSinceEpoch, 'eventColor': color,
    };
  }
  return colorize([
    ad('2026-11-17', '2026-11-19', 'Auditoria – Pague Menos', 'João Pessoa – PB', 0xFF3F51B5),
    ad('2026-12-04', '2026-12-04', 'Folga', '', 0xFF8E24AA),
    ad('2026-12-05', '2026-12-06', 'Auditoria – CDA', 'João Pessoa – PB', 0xFF33B679),
    ad('2026-12-07', '2026-12-07', 'Folga', '', 0xFF8E24AA),
    ad('2026-12-12', '2026-12-12', 'Formatura do 3º ano', '', 0xFFE67C73),
    ad('2026-12-18', '2026-12-19', 'Casamento de Predo', 'Organização e participação', 0xFFF4511E),
    ad('2026-12-28', '2026-12-31', 'Auditoria – Agrofruta', 'Petrolina – PE', 0xFFF6BF26),
  ].map(CalEvent.fromMap).toList());
}

/// Compromissos de um período (1 ou 2 meses) e o mapa dia → compromissos.
({List<CalEvent> inRange, Map<String, List<CalEvent>> byDay}) periodData(List<CalEvent> evs, DateTime start, int months) {
  final end = DateTime(start.year, start.month + months, 0);
  final inRange = evs.where((e) => !e.lastDay.isBefore(start) && !e.startDay.isAfter(end)).toList();
  final byDay = <String, List<CalEvent>>{};
  for (final e in inRange) {
    for (var d = e.startDay.isBefore(start) ? start : e.startDay; !d.isAfter(end) && !d.isAfter(e.lastDay); d = DateTime(d.year, d.month, d.day + 1)) {
      (byDay[dayKey(d)] ??= []).add(e);
    }
  }
  return (inRange: inRange, byDay: byDay);
}

/// A lista já está em ordem de início. O fim de um evento com hora é exclusivo.
CalEvent? nextEvent(List<CalEvent> events, DateTime now) {
  return events.where((e) => e.activeAtOrAfter(now)).firstOrNull;
}

class EventStyle {
  final String? category;
  final int? color;
  final String alias;
  final bool favorite, compact, hideLocation;
  const EventStyle({this.category,this.color,this.alias='',this.favorite=false,this.compact=false,this.hideLocation=false});
  bool get isDefault=>category==null&&color==null&&alias.isEmpty&&!favorite&&!compact&&!hideLocation;
  Map<String,dynamic> toJson()=>{'category':category,'color':color,'alias':alias,'favorite':favorite,'compact':compact,'hideLocation':hideLocation};
  factory EventStyle.fromJson(Map m)=>EventStyle(category:m['category'],color:m['color'],alias:m['alias']??'',favorite:m['favorite']==true,compact:m['compact']==true,hideLocation:m['hideLocation']==true);
}


/// Manual choices are applied by styled(). Category colors are shared with
/// the native widget renderer through the daily snapshot.
abstract final class EventAppearance {
  static Color colorFor(CalEvent e) {
    final name = (e.originalTitle ?? e.title).toLowerCase();
    return switch(e.type.key) {
      'health'=>const Color(0xff246499),
      'travel'=>const Color(0xff19756f),
      'grad'||'off'=>const Color(0xff357460),
      'work'=>const Color(0xff634993),
      'love'||'bday'||'wedding'=>const Color(0xffad4269),
      _ when RegExp('caf[eé]|manicure|unha|salão|pedicure|almoço|restaurante').hasMatch(name)=>const Color(0xffa85833),
      _=>e.eventColor!=null?prettyColor(e.eventColor!):const Color(0xff792b78),
    };
  }
}


/// Rótulo curto do dono de um compromisso.
String? ownerLabel(String? owner) => switch (owner) {
      'me' => 'Meu',
      'her' => 'Dela',
      'both' => 'A dois',
      _ => null,
    };

/// Marca cada compromisso das duas agendas da Agenda a dois como meu, dela ou a dois.
/// Um compromisso que está nas duas agendas (mesmo início, fim e título, como um convite
/// aceito) vira "a dois" e aparece uma vez só. Compromissos de outras agendas ficam sem marca.
List<CalEvent> markOwners(List<CalEvent> events, int mine, int hers) {
  String twin(CalEvent e) => '${e.beginMs}|${e.endMs}|${e.title.trim().toLowerCase()}';
  final hersByKey = <String, CalEvent>{
    for (final e in events) if (e.calendarId == hers) twin(e): e,
  };
  final shared = <String>{
    for (final e in events) if (e.calendarId == mine && hersByKey.containsKey(twin(e))) twin(e),
  };
  final out = <CalEvent>[];
  for (final e in events) {
    if (e.calendarId == mine) {
      e.owner = shared.contains(twin(e)) ? 'both' : 'me';
    } else if (e.calendarId == hers) {
      if (shared.contains(twin(e))) continue;
      e.owner = 'her';
    } else {
      e.owner = null;
    }
    out.add(e);
  }
  return out;
}
