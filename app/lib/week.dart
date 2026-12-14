import 'package:material_ui/material_ui.dart';

import 'model.dart';
import 'widgets.dart';

class WeekView extends StatelessWidget {
  final DateTime anchor;
  final int selected;
  final String heading;
  final List<CalEvent> events;
  final ValueChanged<int> onSelect;

  const WeekView({
    super.key,
    this.heading = 'Próximos 7 dias',
    required this.anchor,
    required this.selected,
    required this.events,
    required this.onSelect,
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(heading, style: serif(21))),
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
      ],
    );
  }
}
