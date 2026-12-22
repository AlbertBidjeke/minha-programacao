import 'package:flutter_test/flutter_test.dart';
import 'package:minha_programacao/model.dart';

// Meu / Dela / A dois: um compromisso nas duas agendas vira "a dois" e aparece uma vez.
void main() {
  CalEvent ev(int cal, int id, String title, int h) => CalEvent.fromMap({
        'eventId': id, 'calendarId': cal, 'title': title, 'location': '', 'desc': '',
        'begin': DateTime(2026, 12, 22, h).millisecondsSinceEpoch,
        'end': DateTime(2026, 12, 22, h + 1).millisecondsSinceEpoch,
        'allDay': false, 'eventColor': null, 'calendarColor': 0xFF1565D8,
      });
  test('separa meu, dela e a dois', () {
    final list = markOwners([
      ev(1, 10, 'Academia', 7),
      ev(2, 20, 'Aula', 9),
      ev(1, 11, 'Jantar', 20),
      ev(2, 21, 'jantar ', 20),
      ev(3, 30, 'Feriado', 0),
    ], 1, 2);
    expect(list.map((e) => (e.eventId, e.owner)).toList(), [
      (10, 'me'), (20, 'her'), (11, 'both'), (30, null),
    ]);
  });
  test('mesmo título em outro horário não é a dois', () {
    final list = markOwners([ev(1, 1, 'Café', 8), ev(2, 2, 'Café', 9)], 1, 2);
    expect(list.map((e) => e.owner).toList(), ['me', 'her']);
  });
  test('rótulos', () {
    expect([ownerLabel('me'), ownerLabel('her'), ownerLabel('both'), ownerLabel(null)], ['Meu', 'Dela', 'A dois', null]);
  });
}
