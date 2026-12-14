import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:minha_programacao/overview.dart';

import 'regression_test.dart' as f;

Map calendar(int id, String name) => {
  'id': id,
  'name': name,
  'account': 'Conta $id',
  'visible': true,
  'google': true,
  'writable': id == 1,
  'color': 0,
};

Future<void> touch(WidgetTester t, String label) async {
  final item = find.text(label);
  if (item.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      item,
      180,
      scrollable: find.byType(Scrollable).last,
    );
  }
  await t.ensureVisible(item);
  await t.pumpAndSettle();
  await t.tap(item);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('Tutorial aberto com uma agenda e releitura após compartilhar', (
    t,
  ) async {
    final list = [calendar(1, 'Rafa')];
    await f.start(t, calendarList: list, width: 320, h: 650);
    await touch(t, 'Rotina');
    await touch(t, 'Agenda a dois');
    expect(find.text('Compartilhar pelo computador'), findsOneWidget);
    expect(find.text('Conferir neste celular'), findsOneWidget);
    expect(find.byType(DayOptions), findsNothing);
    list.add(calendar(2, 'Bia'));
    await touch(t, 'Atualizar agendas');
    await touch(t, 'Rafa');
    await touch(t, 'Bia');
    await t.scrollUntilVisible(
      find.text('Adicionar Nosso tempo'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Adicionar Nosso tempo'), findsOneWidget);
    expect(f.calls.where((c) => c.method == 'saveEvent'), isEmpty);
  });
  testWidgets(
    'O casal escolhe as duas agendas sem incluir feriados por padrão',
    (t) async {
      await f.start(
        t,
        h: 1700,
        calendarList: [
          calendar(1, 'Ana'),
          calendar(2, 'Feriados'),
          calendar(3, 'Pat'),
        ],
      );
      await touch(t, 'Rotina');
      await touch(t, 'Agenda a dois');
      expect(find.text('0 de 2 selecionadas'), findsOneWidget);
      expect(find.text('Compartilhar pelo computador'), findsNothing);
      await touch(t, 'Como integrar as agendas');
      expect(find.text('Aceitar e sincronizar'), findsOneWidget);
      await touch(t, 'Como integrar as agendas');
      await touch(t, 'Ana');
      expect(find.byType(DayOptions), findsNothing);
      await touch(t, 'Pat');
      expect(find.byType(DayOptions), findsWidgets);
      expect(find.text('Adicionar Nosso tempo'), findsOneWidget);
      expect(
        t
            .widget<CheckboxListTile>(
              find.widgetWithText(CheckboxListTile, 'Feriados'),
            )
            .onChanged,
        isNull,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      await touch(t, 'Agenda a dois');
      expect(find.text('2 de 2 selecionadas'), findsOneWidget);
      await touch(t, 'Pat');
      expect(find.byType(DayOptions), findsNothing);
      expect(f.calls.where((c) => c.method == 'saveEvent'), isEmpty);
    },
  );
}
