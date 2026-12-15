import 'package:flutter_test/flutter_test.dart';
import 'package:minha_programacao/model.dart';
import 'package:minha_programacao/planning.dart';
import 'package:minha_programacao/day_timeline.dart';
import 'package:minha_programacao/widgets.dart';

import 'regression_test.dart' as f;

Future<void> tap(WidgetTester t, String label) async {
  final item = find.text(label).first;
  await t.ensureVisible(item);
  await t.pumpAndSettle();
  await t.tap(item);
  await t.pumpAndSettle();
}

void main() {
  final now = today();
  final nextMonth = DateTime(now.year, now.month + 1);
  Future<void> next(WidgetTester t) async {
    await tap(t, 'Calendário');
    await tap(t, 'Mês');
    await t.tap(find.bySemanticsLabel('Próximo mês'));
    await t.pumpAndSettle();
  }

  testWidgets(
    'Dia vazio não abre formulário, seleção sobrevive a mudanças de modo',
    (t) async {
      await f.start(t, width: 320, h: 1100);
      await next(t);
      await tap(t, '12');
      expect(find.byType(EventForm), findsNothing);
      expect(find.text('Nenhum compromisso neste dia.'), findsOneWidget);
      final day = plusDays(nextMonth, 11);
      await tap(t, 'Semana');
      expect(t.widget<DayTimeline>(find.byType(DayTimeline)).day, day);
      await tap(t, 'Mês');
      expect(t.widget<MonthPanel>(find.byType(MonthPanel)).selected, day);
      await tap(t, 'Novo evento');
      expect(
        dayOnly(t.widget<EventForm>(find.byType(EventForm)).initial.start),
        day,
      );
      expect(f.calls.where((c) => c.method == 'saveEvent'), isEmpty);
    },
  );
  testWidgets(
    'Horário sugerido respeita ocupação, margem e duração escolhida',
    (t) async {
      final blocked = nextMonth.add(const Duration(hours: 9));
      await f.start(t, width: 390, events: [f.ev(blocked)]);
      await next(t);
      await tap(t, 'Horários livres');
      await tap(t, '1h 30 min');
      await tap(t, 'Ver todos');
      expect(find.text('10:15').hitTestable(), findsWidgets);
      await tap(t, '10:15');
      final draft = t.widget<EventForm>(find.byType(EventForm)).initial;
      expect(draft.start, blocked.add(const Duration(minutes: 75)));
      expect(draft.end.difference(draft.start).inMinutes, 90);
      expect(f.calls.where((c) => c.method == 'saveEvent'), isEmpty);
    },
  );
  testWidgets('Uma semana cheia não oferece horários falsos', (t) async {
    await f.start(
      t,
      width: 390,
      events: [f.ev(nextMonth, end: plusDays(nextMonth, 7))],
    );
    await next(t);
    await tap(t, 'Horários livres');
    expect(
      find.textContaining('Nenhum horário livre nesse período'),
      findsOneWidget,
    );
  });
  testWidgets('Dia com sobreposição exibe os dois eventos e a rota', (t) async {
    final a = nextMonth.add(const Duration(hours: 10));
    await f.start(
      t,
      width: 320,
      h: 1300,
      events: [
        {...f.ev(a, title: 'Consulta'), 'location': 'Clínica'},
        f.ev(a, id: 2, title: 'Reunião'),
      ],
    );
    await next(t);
    expect(find.text('Horários sobrepostos'), findsNWidgets(2));
    expect(find.byTooltip('Ver rota'), findsOneWidget);
    await tap(t, 'Ver dia');
    expect(t.widget<DayTimeline>(find.byType(DayTimeline)).day, nextMonth);
  });
  testWidgets('Semana que atravessa o mês ignora dia totalmente ocupado', (
    t,
  ) async {
    final last = DateTime(nextMonth.year, nextMonth.month + 1, 0);
    await f.start(t, width: 390, events: [f.ev(last, end: plusDays(last, 1))]);
    await next(t);
    await tap(t, '${last.day}');
    await tap(t, 'Horários livres');
    await tap(t, '09:00');
    expect(
      dayOnly(t.widget<EventForm>(find.byType(EventForm)).initial.start),
      plusDays(last, 1),
    );
  });
}
