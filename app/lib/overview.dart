import 'package:material_ui/material_ui.dart';

import 'look.dart';
import 'design.dart';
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
  final bool listening;
  const HomeMuseBar({
    super.key,
    required this.open,
    required this.speak,
    required this.listening,
  });
  @override
  Widget build(BuildContext context) {
    final launch = TextButton(
      onPressed: open,
      style: TextButton.styleFrom(
        backgroundColor: AppColors.soft,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        shape: AppRadius.shape,
        minimumSize: const Size(0, 48),
      ),
      child: const Text('Abrir Muse', textAlign: TextAlign.center),
    );
    final voice = Tooltip(
      message: 'Criar por voz',
      child: FilledButton.icon(
        onPressed: listening ? null : speak,
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          shape: AppRadius.shape,
          minimumSize: const Size(0, 48),
        ),
        icon: listening
            ? const _VoiceWave()
            : const Icon(Icons.mic_none_rounded, size: 20),
        label: Text(
          listening ? 'Ouvindo…' : 'Falar com o Muse',
          textAlign: TextAlign.center,
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child:
          MediaQuery.textScalerOf(context).scale(16) > 19 ||
              MediaQuery.sizeOf(context).width < 310
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [voice, const SizedBox(height: 6), launch],
            )
          : Row(
              children: [
                Expanded(flex: 2, child: voice),
                const SizedBox(width: 8),
                Expanded(child: launch),
              ],
            ),
    );
  }
}

class _VoiceWave extends StatefulWidget {
  const _VoiceWave();
  @override
  State<_VoiceWave> createState() => _VoiceWaveState();
}

class _VoiceWaveState extends State<_VoiceWave>
    with SingleTickerProviderStateMixin {
  late final pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      pulse.stop();
    } else {
      pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: pulse,
    builder: (_, _) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 0; i < 5; i++)
          Container(
            width: 2,
            height:
                5 +
                (i.isEven ? pulse.value : 1 - pulse.value) * (i == 2 ? 16 : 10),
            margin: const EdgeInsets.symmetric(horizontal: 1),
            color: gold,
          ),
      ],
    ),
  );
}
