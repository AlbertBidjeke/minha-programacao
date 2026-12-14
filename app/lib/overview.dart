import 'package:material_ui/material_ui.dart';

import 'look.dart';
import "model.dart";
import 'planning.dart';
import 'widgets.dart';

class RoutineActions extends StatelessWidget {
  final VoidCallback studio, create;
  const RoutineActions({super.key, required this.studio, required this.create});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: LayoutBuilder(
      builder: (c, box) {
        final narrow = box.maxWidth < MediaQuery.textScalerOf(c).scale(320);
        final actions = [
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: gold,
              foregroundColor: onAccent,
              minimumSize: const Size(0, 48),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            onPressed: create,
            icon: const Icon(Icons.add),
            label: const Text('Novo evento'),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: fg,
              minimumSize: const Size(0, 48),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            onPressed: studio,
            icon: const Icon(Icons.calendar_view_week_outlined),
            label: const Text('Minha rotina'),
          ),
        ];
        if (narrow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [actions.first, const SizedBox(height: 8), actions.last],
          );
        }
        return Row(
          children: [
            Expanded(child: actions.first),
            const SizedBox(width: 10),
            Expanded(child: actions.last),
          ],
        );
      },
    ),
  );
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

/// This shortcut stays above the optional home sections, including in saved profiles.
class HomeMuseBar extends StatelessWidget {
  final VoidCallback open;
  final VoidCallback? refresh;
  final DateTime? lastRead;
  const HomeMuseBar({
    super.key,
    required this.open,
    required this.refresh,
    required this.lastRead,
  });

  @override
  Widget build(BuildContext context) {
    final time = lastRead;
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: gold.withValues(alpha: .16),
                  foregroundColor: th.dark ? gold : fg,
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                icon: const Icon(Icons.auto_awesome, size: 20),
                label: const Text('Abrir o Muse'),
                onPressed: open,
              ),
            ),
          ),
          if (refresh != null) ...[
            if (time != null &&
                sameDay(time, today()) &&
                MediaQuery.textScalerOf(context).scale(14) <= 17 &&
                MediaQuery.sizeOf(context).width >= 350)
              Text(
                'Lida às ${hm(time)}',
                semanticsLabel: 'Agenda lida às ${hm(time)}',
                style: TextStyle(fontSize: 13, color: fgSoft),
              ),
            IconButton(
              tooltip: 'Atualizar agenda',
              onPressed: refresh,
              icon: Icon(Icons.refresh, color: fgSoft),
            ),
          ],
        ],
      ),
    );
  }
}
