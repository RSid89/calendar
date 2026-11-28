import 'package:calendar_core/calendar_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ops apply and survive a JSON round trip', () {
    final d = CalendarData();
    final e = CalendarEvent(
        id: 'a',
        date: DateTime(2026, 12, 3),
        title: 'Recital',
        start: const TimeOfDayMinutes.hm(18, 30),
        repeat: Repeat.weekly);
    for (final op in [
      Ops.addEvent(e),
      Ops.addEvent(e), // replayed: no duplicate
      Ops.addNote(const NoteItem(id: 'n', text: 'Milk')),
      Ops.addNote(const NoteItem(id: 'n', text: 'Milk')),
      Ops.setNoteDone('n', true),
      Ops.addNote(const NoteItem(id: 'm', text: 'Eggs')),
    ]) {
      applyOp(d, op);
    }
    expect(applyOp(d, Ops.setPlace('Guelph, ON')), isTrue);
    final back = CalendarData.fromJson(d.toJson());
    expect(back.events.single.label, '6:30pm Recital');
    expect(back.events.single.occursOn(DateTime(2026, 12, 10)), isTrue);
    expect(back.notes.map((n) => '${n.text}:${n.done}'), ['Milk:true', 'Eggs:false']);
    expect(back.place, 'Guelph, ON');
    applyOp(back, Ops.clearDoneNotes());
    expect(back.notes.map((n) => n.text), ['Eggs']);
  });

  test('event labels', () {
    CalendarEvent ev(TimeOfDayMinutes? s, TimeOfDayMinutes? e) =>
        CalendarEvent(id: 'x', date: DateTime(2026), title: 'Soccer', start: s, end: e);
    expect(ev(null, null).label, 'Soccer');
    expect(ev(const TimeOfDayMinutes.hm(9, 0), null).label, '9am Soccer');
    expect(ev(const TimeOfDayMinutes.hm(17, 50), const TimeOfDayMinutes.hm(18, 35)).label,
        '5:50–6:35pm Soccer');
    expect(ev(const TimeOfDayMinutes.hm(11, 0), const TimeOfDayMinutes.hm(13, 0)).label,
        '11am–1pm Soccer');
  });

  test('picks the town in the requested province', () {
    final (town, region) = splitPlace('London, ON');
    expect((town, region), ('London', 'Ontario'));
    final p = choosePlace({
      'results': [
        {'name': 'London', 'admin1': 'England', 'country': 'United Kingdom', 'country_code': 'GB', 'latitude': 51.5, 'longitude': -0.12},
        {'name': 'London', 'admin1': 'Ontario', 'country': 'Canada', 'country_code': 'CA', 'latitude': 42.98, 'longitude': -81.23},
      ]
    }, region)!;
    expect(p.label, 'London, Ontario, Canada');
    expect(p.latitude, 42.98);
    expect(choosePlace({'results': []}, null), isNull);
  });

  test('reads an Open-Meteo forecast', () {
    final f = parseForecast({
      'current': {'temperature_2m': -1.6, 'weather_code': 71},
      'daily': {
        'time': ['2026-11-28', '2026-11-29'],
        'weather_code': [3, 0],
        'temperature_2m_max': [2.4, 4.6],
        'temperature_2m_min': [-4.2, null],
      }
    });
    expect(f.current!.temp, -2);
    expect(f.current!.sky, Sky.snow);
    final d = f.days[DateTime(2026, 11, 28)]!;
    expect((d.high, d.low, d.sky), (2, -4, Sky.cloudy));
    expect(f.days.containsKey(DateTime(2026, 11, 29)), isFalse); // missing low
  });
}
