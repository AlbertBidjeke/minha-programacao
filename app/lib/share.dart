import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'look.dart';
import 'planning.dart';
import 'model.dart';
import 'widgets.dart';

/// Tela "Compartilhar": escolhe 1 ou 2 meses e o formato, mostra a imagem pronta e manda para o WhatsApp etc.
class SharePage extends StatefulWidget {
  final DateTime start;
  final List<CalEvent> events; // todos os compromissos visíveis
  final Map<String, String> photos;
  final SharedPreferences? prefs;
  final MethodChannel channel;
  const SharePage({
    super.key,
    required this.start,
    required this.events,
    required this.photos,
    required this.prefs,
    required this.channel,
  });

  @override
  State<SharePage> createState() => _SharePageState();
}

class _SharePageState extends State<SharePage> {
  final boundary = GlobalKey();
  bool busy = false;
  late int months = look.months;

  final omitted = <String>{};
  bool privacy = false;
  String caption = '', heading = '';
  Color? background;
  String? sticker;
  Offset notePosition = const Offset(.1, .85),
      photoPosition = const Offset(.75, .05);

  @override
  void dispose() {
    if (sticker != null) {
      widget.channel
          .invokeMethod('deletePhoto', {'path': sticker})
          .catchError((_) => null);
    }
    super.dispose();
  }

