import 'dart:io';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';

import 'look.dart';
import 'model.dart';
import 'design.dart';

/* ---------------------------------------------------------------------------
   Estilo
   --------------------------------------------------------------------------- */
// Cores do tema escolhido (veja look.dart)
Color get gold => th.accent;
Color get goldSoft => th.accentSoft;

/// Cor da etiqueta de dono (Meu, Dela, A dois).
Color ownerColor(String owner) => switch (owner) {
      'me' => const Color(0xFF2F6FCF),
      'her' => const Color(0xFFC4457F),
      _ => const Color(0xFF8A5CC9),
    };

/// Etiqueta pequena "Meu", "Dela" ou "A dois".
class OwnerTag extends StatelessWidget {
  final String owner;
  const OwnerTag(this.owner, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = ownerColor(owner);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(8)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(owner == 'both' ? Icons.favorite : Icons.person, size: 12, color: Colors.white),
        const SizedBox(width: 4),
        Text(ownerLabel(owner)!, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: .4, color: Colors.white)),
      ]),
    );
  }
}
Color get fg => th.fg;
Color get fgSoft => th.fgSoft;
Color get fgFaint => th.fgFaint;
Color get panelColor => th.panel;
Color get onAccent => th.onAccent;
const ink = Color(0xFF121826);
const paper = Color(0xFFF3F4F7);
const line = Color(0xFFE3E5EA);

TextStyle serif(double size, {Color? color}) => TextStyle(fontFamily:'DMSerifDisplay',fontSize: size, color: color ?? fg, height: 1.05);
TextStyle hand(double size, {Color? color}) => TextStyle(fontFamily:'Caveat',fontSize: size, color: color ?? gold, fontWeight: FontWeight.w600, height: 1);

class Background extends StatelessWidget {
  final Widget child;
  final Color? fill;
  const Background({super.key,this.fill, required this.child});
  @override
  Widget build(BuildContext context) => fill!=null ? ColoredBox(color:fill!,child:child):DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: th.bg, stops: const [0, .35, 1]),
    ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(-1.1, -1.05),
          radius: 1.1,
          colors: [
            th.glow,
            th.glow.withValues(alpha: th.glow.a * .35),
            th.glow.withValues(alpha: 0),
          ],
          stops: const [0, .35, 1],
        ),
      ),
      child: child,
    ),
  );
}

class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Gradient? gradient;
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.gradient});
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: gradient == null ? panelColor : null,
      gradient: gradient,
      border: Border.all(color: fg.withValues(alpha:.12)),
      borderRadius: BorderRadius.circular(AppRadius.panel),
    ),
    child: Material(type: MaterialType.transparency, child: child),
  );
}

/* ---------------------------------------------------------------------------
   Cabeçalho
   --------------------------------------------------------------------------- */
class Header extends StatelessWidget {
  final DateTime start;
  final String tagline;
  final VoidCallback onPrev, onNext, onToday, onMenu, onShare;
  final VoidCallback? onSearch;
  final String heading;
  final bool compact;
  final bool calendar;
  final VoidCallback? create, pickDate;
  const Header({super.key,this.calendar=false,this.create,this.pickDate,this.heading="Agenda",this.compact=false, this.onSearch, required this.start, required this.tagline, required this.onPrev, required this.onNext, required this.onToday, required this.onMenu, required this.onShare});

