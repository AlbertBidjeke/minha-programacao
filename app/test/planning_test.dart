import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:minha_programacao/model.dart';
import 'package:minha_programacao/planning.dart';
import 'package:minha_programacao/share.dart';
import 'package:minha_programacao/preferences_ui.dart';

void main() {
  final date = DateTime(2027, 1, 1);
  final slot = DateTime(2027, 1, 1, 10);
  final event = CalEvent.fromMap({
    'eventId': 11,
    'calendarId': 3,
    'title': 'Reunião de equipe',
    'location': 'Recife',
    'begin': slot.millisecondsSinceEpoch,
    'end': DateTime(2027, 1, 1, 11).millisecondsSinceEpoch,
  });
  test('limites e exclusão da própria ocorrência', () {
    expect(overlapping([event], date, slot), isEmpty);
    expect(overlapping([event], slot, plusDays(date, 1)), [event]);
    expect(
      overlapping([event], slot, plusDays(date, 1), except: event.id),
      isEmpty,
    );
  });
  test('fim de semana inteiro e intervalo mínimo', () {
    expect(openings([event], date, 7, 2, weekends: true), [
      (DateTime(2027, 1, 2), DateTime(2027, 1, 3)),
    ]);
    expect(openings([event], date, 7, 7), isEmpty);
  });
  test('arrastar mantém duração e dia inteiro usa fim exclusivo UTC', () {
    final draft = Draft.fromEvent(event).move(DateTime(2027, 2, 2));
    expect(draft.start, DateTime(2027, 2, 2, 10));
    expect(draft.end, DateTime(2027, 2, 2, 11));
    final full = Draft(
      2,
      'Folga',
      '',
      date,
      plusDays(date, 3),
      true,
    ).move(DateTime(2027, 1, 31));
    expect(full.fields['end'], DateTime.utc(2027, 2, 3).millisecondsSinceEpoch);
  });
  test('privacidade remove dados do cartão e mantém horário', () {
    final item = privateEvent(event);
    expect(item.title, 'Ocupado');
    expect(item.location, isEmpty);
    expect(item.desc, isEmpty);
    expect(item.start, slot);
  });
  test(
    'categoria, título e favorito locais não substituem dados originais',
    () {
      customCategories['abc'] = {'name': 'Pessoal', 'icon': 1, 'color': 4};
      addTearDown(customCategories.clear);
      final style = EventStyle.fromJson(
        const EventStyle(
          category: 'abc',
          alias: 'Pausa',
          favorite: true,
          hideLocation: true,
        ).toJson(),
      );
      final item = event.styled(style);
      expect(item.type.one, 'Pessoal');
      expect(item.color, palette[4]);
      expect(item.title, 'Pausa');
      expect(item.location, '');
      expect(event.location, 'Recife');
    },
  );
  testWidgets('modelo de viagem e formulário de criação', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: EventForm(
          initial: Draft.fromEvent(event),
          editing: false,
          calendars: const [
            {'id': 3, 'account': 'pessoal', 'name': 'Agenda'},
          ],
          events: const [],
          except: null,
          templates: const [],
          saveTemplates: (_) async {},
        ),
      ),
    );
    await tester.tap(find.text('Viagem'));
    await tester.pumpAndSettle();
    expect(find.text('Último dia'), findsOneWidget);
    expect(find.text('02/01/2027'), findsOneWidget);
  });
  testWidgets('esconder um bloco mantém as outras escolhas', (tester) async {
    List<String>? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await organize(ctx, initialOrder);
              },
              child: const Text('Editar'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Editar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Semana'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aplicar ao início'));
    await tester.pumpAndSettle();
    expect(result, initialOrder.where((e) => e != 'week').toList());
  });
}
