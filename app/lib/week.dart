import 'package:material_ui/material_ui.dart';

import 'design.dart';
import 'look.dart';
import 'model.dart';

class DaySelector extends StatelessWidget {
  final DateTime anchor;
  final int selected;
  final List<CalEvent> events;
  final ValueChanged<int> onSelect;
  const DaySelector({
    super.key,
    required this.anchor,
    required this.selected,
    required this.events,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context);
    // Measure actual glyphs, including fallback fonts and accessibility scaling.
    final ruler = TextPainter(
      textDirection: TextDirection.ltr,
      textScaler: scale,
    );
    double width(String text, TextStyle style) {
      ruler.text = TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(style),
      );
      ruler.layout();
      return ruler.width;
    }

    final minWidth =
        [
          for (final label in dsem)
            width(
              label,
              const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          width('00', AppTypography.title),
          width('28', AppTypography.title),
        ].reduce((a, b) => a > b ? a : b) +
        2;
    ruler.dispose();
    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth / 7 >= minWidth
            ? 7
            : c.maxWidth / 4 >= minWidth
            ? 4
            : 3;
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Wrap(
            runSpacing: 4,
            children: [
              for (int i = 0; i < 7; i++)
                Builder(
                  builder: (context) {
                    final d = DateTime(
                      anchor.year,
                      anchor.month,
                      anchor.day + i,
                    );
                    final count = events.where((e) => e.covers(d)).length;
                    final active = selected == i;
                    final color = active ? th.onAccent : th.fg;
                    return SizedBox(
                      width: c.maxWidth / cols,
                      child: Semantics(
                        selected: active,
                        button: true,
                        excludeSemantics: true,
                        onTap: () => onSelect(i),
                        label:
                            '${d.day} de ${meses[d.month - 1]}, ${dsem[d.weekday - 1]}, ${count == 1 ? "1 compromisso" : "$count compromissos"}',
                        child: AnimatedContainer(
                          duration: motionTime(context, 160),
                          decoration: BoxDecoration(
                            color: active ? th.accent : Colors.transparent,
                            borderRadius: BorderRadius.circular(
                              AppRadius.control,
                            ),
                          ),
                          child: Material(
                            type: MaterialType.transparency,
                            child: InkWell(
                              onTap: () => onSelect(i),
                              borderRadius: BorderRadius.circular(
                                AppRadius.control,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 7,
                                ),
                                child: Column(
                                  children: [
                                    Text(
                                      dsem[d.weekday - 1],
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: active
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                        color: active ? color : th.fgSoft,
                                      ),
                                    ),
                                    Text(
                                      '${d.day}',
                                      style: AppTypography.title.copyWith(
                                        color: color,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Container(
                                      width: 5,
                                      height: 5,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: count == 0
                                            ? Colors.transparent
                                            : active
                                            ? color
                                            : th.accent,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}
