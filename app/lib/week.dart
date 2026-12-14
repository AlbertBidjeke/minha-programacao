import 'package:material_ui/material_ui.dart';

import 'model.dart';
import 'widgets.dart';

class WeekView extends StatelessWidget {
  final DateTime anchor;
  final int selected;
  final String? featuredId;
  final List<CalEvent> events;
  final ValueChanged<int> onSelect;
  final ValueChanged<CalEvent> onOpen;

  const WeekView({
    super.key,
    this.featuredId,
    required this.anchor,
    required this.selected,
    required this.events,
    required this.onSelect,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final days = List.generate(
      7,
      (i) => DateTime(anchor.year, anchor.month, anchor.day + i),
    );
    final entries = [
      for (final day in days) events.where((e) => e.covers(day)).toList(),
    ];
    final day = days[selected];
    final list = entries[selected];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text('Próximos 7 dias', style: serif(24))),
            Text(
              '${pad(anchor.day)}/${pad(anchor.month)} – ${pad(days.last.day)}/${pad(days.last.month)}',
              style: TextStyle(color: fgSoft, fontSize: 13),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Semantics(
                    button: true,
                    selected: selected == i,
                    label:
                        '${days[i].day} de ${meses[days[i].month - 1]}, ${entries[i].length} compromissos',
                    child: ExcludeSemantics(
                      child: Material(
                        color: selected == i ? gold : panelColor,
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            onSelect(i);
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (context.mounted) {
                                Scrollable.ensureVisible(
                                  context,
                                  alignment: .08,
                                  duration: const Duration(milliseconds: 250),
                                  curve: Curves.easeOut,
                                );
                              }
                            });
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 10,
                              horizontal: 2,
                            ),
                            child: Column(
                              children: [
                                FittedBox(
                                  child: Text(
                                    dsem[days[i].weekday - 1],
                                    style: TextStyle(
                                      color: selected == i ? onAccent : fgSoft,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                FittedBox(
                                  child: Text(
                                    pad(days[i].day),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: selected == i ? onAccent : fg,
                                      fontSize: 18,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 7),
                                SizedBox(
                                  height: 5,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      for (final e in entries[i].take(3))
                                        Container(
                                          width: 5,
                                          height: 5,
                                          margin: const EdgeInsets.symmetric(
                                            horizontal: 1,
                                          ),
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: selected == i
                                                ? onAccent
                                                : e.color,
                                          ),
                                        ),
                                    ],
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
              ),
          ],
        ),
        if (!(selected == 0 &&
            list.length == 1 &&
            list.single.id == featuredId)) ...[
          const SizedBox(height: 20),
          Text(
            '${selected == 0 && sameDay(day, today()) ? "Hoje" : dsem[day.weekday - 1]}, ${day.day} de ${meses[day.month - 1].toLowerCase()}',
            style: serif(23),
          ),
          const SizedBox(height: 10),
          if (list.isEmpty)
            Panel(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.wb_sunny_outlined, color: gold),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Nenhum compromisso neste dia.',
                      style: TextStyle(color: fgSoft),
                    ),
                  ),
                ],
              ),
            ),
          for (final e in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: panelColor,
                borderRadius: BorderRadius.circular(16),
                child: ListTile(
                  onTap: () => onOpen(e),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  leading: CircleAvatar(
                    backgroundColor: e.color,
                    foregroundColor: textOn(e.color),
                    child: Icon(e.type.icon, size: 20),
                  ),
                  title: Text(
                    e.title,
                    style: TextStyle(fontWeight: FontWeight.w600, color: fg),
                  ),
                  subtitle: Text(
                    [
                      if (e.allDay)
                        'Dia todo'
                      else if (e.startDay.isBefore(day))
                        'Desde ${pad(e.startDay.day)}/${pad(e.startDay.month)}'
                      else
                        '${pad(e.start.hour)}:${pad(e.start.minute)}',
                      if (e.location.isNotEmpty) e.location,
                    ].join(' · '),
                    style: TextStyle(color: fgSoft),
                  ),
                  trailing: Icon(Icons.chevron_right, color: gold),
                ),
              ),
            ),
        ],
      ],
    );
  }
}
