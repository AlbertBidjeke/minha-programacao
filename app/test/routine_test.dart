import 'package:minha_programacao/main.dart';

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:minha_programacao/model.dart';
import 'package:minha_programacao/routine.dart';
import 'package:minha_programacao/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'regression_test.dart' as fixture;

void main() {
  final now = DateTime(2026, 12, 31, 14);
  final day = DateTime(2027, 1, 1);
  CalEvent event(
    int hour,
    int minutes, {
    int date = 1,
    String title = 'Reunião',
  }) {
    final start = DateTime(2027, 1, date, hour);
    return CalEvent.fromMap(
      fixture.ev(
        start,
        end: start.add(Duration(minutes: minutes)),
        title: title,
      ),
    );
  }

  test('texto com duração e local na virada do ano', () {
    final d = parseAppointment(
      'Consulta amanhã às 14h por 45 min em Recife',
      7,
      now,
    )!;
    expect(d.start, DateTime(2027, 1, 1, 14));
    expect(d.end, DateTime(2027, 1, 1, 14, 45));
    expect(d.location, 'Recife');
    expect(d.calendar, 7);
    expect(
      parseAppointment('Voo 03/01 06:20 por 2h', 1, now)!.end,
      DateTime(2027, 1, 3, 8, 20),
    );
  });
  test('texto inválido não vira compromisso', () {
    for (final text in [
      'A 31/02 14h',
      'A hoje 25h',
      'A hoje 12:80',
      'Hoje 10h',
      'B hoje 12h por 0 min',
    ]) {
      expect(parseAppointment(text, 1, now), isNull);
    }
  });
  test('sobrecarga não soma sobreposições duas vezes', () {
    expect(
      occupiedMinutes([event(11, 120), event(10, 100), event(23, 120)], day),
      240,
    );
  });
  test('margem vale antes e depois do evento', () {
    expect(
      freeSlot([event(10, 60)], day, now, 9, 13, 60, 15),
      DateTime(2027, 1, 1, 11, 15),
    );
    expect(freeSlot([event(10, 60)], day, now, 9, 12, 60, 15), isNull);
    expect(
      freeSlot([], day, DateTime(2027, 1, 1, 9, 5), 9, 12, 60, 0),
      DateTime(2027, 1, 1, 9, 15),
    );
  });
  test('despesas usam centavos exatos', () {
    expect(cents('12,5'), 1250);
    expect(cents('1.09'), 109);
    expect(money(109), 'R\$ 1,09');
    for (final v in ['1,999', '-20', 'NaN', '']) {
      expect(cents(v), isNull);
    }
  });
  test('agrupar viagens respeita dias seguidos e intervalos', () {
    final t = itineraries([
      event(8, 60, date: 4, title: 'Voo'),
      event(8, 60, title: 'Auditoria'),
      event(9, 80, date: 2, title: 'Viagem'),
      event(9, 30, date: 3),
    ]);
    expect(t.map((g) => g.length), [2, 1]);
  });
  Future<void> tap(WidgetTester t, String label) async {
    final item = find.text(label).first;
    if (find.text(label).evaluate().isEmpty) {
      await t.scrollUntilVisible(
        find.text(label),
        240,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await t.ensureVisible(item);
    await t.pumpAndSettle();
    await t.tap(item);
    await t.pumpAndSettle();
  }

  testWidgets('Início e Agenda sem ajustes ou atalhos duplicados', (t) async {
    await fixture.start(t, h: 1700, width: 330);
    for (final tab in ['Hoje', 'Calendário']) {
      if (tab != 'Hoje') await tap(t, tab);
      expect(
        tab == 'Hoje'
            ? find.byTooltip('Novo evento')
            : find.text('Novo evento'),
        findsOneWidget,
      );
      expect(find.text('Minha rotina'), findsNothing);
      expect(
        find.text('Abrir o Muse'),
        tab == 'Hoje' ? findsOneWidget : findsNothing,
      );
      for (final label in [
        'Editar início',
        'Criar por voz',

        'Completa',
        'Perfis',
        'Arrastar para remarcar',
      ]) {
        expect(find.text(label), findsNothing);
      }
    }
    await tap(t, 'Rotina');
    expect(find.text('Criar por voz'), findsNothing);
    expect(find.text('Editar em lote'), findsNothing);
    expect(find.text('Histórico e lixeira'), findsNothing);
    await tap(t, 'Mais opções');
    expect(find.text('Criar por voz'), findsOneWidget);
    expect(find.text('Perfis'), findsNothing);
  });
  testWidgets('Muse abre no primeiro toque mesmo com atalhos ocultos', (
    t,
  ) async {
    await fixture.start(t, width: 320, h: 568, homeOrder: ['week']);
    expect(find.text('Minha rotina'), findsNothing);
    final muse = find.text('Abrir o Muse').hitTestable();
    expect(muse, findsOneWidget);
    await t.tap(muse);
    await t.pumpAndSettle();
    expect(
      fixture.calls.where((c) => c.method == 'openMuse').single.arguments,
      isNull,
    );
    expect(fixture.calls.where((c) => c.method == 'saveEvent'), isEmpty);
  });
  testWidgets('o compromisso único de hoje aparece apenas uma vez', (t) async {
    final end = DateTime(
      fixture.now.year,
      fixture.now.month,
      fixture.now.day + 1,
    );
    await fixture.start(
      t,
      h: 1500,
      events: [
        fixture.ev(
          fixture.now.subtract(const Duration(minutes: 2)),
          end: end,
          title: 'Acompanhamento',
        ),
      ],
    );
    expect(find.text('Acompanhamento'), findsOneWidget);
    expect(find.byType(DailyEntry), findsOneWidget);
  });
  testWidgets('Ajustes mantém opções avançadas fechadas até o toque', (
    t,
  ) async {
    await fixture.start(t, h: 1200);
    await t.tap(find.byTooltip('Ajustes'));
    await t.pumpAndSettle();
    expect(find.text('Avisos inteligentes'), findsNothing);
    expect(find.text('Eventos por lista no Início'), findsNothing);
    await tap(t, 'Personalização');
    expect(find.text('Salvar perfil atual'), findsNothing);
    expect(find.text('Arrastar para remarcar'), findsNothing);
    await tap(t, 'Aparência');
    expect(find.text('Frase do topo'), findsNothing);
    await tap(t, 'Textos');
    expect(find.text('Frase do topo'), findsOneWidget);
  });
  testWidgets('criação por voz exige revisão sem escrita automática', (
    t,
  ) async {
    await fixture.start(t, speech: 'Dentista amanhã às 11h');
    await tap(t, 'Rotina');
    await tap(t, 'Mais opções');
    await tap(t, 'Criar por voz');
    await tap(t, 'Revisar na agenda');
    expect(find.text('Dentista'), findsOneWidget);
    expect(fixture.calls.where((c) => c.method == 'saveEvent'), isEmpty);
  });
  testWidgets('perfil preserva gestos e muda visual da agenda', (t) async {
    await fixture.start(t, h: 1800);
    await t.tap(find.byTooltip('Ajustes'));
    await t.pumpAndSettle();
    await tap(t, 'Personalização');
    await tap(t, 'Visualização e gestos');
    await tap(t, 'Lista');
    await tap(t, 'Arrastar para remarcar');
    await tap(t, 'Perfis');
    await tap(t, 'Salvar perfil atual');
    await t.enterText(find.byType(TextField), 'Casa');
    await tap(t, 'Continuar');
    final p = await SharedPreferences.getInstance();
    final data = jsonDecode(p.getString('studio')!);
    expect(data['profiles'].first['drag'], false);
    expect(data['profiles'].first['view'], 'Lista');
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, 'Calendário');
    expect(find.byType(MonthPanel), findsNothing);
  });
  for (final page in [
    'Planejar semana',
    'Agenda a dois',
    'Minhas viagens',
    'Editar em lote',
    'Histórico e lixeira',
  ]) {
    testWidgets('Minha rotina • $page', (t) async {
      await fixture.start(
        t,
        width: 320,
        h: 1200,
        events: [fixture.ev(fixture.now, title: 'Viagem teste')],
      );
      await tap(t, 'Rotina');
      if (page == 'Planejar semana' ||
          page == 'Editar em lote' ||
          page == 'Histórico e lixeira') {
        await tap(t, 'Mais opções');
      }
      await tap(
        t,
        {'Agenda a dois': 'A dois', 'Minhas viagens': 'Viagens'}[page] ?? page,
      );
      expect(find.text(page), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
  testWidgets('tarefas persistem sem tocar na agenda', (t) async {
    await fixture.start(t, events: [fixture.ev(fixture.now)]);
    await t.tap(find.byType(DailyEntry));
    await t.pumpAndSettle();
    await tap(t, 'Tarefas, anexos e despesas');
    await tap(t, 'Adicionar tarefa');
    await t.enterText(find.byType(TextField), 'Passagem');
    await tap(t, 'Continuar');
    await tap(t, 'Passagem');
    expect(find.text('Tarefas · 1/1'), findsOneWidget);
    expect(fixture.calls.where((c) => c.method == 'saveEvent'), isEmpty);
  });
  for (final confirm in [true, false]) {
    testWidgets('remarcação em lote confirma antes de escrever • $confirm', (
      t,
    ) async {
      final base = DateTime(fixture.now.year, fixture.now.month, 7, 9);
      await fixture.start(
        t,
        h: 1800,
        events: [
          fixture.ev(base, title: 'Visita A'),
          fixture.ev(
            base.add(const Duration(hours: 3)),
            id: 2,
            title: 'Visita B',
          ),
        ],
      );
      await tap(t, 'Rotina');
      await tap(t, 'Mais opções');
      await tap(t, 'Editar em lote');
      await tap(t, 'Visita A');
      await tap(t, 'Visita B');
      await tap(t, '+1 d');
      expect(
        fixture.calls.where((c) => c.method == 'writePermission'),
        isEmpty,
      );
      await tap(t, confirm ? 'Confirmar datas' : 'Cancelar');
      final calls = fixture.calls.where((c) => c.method == 'shiftEvents');
      if (!confirm) {
        expect(calls, isEmpty);
        return;
      }
      final rows = calls.single.arguments['rows'] as List;
      expect(rows.length, 2);
      expect(rows.first['originalBegin'], base.millisecondsSinceEpoch);
      expect(DateTime.fromMillisecondsSinceEpoch(rows.first['begin']).day, 8);
    });
  }
}
