import 'package:material_ui/material_ui.dart';

import 'look.dart';
import "model.dart";
import 'planning.dart';
import 'widgets.dart';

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

class HomeMuseBar extends StatelessWidget {
  final VoidCallback open, speak;
  const HomeMuseBar({super.key, required this.open, required this.speak});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: Color.alphaBlend(gold.withValues(alpha: .12), th.panelSolid),
      borderRadius: BorderRadius.circular(28),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final large =
                MediaQuery.textScalerOf(context).scale(16) > 19 ||
                constraints.maxWidth < 274;
            final launch = TextButton.icon(
              onPressed: open,
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 48),
                foregroundColor: fg,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              ),
              icon: const Icon(Icons.auto_awesome, size: 21),
              label: const Text(
                'Abrir o Muse',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            );
            final voice = Tooltip(
              message: 'Criar por voz',
              child: FilledButton.icon(
                onPressed: speak,
                style: FilledButton.styleFrom(
                  backgroundColor: gold,
                  foregroundColor: onAccent,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 8,
                  ),
                  minimumSize: const Size(0, 48),
                ),
                icon: const Icon(Icons.mic_rounded, size: 22),
                label: const Text(
                  'Falar',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
            );
            if (large) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [launch, voice],
              );
            }
            return Row(
              children: [
                Expanded(flex: 3, child: launch),
                Expanded(flex: 2, child: voice),
              ],
            );
          },
        ),
      ),
    ),
  );
}