  Future<void> _design() async {
    final list = periodData(widget.events, widget.start, months).inRange;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              16 + MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            children: [
              Text('Editar imagem', style: serif(24)),
              if (!privacy) ...[
                TextFormField(
                  initialValue: heading,
                  decoration: InputDecoration(
                    labelText: 'Título da imagem',
                    hintText: look.title,
                  ),
                  maxLength: 48,
                  onChanged: (v) => heading = v,
                ),
                TextFormField(
                  initialValue: caption,
                  decoration: const InputDecoration(labelText: 'Frase móvel'),
                  maxLength: 64,
                  onChanged: (v) => caption = v,
                ),
                const Text(
                  'Arraste a frase ou a foto sobre a prévia para escolher a posição.',
                ),
              ],
              if (!privacy)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.add_a_photo_outlined),
                  title: Text(
                    sticker == null ? 'Adicionar foto' : 'Remover foto',
                  ),
                  onTap: () async {
                    if (sticker != null) {
                      final previous = sticker;
                      refresh(() => sticker = null);
                      await widget.channel
                          .invokeMethod('deletePhoto', {'path': previous})
                          .catchError((_) => null);
                    } else {
                      final path = await widget.channel
                          .invokeMethod<String>('pickPhoto')
                          .catchError((_) => null);
                      if (path != null && ctx.mounted) {
                        refresh(() => sticker = path);
                      }
                    }
                  },
                ),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('Original'),
                    selected: background == null,
                    onSelected: (_) => refresh(() => background = null),
                  ),
                  for (final (name, color) in [
                    (
                      'Mar',
                      th.dark
                          ? const Color(0xff102842)
                          : const Color(0xffe3f7ff),
                    ),
                    (
                      'Rosa',
                      th.dark
                          ? const Color(0xff401936)
                          : const Color(0xffffebf5),
                    ),
                  ])
                    ChoiceChip(
                      label: Text(name),
                      selected: background == color,
                      onSelected: (_) => refresh(() => background = color),
                    ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Só disponibilidade'),
                subtitle: const Text(
                  'Oculta dados dos eventos, fotos, título e frases pessoais. Mantém os horários.',
                ),
                value: privacy,
                onChanged: (v) => refresh(() => privacy = v),
              ),
              ExpansionTile(
                title: Text(
                  'Escolher compromissos (${list.where((e) => !omitted.contains(e.id)).length})',
                ),
                children: [
                  for (final e in list)
                    CheckboxListTile(
                      title: Text(e.title),
                      subtitle: Text(e.dateLabel().$1),
                      value: !omitted.contains(e.id),
                      onChanged: (v) => refresh(() {
                        if (v == true) {
                          omitted.remove(e.id);
                        } else {
                          omitted.add(e.id);
                        }
                      }),
                    ),
                ],
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Ver prévia'),
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget _layer(Offset position, ValueChanged<Offset> change, Widget child) =>
      Positioned.fill(
        child: Align(
          alignment: FractionalOffset(position.dx, position.dy),
          child: GestureDetector(
            onPanUpdate: (details) {
              final box =
                  boundary.currentContext?.findRenderObject() as RenderBox?;
              if (box == null) return;
              final p = box.globalToLocal(details.globalPosition);
              final previous = box.globalToLocal(
                details.globalPosition - details.delta,
              );
              setState(
                () => change(
                  Offset(
                    (position.dx + (p.dx - previous.dx) / box.size.width)
                        .clamp(0, 1)
                        .toDouble(),
                    (position.dy + (p.dy - previous.dy) / box.size.height)
                        .clamp(0, 1)
                        .toDouble(),
                  ),
                ),
              );
            },
            child: child,
          ),
        ),
      );

  Future<void> _pdf(List<CalEvent> selected) async {
    final rows = pdfRows(selected, privacy);
    final format = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: const Text('PDF da imagem'),
              subtitle: const Text('Uma página igual à prévia.'),
              onTap: () => Navigator.pop(c, 'image'),
            ),
            ListTile(
              leading: const Icon(Icons.format_list_bulleted),
              title: const Text('PDF em lista'),
              subtitle: Text(
                '${rows.length} compromissos · Texto em páginas A4',
              ),
              enabled: rows.isNotEmpty,
              onTap: () => Navigator.pop(c, 'list'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || format == null) return;
    if (format == 'image') return _share(pdf: true);
    final confirmed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (c) => Scaffold(
          appBar: AppBar(title: const Text('Revisar PDF')),
          body: ListView.separated(
            itemCount: rows.length,
            separatorBuilder: (_, _) => const Divider(),
            itemBuilder: (_, i) => ListTile(title: Text(rows[i])),
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton.icon(
                onPressed: () => Navigator.pop(c, true),
                icon: const Icon(Icons.share),
                label: const Text('Compartilhar lista'),
              ),
            ),
          ),
        ),
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => busy = true);
    try {
      await widget.channel.invokeMethod('shareImage', {
        'pdf': true,
        'rows': rows,
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível exportar o PDF.')),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _share({bool pdf = false}) async {
    setState(() => busy = true);
    try {
      await Future.delayed(const Duration(milliseconds: 50));
      final ro =
          boundary.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await ro.toImage(pixelRatio: look.vertical ? 1.0 : 1.6);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      await widget.channel.invokeMethod('shareImage', {
        'pdf': pdf,
        'png': data!.buffer.asUint8List(),
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não consegui gerar a imagem. Tente de novo.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _choice(
    List<String> labels,
    List<IconData> icons,
    int selected,
    void Function(int) onTap,
  ) => Row(
    children: [
      for (var i = 0; i < labels.length; i++) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(
          child: Material(
            color: i == selected ? gold : panelColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: i == selected ? gold : goldSoft,
                width: 1.5,
              ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => onTap(i),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      icons[i],
                      size: 20,
                      color: i == selected ? onAccent : fg,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        labels[i],
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: i == selected ? onAccent : fg,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ],
  );

  @override
  Widget build(BuildContext context) {
    final (:inRange, :byDay) = periodData(
      widget.events
          .where((e) => !omitted.contains(e.id))
          .map((e) => privacy ? privateEvent(e) : e)
          .toList(),
      widget.start,
      months,
    );
    return Scaffold(
      backgroundColor: th.bg[1],
      appBar: AppBar(
        backgroundColor: th.bg[1],
        foregroundColor: fg,
        title: const Text('Compartilhar'),
        actions: [
          IconButton(
            tooltip: 'Compartilhar PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: busy ? null : () => _pdf(inRange),
          ),
          IconButton(
            tooltip: 'Editar imagem',
            icon: const Icon(Icons.tune),
            onPressed: busy ? null : _design,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Column(
              children: [
                _choice(
                  const ['1 mês', '2 meses'],
                  const [Icons.calendar_view_month, Icons.date_range],
                  months - 1,
                  (i) => setState(() => months = i + 1),
                ),
                const SizedBox(height: 8),
                _choice(
                  const ['Deitada', 'Em pé (Status)'],
                  const [Icons.crop_landscape, Icons.crop_portrait],
                  look.vertical ? 1 : 0,
                  (i) => setState(() {
                    look.vertical = i == 1;
                    lookUpdated(widget.prefs);
                  }),
                ),
              ],
            ),
          ),
          Expanded(
            child: InteractiveViewer(
              maxScale: 4,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: FittedBox(
                    child: RepaintBoundary(
                      key: boundary,
                      child: Stack(
                        children: [
                          Poster(
                            start: widget.start,
                            months: months,
                            vertical: look.vertical,
                            events: inRange,
                            byDay: byDay,
                            photos: privacy ? const {} : widget.photos,
                            heading: heading,
                            background: background,
                            privacy: privacy,
                          ),
                          if (!privacy && caption.trim().isNotEmpty)
                            _layer(
                              notePosition,
                              (p) => notePosition = p,
                              Container(
                                constraints: const BoxConstraints(
                                  maxWidth: 650,
                                ),
                                padding: const EdgeInsets.all(16),
                                color: th.panelSolid,
                                child: Text(caption, style: hand(44)),
                              ),
                            ),
                          if (sticker != null && !privacy)
                            _layer(
                              photoPosition,
                              (p) => photoPosition = p,
                              ClipRRect(
                                borderRadius: BorderRadius.circular(26),
                                child: Image.file(
                                  File(sticker!),
                                  width: 210,
                                  height: 210,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: gold,
                    foregroundColor: onAccent,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: busy ? null : _share,
                  icon: busy
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: onAccent,
                          ),
                        )
                      : const Icon(Icons.share),
                  label: Text(busy ? 'Preparando…' : 'Compartilhar'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A arte para compartilhar: deitada (como a imagem original) ou em pé (Status / Stories, 1080 × 1920).
CalEvent privateEvent(CalEvent e) {
  final result = CalEvent.fromMap({
    'calendarId': e.calendarId,
    'eventId': e.eventId,
    'begin': e.beginMs,
    'end': e.endMs,
    'allDay': e.allDay,
    'title': 'Ocupado',
  });
  result.color = palette.first;
  return result;
}

class Poster extends StatelessWidget {
  final String heading;
  final Color? background;
  final bool privacy;
  final DateTime start;
  final int months;
  final bool vertical;
  final List<CalEvent> events;
  final Map<String, List<CalEvent>> byDay;
  final Map<String, String> photos;
  const Poster({
    super.key,
    this.heading = "",
    this.background,
    this.privacy = false,
    required this.start,
    required this.months,
    required this.vertical,
    required this.events,
    required this.byDay,
    required this.photos,
  });

  static const gap = 14.0;

  Widget _logo(double size) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      border: Border.all(color: fg, width: size / 17),
      borderRadius: BorderRadius.circular(size / 4.4),
    ),
    child: Icon(Icons.calendar_view_month, color: fg, size: size * .57),
  );

  Widget _titles(double big) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          privacy
              ? 'Disponibilidade'
              : heading.trim().isEmpty
              ? look.title
              : heading,
          style: serif(big),
        ),
        if (!privacy && look.subtitle.trim().isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(look.subtitle, style: serif(big * .48)),
        ],
      ],
    ),
  );

  Widget _period(double big) {
    final (period, year) = periodLabel(start, months);
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            period,
            style: TextStyle(fontSize: big * .62, color: fg),
          ),
          Text(year, style: serif(big, color: gold)),
        ],
      ),
    );
  }

  bool get _phrase =>
      !privacy && look.showPhrases && look.tagline.trim().isNotEmpty;

  Widget _months() {
    final m2 = DateTime(start.year, start.month + 1);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: MonthPanel(month: start, byDay: byDay, onTapDay: (_) {}),
        ),
        if (months == 2) ...[
          const SizedBox(width: gap),
          Expanded(
            child: MonthPanel(month: m2, byDay: byDay, onTapDay: (_) {}),
          ),
        ],
      ],
    );
  }

  /// Legenda e resumo lado a lado (respeitando o que está ligado em Personalizar).
  Widget? _extras() {
    final items = <Widget>[
      if (!privacy && look.showLegend)
        Expanded(flex: 10, child: LegendPanel(events: events)),
      if (!privacy && look.showSummary)
        Expanded(
          flex: 13,
          child: SummaryPanel(
            events: events,
            byDay: byDay,
            busyDays: byDay.length,
            quote: look.quote,
          ),
        ),
    ];
    if (items.isEmpty) return null;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: gap),
          items[i],
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) => vertical ? _portrait() : _landscape();

  Widget _landscape() {
    final extras = _extras();
    return SizedBox(
      width: 1180,
      child: Background(
        fill: background,
        child: Padding(
          padding: const EdgeInsets.all(26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  _logo(70),
                  const SizedBox(width: 18),
                  Flexible(flex: 5, child: _titles(58)),
                  const SizedBox(width: 26),
                  Container(width: 2, height: 90, color: goldSoft),
                  const SizedBox(width: 22),
                  Icon(Icons.flight, color: gold, size: 54),
                  const SizedBox(width: 14),
                  Flexible(flex: 3, child: _period(42)),
                  const Spacer(),
                  if (_phrase) ...[
                    Container(width: 2, height: 90, color: goldSoft),
                    const SizedBox(width: 18),
                    Transform.rotate(
                      angle: -.2,
                      child: Text(
                        look.tagline,
                        textAlign: TextAlign.center,
                        style: hand(30),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                ],
              ),
              const SizedBox(height: 22),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: months == 2 ? 2 : 3,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _months(),
                        if (extras != null) ...[
                          const SizedBox(height: gap),
                          extras,
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: gap),
                  Expanded(
                    flex: months == 2 ? 1 : 2,
                    child: TimelinePanel(
                      events: events,
                      photos: photos,
                      maxItems: 8,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _portrait() {
    final extras = _extras();
    return SizedBox(
      width: 1080,
      height: 1920,
      child: Background(
        fill: background,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(36, 56, 36, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _logo(84),
                  const SizedBox(width: 22),
                  Expanded(child: _titles(66)),
                ],
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Container(width: 2, height: 90, color: goldSoft),
                  const SizedBox(width: 18),
                  Icon(Icons.flight, color: gold, size: 56),
                  const SizedBox(width: 14),
                  Expanded(child: _period(46)),
                  if (_phrase)
                    Padding(
                      padding: const EdgeInsets.only(right: 20),
                      child: Transform.rotate(
                        angle: -.15,
                        child: Text(
                          look.tagline,
                          textAlign: TextAlign.center,
                          style: hand(34),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 26),
              if (months == 2)
                _months()
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 110),
                  child: _months(),
                ),
              const SizedBox(height: gap),
              // a lista mostra quantos compromissos couberem; o resto vira "+ N compromissos"
              Expanded(
                child: FirstThatFits(
                  children: [
                    for (var n = events.length.clamp(1, 8); n >= 1; n--)
                      TimelinePanel(
                        events: events,
                        photos: photos,
                        maxItems: n,
                      ),
                  ],
                ),
              ),
              if (extras != null) ...[const SizedBox(height: gap), extras],
            ],
          ),
        ),
      ),
    );
  }
}

List<String> pdfRows(List<CalEvent> items, bool privacy) => [
  for (final e in items)
    [
      e.allDay
          ? '${dateBR(e.startDay)}${e.days > 1 ? " a ${dateBR(e.lastDay)}" : ""} · Dia inteiro'
          : '${dateBR(e.start)} · ${hm(e.start)} – ${sameDay(e.start, e.end) ? "" : "${dateBR(e.end)} "}${hm(e.end)}',
      privacy ? 'Ocupado' : e.title,
      if (!privacy && e.location.trim().isNotEmpty) e.location,
    ].join('\n'),
];
