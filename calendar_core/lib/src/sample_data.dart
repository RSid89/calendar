/// Made-up data used for previews until real data is connected.
library;

import 'dart:math' as math;

import 'models.dart';

List<CalendarEvent> sampleEvents(DateTime month) {
  final y = month.year, m = month.month;
  DateTime firstWeekday(int weekday) {
    var d = DateTime(y, m, 1);
    while (d.weekday != weekday) {
      d = DateTime(y, m, d.day + 1);
    }
    return d;
  }

  var n = 0;
  CalendarEvent ev(int day, String title,
          {TimeOfDayMinutes? start, TimeOfDayMinutes? end}) =>
      CalendarEvent(
          id: 's${n++}',
          date: DateTime(y, m, day),
          title: title,
          start: start,
          end: end);

  return [
    CalendarEvent(
        id: 'swim',
        date: firstWeekday(DateTime.sunday),
        title: 'Swimming',
        start: const TimeOfDayMinutes.hm(10, 30),
        end: const TimeOfDayMinutes.hm(11, 30),
        repeat: Repeat.weekly),
    CalendarEvent(
        id: 'soccer',
        date: firstWeekday(DateTime.wednesday),
        title: 'Soccer',
        start: const TimeOfDayMinutes.hm(17, 50),
        end: const TimeOfDayMinutes.hm(18, 35),
        repeat: Repeat.weekly),
    ev(4, 'Picture day'),
    ev(13, 'Doctor appt', start: const TimeOfDayMinutes.hm(9, 30)),
    ev(16, 'Dentist', start: const TimeOfDayMinutes.hm(9, 0)),
    ev(18, 'Book club',
        start: const TimeOfDayMinutes.hm(18, 0),
        end: const TimeOfDayMinutes.hm(20, 0)),
    ev(21, 'Hair appt', start: const TimeOfDayMinutes.hm(13, 0)),
    ev(24, 'Field trip', start: const TimeOfDayMinutes.hm(10, 0)),
    ev(24, 'Vaccine check', start: const TimeOfDayMinutes.hm(10, 30)),
    ev(27, 'PD Day'),
    ev(29, 'Grandma visit', start: const TimeOfDayMinutes.hm(14, 0)),
    ev(30, 'Library books due'),
  ];
}

const sampleNotes = [
  NoteItem(id: 'n1', text: 'Milk', done: true),
  NoteItem(id: 'n2', text: 'Maple syrup'),
  NoteItem(id: 'n3', text: 'Eggs', done: true),
  NoteItem(id: 'n4', text: 'Dish pods'),
  NoteItem(id: 'n5', text: 'Bread', done: true),
  NoteItem(id: 'n6', text: 'Rice'),
  NoteItem(id: 'n7', text: 'Chili powder', done: true),
  NoteItem(id: 'n8', text: 'Lettuce'),
  NoteItem(id: 'n9', text: 'Coleslaw'),
  NoteItem(id: 'n10', text: 'Rinse aid – coupon'),
  NoteItem(id: 'n11', text: 'Buns', done: true),
  NoteItem(id: 'n12', text: 'Ziplocs'),
  NoteItem(id: 'n13', text: 'Pancake syrup'),
];

/// Plausible late-autumn temperatures for every day of [month].
Map<DateTime, DayWeather> sampleWeather(DateTime month) {
  final rnd = math.Random(month.year * 12 + month.month);
  const skies = [
    Sky.clear,
    Sky.partlyCloudy,
    Sky.cloudy,
    Sky.rain,
    Sky.snow,
    Sky.partlyCloudy,
    Sky.cloudy
  ];
  final out = <DateTime, DayWeather>{};
  for (var d = 1; d <= daysInMonth(month.year, month.month); d++) {
    final high = 9 - d ~/ 4 + rnd.nextInt(5);
    final low = high - 4 - rnd.nextInt(5);
    var sky = skies[rnd.nextInt(skies.length)];
    if (sky == Sky.snow && high > 3) sky = Sky.rain;
    out[DateTime(month.year, month.month, d)] =
        DayWeather(high: high, low: low, sky: sky);
  }
  return out;
}
