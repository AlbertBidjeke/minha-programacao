import 'package:material_ui/material_ui.dart';

import 'look.dart';
import "model.dart";
import 'planning.dart';
import 'widgets.dart';

class RoutineActions extends StatelessWidget {
  final VoidCallback studio, quick, trips;
  const RoutineActions({
    super.key,
    required this.studio,
    required this.quick,
    required this.trips,
  });
  @override
  Widget build(BuildContext context) {
    Widget button(
      IconData icon,
      String text,
      VoidCallback action,
      bool primary,
    ) {
      final color = primary ? onAccent : fg;
      return Material(
        color: primary ? gold : panelColor,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: action,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: primary ? color : gold, size: 22),
                const SizedBox(height: 6),
                Text(
                  text,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: button(
                Icons.dashboard_customize_outlined,
                'Minha rotina',
                studio,
                true,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: button(Icons.edit_note, 'Criar por texto', quick, false),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 1,
              child: button(Icons.luggage_outlined, 'Viagens', trips, false),
            ),
          ],
        ),
      ),
    );
  }
}

class DayOptions extends StatelessWidget {
  final DateTime day;
  final List<DateTime> slots;
  final int minutes, busy, limit;
  final ValueChanged<DateTime> choose;
  const DayOptions({
    super.key,
    required this.day,
    required this.slots,
    required this.minutes,
    required this.busy,
    required this.limit,
    required this.choose,
  });
  @override
  Widget build(BuildContext context) {
    final heavy = busy >= limit;
    final accent = heavy
        ? (th.dark ? const Color(0xffffad85) : const Color(0xffa23811))
        : gold;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Panel(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: 12),
          shape: const Border(),
          collapsedShape: const Border(),
          leading: Container(
            width: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: FittedBox(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(dsem[day.weekday - 1], style: TextStyle(color: accent)),
                  Text(
                    pad(day.day),
                    style: TextStyle(
                      color: fg,
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          title: Text(
            slots.isEmpty
                ? 'Sem horário livre'
                : 'A partir de ${hm(slots.first)}',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${busy ~/ 60}h${pad(busy % 60)} ocupadas${heavy ? " · Sobrecarga" : ""}',
                style: TextStyle(fontSize: 13, color: heavy ? accent : fgSoft),
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: (busy / limit).clamp(0, 1),
                color: accent,
                backgroundColor: fg.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(3),
              ),
            ],
          ),
          children: [
            if (slots.isEmpty)
              const Text(
                'Tente reduzir a duração ou ajustar a margem em Regras.',
              )
            else ...[
              Text(
                'Escolha o início · $minutes min',
                style: TextStyle(color: fgSoft),
              ),
              Wrap(
                spacing: 6,
                children: [
                  for (final t in slots)
                    ActionChip(label: Text(hm(t)), onPressed: () => choose(t)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