  @override
  Widget build(BuildContext context) {
    if(calendar) {
      return Row(children:[
        Expanded(child:FittedBox(alignment:Alignment.centerLeft,fit:BoxFit.scaleDown,child:Text(heading,style:TextStyle(fontSize:26,fontWeight:FontWeight.w800,color:fg)))),
        const SizedBox(width:6),
        Flexible(child:TextButton(onPressed:onShare,style:TextButton.styleFrom(padding:const EdgeInsets.symmetric(horizontal:3)),
          child:const FittedBox(fit:BoxFit.scaleDown,child:Row(children:[Icon(Icons.share,size:18),SizedBox(width:6),Text('Compartilhar',style:TextStyle(fontSize:13))])))),
        IconButton(tooltip:'Buscar compromissos',onPressed:onSearch,icon:Icon(Icons.search,color:fg)),
        IconButton(tooltip:'Ajustes',onPressed:onMenu,icon:Icon(Icons.settings_outlined,color:fg)),
      ]);
    }
    final (period, year) = periodLabel(start, look.months);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children:[
          Expanded(child:Text(heading,style:TextStyle(fontSize:26,fontWeight:FontWeight.w800,color:fg))),
          IconButton(tooltip:'Buscar compromissos',onPressed:onSearch,icon:Icon(Icons.search,color:fg)),
          IconButton(tooltip:'Ajustes',onPressed:onMenu,icon:Icon(Icons.settings_outlined,color:fg)),
        ]),
        const SizedBox(height:6),
        Wrap(spacing:8,runSpacing:6,children:[
          if(create!=null) FilledButton.icon(style:FilledButton.styleFrom(padding:const EdgeInsets.symmetric(horizontal:13),minimumSize:const Size(0,46)),onPressed:create,icon:const Icon(Icons.add,size:20),label:const Text('Novo evento')),
          OutlinedButton.icon(style:OutlinedButton.styleFrom(padding:const EdgeInsets.symmetric(horizontal:13),minimumSize:const Size(0,46),side:BorderSide(color:goldSoft)),onPressed:onShare,icon:const Icon(Icons.share,size:19),label:const Text('Compartilhar')),
        ]),
        if(!compact) ...[
          const SizedBox(height:8),
          Row(children:[
            _RoundBtn(icon: Icons.chevron_left, onTap: onPrev, label: 'Mês anterior'),
            Expanded(child:TextButton(onPressed:pickDate,style:TextButton.styleFrom(padding:const EdgeInsets.symmetric(horizontal:4)),child:Text('${look.months==2?"${meses[start.month-1].substring(0,3)} – ${meses[start.month%12].substring(0,3)}":period}  $year',textAlign:TextAlign.center,style:TextStyle(fontWeight:FontWeight.w700,color:fg)))),
            TextButton(onPressed:onToday,style:TextButton.styleFrom(backgroundColor:gold.withValues(alpha:.09),padding:const EdgeInsets.symmetric(horizontal:10)),child:const Text('Mês atual')),
            const SizedBox(width:5),
            _RoundBtn(icon: Icons.chevron_right, onTap: onNext, label: 'Próximo mês'),
          ]),
        ],
        if (look.showPhrases && tagline.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(right: 18),
              child: Transform.rotate(
                angle: -.2,
                child: Text(tagline, textAlign: TextAlign.center, style: hand(24)),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _RoundBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String label;
  const _RoundBtn({required this.icon, required this.onTap, required this.label});
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: Material(
      color: th.panelSolid.withValues(alpha: .7),
      shape: CircleBorder(side: BorderSide(color: goldSoft)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(width: 48, height: 48, child: Icon(icon, color: fg, size: 26)),
      ),
    ),
  );
}

/* ---------------------------------------------------------------------------
   Próximo compromisso
   --------------------------------------------------------------------------- */
class HeroCard extends StatelessWidget {
  final CalEvent e;
  final VoidCallback onTap;
  final DateTime? reference;
  final String? remaining;
  const HeroCard({super.key,this.remaining, this.reference, required this.e, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final t = reference ?? today();
    final diff = daysBetween(t, e.startDay);
    final when = diff <= 0
        ? (sameDay(e.startDay, e.lastDay) ? 'Hoje' : 'Acontecendo agora')
        : diff == 1
        ? 'Amanhã'
        : 'Daqui a $diff dias';
    final (main, dw) = e.dateLabel();
    return GestureDetector(
      onTap: onTap,
      child: Panel(
        padding: const EdgeInsets.all(15),
        gradient: LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors: [Color.lerp(th.panelSolid, e.color, th.dark ? .23 : .13)!, th.panelSolid]),
        child: Row(
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(color: e.color, borderRadius: BorderRadius.circular(16)),
              child: Icon(e.type.icon, color: textOn(e.color), size: 34),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text([when.toUpperCase(),?remaining].join('  ·  '), style: TextStyle(color: fgSoft, fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(
                    e.title,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: fg),
                  ),
                  const SizedBox(height: 2),
                  Text('$main · $dw', style: TextStyle(fontSize: 14, color: fgSoft)),
                  if(e.location.isNotEmpty)Text(e.location,maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(fontSize:13,color:fgSoft)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/* ---------------------------------------------------------------------------
   Mês
   --------------------------------------------------------------------------- */
class MonthPanel extends StatelessWidget {
  final DateTime month;
  final Map<String, List<CalEvent>> byDay;
  final void Function(DateTime) onTapDay;
  final void Function(CalEvent,DateTime)? onMove;
  final Color Function(CalEvent)? indicator;
  final DateTime? selected;
  final Widget? navigation;
  const MonthPanel({super.key,this.selected,this.navigation,this.indicator,this.onMove, required this.month, required this.byDay, required this.onTapDay});

  @override
  Widget build(BuildContext context) {
    final first = DateTime(month.year, month.month, 1);
    final n = DateTime(month.year, month.month + 1, 0).day;
    final lead = first.weekday - 1;
    final cells = <DateTime?>[...List.filled(lead, null), for (var d = 1; d <= n; d++) DateTime(month.year, month.month, d)];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }
    final t = today();

    Widget cell(DateTime? d, int col) {
      final border = Border(
        right: col < 6 ? const BorderSide(color: line) : BorderSide.none,
        bottom: const BorderSide(color: line),
      );
      if (d == null) return indicator!=null?const SizedBox.shrink():Container(decoration: BoxDecoration(border: border));
      final evs = byDay[dayKey(d)] ?? const [];
      final isToday = sameDay(d, t);
      final active = selected==null ? isToday : sameDay(d,selected!);
      final has = evs.isNotEmpty;
      final c = has ? evs.first.color : null;
      final tile = indicator!=null ? Semantics(
        button:true,selected:active,label:'${d.day} de ${meses[d.month-1]}, ${evs.isEmpty?"dia livre":evs.length==1?"1 compromisso":"${evs.length} compromissos"}${isToday?", hoje":""}',
        excludeSemantics:true,child:InkWell(onTap:()=>onTapDay(d),borderRadius:BorderRadius.circular(12),
          child:Container(margin:const EdgeInsets.all(2),decoration:BoxDecoration(
            color:active?gold:has?indicator!(evs.first).withValues(alpha:.14):null,
            border:isToday&&!active?Border.all(color:gold,width:1.4):null,
            borderRadius:BorderRadius.circular(12)),
          child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
            Flexible(child:FittedBox(fit:BoxFit.scaleDown,child:Text('${d.day}',style:TextStyle(fontSize:16,fontWeight:active||isToday||has?FontWeight.w800:FontWeight.w500,color:active?onAccent:fg)))),
            const SizedBox(height:3),
            SizedBox(height:6,child:Row(mainAxisAlignment:MainAxisAlignment.center,children:[
             for(final e in evs.take(3)) Container(width:6,height:6,margin:const EdgeInsets.symmetric(horizontal:1),decoration:BoxDecoration(color:active?onAccent:indicator!(e),shape:BoxShape.circle)),
            ])),
          ]))))
      : GestureDetector(
        onTap: () => onTapDay(d),
        child: Container(
          decoration: BoxDecoration(border: border),
          child: Stack(
            children: [
              Positioned.fill(
                child: Container(
                  margin: const EdgeInsets.all(3),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: c,
                    borderRadius: BorderRadius.circular(10),
                    border: isToday ? Border.all(color: has ? const Color(0xFF111111) : gold, width: 2.2) : null,
                  ),
                  child: Text(
                    '${d.day}',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: c != null ? textOn(c) : ink),
                  ),
                ),
              ),
              if (evs.length > 1)
                Positioned(
                  right: 6,
                  bottom: 6,
                  child: Row(
                    children: [
                      for (final e in evs.skip(1).take(3))
                        Container(
                          width: 7,
                          height: 7,
                          margin: const EdgeInsets.only(left: 2),
                          decoration: BoxDecoration(
                            color: e.color,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
      if(onMove==null)return tile;
      return DragTarget<List<CalEvent>>(
        onAcceptWithDetails:(details)async{
          final list=details.data;
          final e=list.length==1?list.first:await showModalBottomSheet<CalEvent>(context:context,builder:(ctx)=>SafeArea(child:ListView(shrinkWrap:true,children:[
            const ListTile(title:Text('Qual compromisso mover?')),
            for(final item in list)ListTile(title:Text(item.title),subtitle:Text(item.dateLabel().$2),onTap:()=>Navigator.pop(ctx,item))
          ])));
          if(e!=null&&context.mounted)onMove!(e,d);
        },
        builder:(ctx,candidates,rejected){
          if(candidates.isNotEmpty)return ColoredBox(color:gold,child:Center(child:Text('${d.day}',style:TextStyle(color:onAccent))));
          if(!has)return tile;
          return LongPressDraggable<List<CalEvent>>(data:evs,feedback:Material(color:Colors.transparent,child:CircleAvatar(backgroundColor:gold,foregroundColor:onAccent,child:Text('${d.day}'))),child:tile);
        });
    }

    if(indicator!=null){
      final total=byDay.entries.where((entry)=>entry.key.startsWith('${month.year}-${pad(month.month)}-')).length;
      return Panel(padding:const EdgeInsets.fromLTRB(6,4,6,8),child:Column(children:[
        if(navigation!=null) navigation! else Padding(padding:const EdgeInsets.fromLTRB(6,2,6,12),child:Row(children:[
          Expanded(child:Text(meses[month.month-1],style:TextStyle(fontSize:21,fontWeight:FontWeight.w800,color:fg))),
          Flexible(child:Text(total==0?'Mês livre':total==1?'1 dia ocupado':'$total dias ocupados',style:TextStyle(color:fgSoft,fontSize:13))),
        ])),
        Row(children:[for(final name in dsem)Expanded(child:Text(MediaQuery.textScalerOf(context).scale(16)>18?name[0]:name,textAlign:TextAlign.center,style:TextStyle(fontSize:13,color:fgSoft,fontWeight:FontWeight.w600)))]),
        const SizedBox(height:5),
        for(var r=0;r<cells.length/7;r++)SizedBox(height:MediaQuery.textScalerOf(context).scale(20)+24,child:Row(crossAxisAlignment:CrossAxisAlignment.stretch,children:[for(int c=0;c<7;c++)Expanded(child:cell(cells[r*7+c],c))])),
      ]));
    }
    return Panel(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
            child: Row(
              children: [
                Icon(Icons.calendar_month_outlined, color: fg, size: 30),
                const SizedBox(width: 12),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${meses[month.month - 1]} / ${month.year}',
                      style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: fg, letterSpacing: -.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Container(
              color: paper,
              child: Column(
                children: [
                  Container(
                    color: const Color(0xFFECEEF2),
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    child: Row(
                      children: [
                        for (final d in dsem)
                          Expanded(
                            child: Text(
                              d,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF2A3140)),
                            ),
                          ),
                      ],
                    ),
                  ),
                  for (var r = 0; r < cells.length / 7; r++)
                    Row(
                      children: [for (var c = 0; c < 7; c++) Expanded(child: AspectRatio(aspectRatio: 1.18, child: cell(cells[r * 7 + c], c)))],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/* ---------------------------------------------------------------------------
   Cartões do "Detalhe da Programação"
   --------------------------------------------------------------------------- */
class EventCard extends StatelessWidget {
  final CalEvent e;
  final bool flash;
  final String? photo;
  final VoidCallback? onTap;
  final bool isNew;
  const EventCard({super.key, required this.e, this.onTap, this.flash = false, this.photo, this.isNew = false});

  @override
  Widget build(BuildContext context) {
    final (main, dw) = e.dateLabel();
    if(e.appearance.compact){
      return Material(color:Color.lerp(Colors.white,e.color,.28),borderRadius:BorderRadius.circular(12),child:ListTile(
      dense:true,onTap:onTap,leading:Icon(e.appearance.favorite?Icons.star:e.type.icon,color:ink),title:Row(children:[if(e.owner!=null)...[OwnerTag(e.owner!),const SizedBox(width:6)],Expanded(child:Text(e.title,style:const TextStyle(color:ink)))]),subtitle:Text('$main · $dw',style:const TextStyle(color:ink))));
    }
    final t = e.type;
    final m = RegExp(r'^(.+?)\s*[–-]\s*(.+)$').firstMatch(e.title);
    const base = TextStyle(fontSize: 15.5, color: ink, height: 1.4);
    final spans = <InlineSpan>[
      TextSpan(
        text: main,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      TextSpan(text: '  ($dw)', style: const TextStyle(fontSize: 13.5)),
    ];
    if (t.key == 'travel') {
      if (e.location.isNotEmpty) {
        spans.add(
          TextSpan(
            text: '\n${e.location}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        );
      }
      spans.add(
        m != null
            ? TextSpan(
                children: [
                  TextSpan(text: '\n${m[1]} – '),
                  TextSpan(
                    text: m[2],
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              )
            : TextSpan(text: '\n${e.title}'),
      );
    } else {
      spans.add(
        TextSpan(
          text: '\n${e.title}',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      );
      if (e.location.isNotEmpty) spans.add(TextSpan(text: '\n${e.location}'));
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          transform: flash ? (Matrix4.identity()..scaleByDouble(1.02, 1.02, 1, 1)) : Matrix4.identity(),
          transformAlignment: Alignment.center,
          decoration: BoxDecoration(
            color: Color.lerp(Colors.white, e.color, .26),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Color.lerp(Colors.white, e.color, .45)!, width: 2),
            boxShadow: flash ? [BoxShadow(color: gold, spreadRadius: 3)] : null,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(width: 40, child: Icon(e.appearance.favorite?Icons.star:t.icon, size: 30, color: Color.lerp(e.color, Colors.black, .35))),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text.rich(TextSpan(style: base, children: spans)),
                        ),
                      ),
                      if (t.scene != Scene.none || photo != null) ...[const SizedBox(width: 8), SceneBox(scene: t.scene, photo: photo)],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (e.owner != null)
          Positioned(left: 10, top: -9, child: OwnerTag(e.owner!)),
        if (isNew)
          Positioned(
            right: 8,
            top: -9,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: gold, borderRadius: BorderRadius.circular(8)),
              child: Text('NOVO', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: .8, color: onAccent)),
            ),
          ),
        Positioned(
          left: -22,
          top: 0,
          bottom: 0,
          child: Center(
            child: Container(
              width: 15,
              height: 15,
              decoration: BoxDecoration(
                color: e.color,
                shape: BoxShape.circle,
                border: Border.all(color: th.panelSolid, width: 2),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class SceneBox extends StatelessWidget {
  final Scene scene;
  final String? photo;
  const SceneBox({super.key, required this.scene, this.photo});
  @override
  Widget build(BuildContext context) {
    Widget inner;
    if (photo != null) {
      inner = Image.file(File(photo!), fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox());
    } else {
      switch (scene) {
        case Scene.beach:
          inner = CustomPaint(painter: _BeachPainter());
        case Scene.sunset:
          inner = _emoji('🎓', const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2C3B6E), Color(0xFFD9775A), Color(0xFFF6B36B)], stops: [0, .65, 1]));
        case Scene.wedding:
          inner = _emoji('💍', const LinearGradient(colors: [Color(0xFFF6EFE4), Color(0xFFE7D3B5)]));
        case Scene.party:
          inner = _emoji('🎉', const LinearGradient(colors: [Color(0xFFFFD6E8), Color(0xFFC9B6FF)]));
        case Scene.none:
          inner = const SizedBox();
      }
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 74,
        child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 66), child: inner),
      ),
    );
  }

  Widget _emoji(String e, Gradient g) => DecoratedBox(
    decoration: BoxDecoration(gradient: g),
    child: Center(child: Text(e, style: const TextStyle(fontSize: 30))),
  );
}

class _BeachPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final sky = Rect.fromLTWH(0, 0, s.width, s.height * .38);
    canvas.drawRect(sky, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF7CC8F0), Color(0xFFB7E3F7)]).createShader(sky));
    // prédios no horizonte
    final rnd = math.Random(7);
    var x = s.width * .06;
    while (x < s.width * .94) {
      final w = 4.0 + rnd.nextDouble() * 5, h = s.height * (.08 + rnd.nextDouble() * .2);
      canvas.drawRect(Rect.fromLTWH(x, s.height * .38 - h, w, h), Paint()..color = rnd.nextBool() ? const Color(0xFFE9EEF3) : const Color(0xFFCFD9E2));
      x += w + 1.5;
    }
    final sea = Rect.fromLTWH(0, s.height * .38, s.width, s.height * .62);
    canvas.drawRect(sea, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1FA3B8), Color(0xFF0B7F92)]).createShader(sea));
    final sand = Path()
      ..moveTo(0, s.height * .78)
      ..quadraticBezierTo(s.width * .5, s.height * .62, s.width, s.height * .48)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    canvas.drawPath(sand, Paint()..color = const Color(0xFFF1D7A2));
    final foam = Path()
      ..moveTo(0, s.height * .78)
      ..quadraticBezierTo(s.width * .5, s.height * .62, s.width, s.height * .48);
    canvas.drawPath(
      foam,
      Paint()
        ..color = fgSoft
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class TimelinePanel extends StatelessWidget {
  final List<CalEvent> events;
  final Map<String, String> photos;
  final String? flashId;
  final Key? Function(CalEvent)? keyFor;
  final void Function(CalEvent)? onTap;
  final int? maxItems;
  final Set<int> newIds;
  const TimelinePanel({super.key, required this.events, required this.photos, this.flashId, this.keyFor, this.onTap, this.maxItems, this.newIds = const {}});

  @override
  Widget build(BuildContext context) {
    final shown = maxItems != null && events.length > maxItems! ? events.take(maxItems!).toList() : events;
    final extra = events.length - shown.length;
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.list_alt, color: fg, size: 30),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Detalhe da Programação',
                  style: TextStyle(fontSize: 23, fontWeight: FontWeight.w600, color: fg),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (events.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Center(
                child: Text(
                  'Nenhum compromisso neste período.\nAproveite! ☀️',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: fgSoft),
                ),
              ),
            )
          else
            Stack(
              children: [
                Positioned(left: 8, top: 10, bottom: 10, child: Container(width: 2, color: fgFaint)),
                Padding(
                  padding: const EdgeInsets.only(left: 22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final e in shown)
                        Padding(
                          key: keyFor?.call(e),
                          padding: const EdgeInsets.only(bottom: 10),
                          child: EventCard(e: e, flash: flashId == e.id, photo: photos[photoKey(e)], isNew: newIds.contains(e.eventId), onTap: onTap == null ? null : () => onTap!(e)),
                        ),
                      if (extra > 0) Text('+ $extra ${extra == 1 ? 'compromisso' : 'compromissos'}', style: TextStyle(fontSize: 15, color: fgSoft)),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/* ---------------------------------------------------------------------------
   Legenda e resumo
   --------------------------------------------------------------------------- */
String shortTitle(String t) {
  final m = RegExp(r'^auditoria\s*[–-]\s*(.+)$', caseSensitive: false).firstMatch(t);
  return m != null ? '${m[1]} (viagem)' : t;
}

class LegendPanel extends StatelessWidget {
  final List<CalEvent> events;
  const LegendPanel({super.key, required this.events});
  @override
  Widget build(BuildContext context) {
    final seen = <String, CalEvent>{};
    for (final e in events) {
      seen.putIfAbsent(e.title.toLowerCase(), () => e);
    }
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Legenda',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: fg),
          ),
          const SizedBox(height: 12),
          if (seen.isEmpty) Text('—', style: TextStyle(color: fgSoft)),
          for (final e in seen.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(color: e.color, borderRadius: BorderRadius.circular(6)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        style: TextStyle(fontSize: 15.5, color: fg),
                        children: [
                          TextSpan(text: shortTitle(e.title)),
                          if (e.type.key == 'travel' && e.location.isNotEmpty)
                            TextSpan(
                              text: '  (${e.location.split(RegExp(r'[–-]')).first.trim()})',
                              style: TextStyle(color: fgSoft),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class SummaryPanel extends StatelessWidget {
  final List<CalEvent> events;
  final int busyDays;
  final Map<String, List<CalEvent>>? byDay;
  final String quote;
  const SummaryPanel({super.key, this.byDay, required this.events, required this.busyDays, required this.quote});
  @override
  Widget build(BuildContext context) {
    final groups = <String, ({EvType t, int n, int days})>{};
    for (final e in events) {
      final g = groups[e.type.key];
      groups[e.type.key] = (t: e.type, n: (g?.n ?? 0) + 1, days: (g?.days ?? 0) + e.days);
    }
    final order = [...types.map((t) => t.key), 'other'];
    final list = groups.values.toList()..sort((a, b) => order.indexOf(a.t.key).compareTo(order.indexOf(b.t.key)));
    final st = TextStyle(fontSize: 16.5, color: fg);

    Widget row(IconData ic, InlineSpan text) => Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Row(
        children: [
          Icon(ic, color: fg, size: 24),
          const SizedBox(width: 12),
          Expanded(child: Text.rich(text, style: st)),
        ],
      ),
    );

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.event_note, color: fg, size: 28),
              SizedBox(width: 10),
              Text(
                'Resumo',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: fg),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (final g in list)
            row(
              g.t.icon,
              TextSpan(
                children: [
                  TextSpan(
                    text: () {
                      final n = g.t.countDays
                          ? (byDay?.values.where((day) => day.any((e) => e.type.key == g.t.key)).length ?? g.days)
                          : g.n;
                      return '$n ${n == 1 ? g.t.one : g.t.many}';
                    }(),
                  ),
                  if (g.t.note && g.days > g.n)
                    TextSpan(
                      text: '  (${g.days} dias de compromisso)',
                      style: TextStyle(fontSize: 13.5, color: fgSoft),
                    ),
                ],
              ),
            ),
          Divider(color: fgFaint, height: 18),
          row(
            Icons.calendar_today_outlined,
            TextSpan(
              children: [
                const TextSpan(text: 'Total de compromissos: '),
                TextSpan(
                  text: '${events.length}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          row(Icons.favorite_border, TextSpan(text: '$busyDays dias ocupados no período')),
          if (look.showPhrases && quote.trim().isNotEmpty) ...[
            Divider(color: goldSoft, height: 24),
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Transform.rotate(
                  angle: -.12,
                  child: Text(
                    quote,
                    textAlign: TextAlign.center,
                    style: hand(32, color: fg),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// "Novembro e Dezembro" / "2026"  ou  "Novembro" / "2026"
(String, String) periodLabel(DateTime start, int months) {
  if (months == 1) return (meses[start.month - 1], '${start.year}');
  final m2 = DateTime(start.year, start.month + 1);
  final year = start.year == m2.year ? '${start.year}' : '${start.year}/${m2.year % 100}';
  return ('${meses[start.month - 1]} e ${meses[m2.month - 1]}', year);
}

/// Mostra o primeiro filho que cabe na altura disponível (do maior para o menor).
/// Usado na imagem em pé: a lista mostra quantos compromissos couberem.
class FirstThatFits extends MultiChildRenderObjectWidget {
  const FirstThatFits({super.key, required super.children});
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFirstFit();
}

class _FitData extends ContainerBoxParentData<RenderBox> {}

class _RenderFirstFit extends RenderBox with ContainerRenderObjectMixin<RenderBox, _FitData>, RenderBoxContainerDefaultsMixin<RenderBox, _FitData> {
  RenderBox? _chosen;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FitData) child.parentData = _FitData();
  }

  @override
  void performLayout() {
    final loose = BoxConstraints(minWidth: constraints.minWidth, maxWidth: constraints.maxWidth);
    _chosen = null;
    var child = firstChild;
    while (child != null) {
      child.layout(loose, parentUsesSize: true);
      if (_chosen == null && child.size.height <= constraints.maxHeight) _chosen = child;
      child = childAfter(child);
    }
    _chosen ??= lastChild;
    size = constraints.constrain(_chosen?.size ?? Size.zero);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final c = _chosen;
    if (c != null) context.paintChild(c, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => false;
}

class SyncBar extends StatelessWidget {
  final DateTime? lastSync;
  final bool busy, failed;
  final VoidCallback onRefresh;

  const SyncBar({super.key, required this.lastSync, required this.busy,
      required this.failed, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final time = lastSync;
    final stamp = time == null ? '' :
        '${sameDay(time, today()) ? '' : '${pad(time.day)}/${pad(time.month)} '}${pad(time.hour)}:${pad(time.minute)}';
    final label = busy ? 'Lendo agenda…'
        : failed ? (time == null ? 'Não foi possível ler a agenda' : 'Falha ao atualizar. Última leitura às $stamp')
        : 'Agenda lida às $stamp';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        if (busy)
          SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, color: gold))
        else
          Icon(failed ? Icons.sync_problem : Icons.check_circle_outline, color: failed ? gold : fgSoft, size: 19),
        const SizedBox(width: 8),
        Expanded(child: Text(label, semanticsLabel: label, style: TextStyle(fontSize: 14, color: fgSoft))),
        if (failed && !busy)
          TextButton(onPressed: onRefresh, child: const Text('Tentar de novo'))
        else
          IconButton(tooltip: 'Atualizar agenda', onPressed: busy ? null : onRefresh, icon: const Icon(Icons.refresh)),
      ]),
    );
  }
}
