import 'package:flutter_test/flutter_test.dart';
import 'package:minha_programacao/model.dart';

// O filtro "Esconder o que já passou" usa activeAtOrAfter: some o que terminou, fica o que está acontecendo ou vem depois.
void main() {
  CalEvent ev(DateTime a, DateTime b, {bool allDay = false}) => CalEvent.fromMap({
        'eventId': a.millisecondsSinceEpoch, 'calendarId': 1, 'title': 'x', 'location': '', 'desc': '',
        'begin': allDay ? DateTime.utc(a.year, a.month, a.day).millisecondsSinceEpoch : a.millisecondsSinceEpoch,
        'end': allDay ? DateTime.utc(b.year, b.month, b.day).millisecondsSinceEpoch : b.millisecondsSinceEpoch,
        'allDay': allDay, 'eventColor': null, 'calendarColor': 0xFF1565D8,
      });
  final now = DateTime(2026, 12, 20, 15);
  test('compromisso de horário que já acabou some', () {
    expect(ev(DateTime(2026, 12, 20, 9), DateTime(2026, 12, 20, 10)).activeAtOrAfter(now), isFalse);
  });
  test('compromisso acontecendo agora continua', () {
    expect(ev(DateTime(2026, 12, 20, 14), DateTime(2026, 12, 20, 16)).activeAtOrAfter(now), isTrue);
  });
  test('dia inteiro de hoje continua; de ontem some', () {
    expect(ev(DateTime(2026, 12, 20), DateTime(2026, 12, 21), allDay: true).activeAtOrAfter(now), isTrue);
    expect(ev(DateTime(2026, 12, 19), DateTime(2026, 12, 20), allDay: true).activeAtOrAfter(now), isFalse);
  });
}
