import 'package:calendar_core/calendar_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('maintenance', () {
    final filter = MaintenanceTask(
        id: 'f',
        title: 'Furnace filter',
        due: DateTime(2026, 12, 2),
        every: 3,
        unit: IntervalUnit.months);

    test('done: next due counts from when it was done, or keeps fixed dates',
        () {
      expect(filter.nextDueAfter(DateTime(2026, 12, 5)), DateTime(2027, 3, 5));
      final gutters = MaintenanceTask(
          id: 'g',
          title: 'Gutters',
          due: DateTime(2026, 10, 15),
          every: 6,
          unit: IntervalUnit.months,
          kind: ScheduleKind.fixed);
      expect(
          gutters.nextDueAfter(DateTime(2026, 12, 3)), DateTime(2027, 4, 15));
      expect(addInterval(DateTime(2027, 1, 31), 1, IntervalUnit.months),
          DateTime(2027, 2, 28));
    });

    test('ops: done, snooze, Google snapshot keeps pending completions hidden',
        () {
      final d = CalendarData();
      applyOp(d, Ops.saveMaintenance(filter));
      applyOp(d, Ops.maintenanceDone('f', DateTime(2026, 12, 3)));
      expect(d.maintenance.single.due, DateTime(2027, 3, 3));
      expect(d.maintenance.single.lastDone, DateTime(2026, 12, 3));

      final google = parseGoogleTasks('L1', "roy's list", {
        'items': [
          {
            'id': 'a',
            'title': 'Septic Drains and Toilets',
            'due': '2026-12-02T00:00:00.000Z',
            'status': 'needsAction'
          },
          {
            'id': 'b',
            'title': 'Change Water Filter',
            'due': '2027-01-01T00:00:00.000Z',
            'notes': 'LT1000P'
          },
          {'id': 'c', 'title': 'Old one', 'status': 'completed'},
          {'id': 'd', 'title': 'No date task'},
        ]
      });
      expect(google.map((t) => t.title),
          ['Septic Drains and Toilets', 'Change Water Filter', 'No date task']);
      expect(google.first.due, DateTime(2026, 12, 2));
      applyOp(d, Ops.googleTasks(google));
      expect(d.maintenance.length, 4);

      final today = DateTime(2026, 12, 3, 9);
      expect(popUpsFor(d.maintenance, d.snoozed, today).map((t) => t.title),
          ['Septic Drains and Toilets']);
      expect(dueLabel(d.maintenance[1], today), '1 day late');

      applyOp(d, Ops.snoozeMaintenance('g:a', DateTime(2026, 12, 4)));
      expect(popUpsFor(d.maintenance, d.snoozed, today), isEmpty);
      expect(
          popUpsFor(d.maintenance, d.snoozed, DateTime(2026, 12, 4, 9)).length,
          1);

      applyOp(d, Ops.maintenanceDone('g:a', DateTime(2026, 12, 3)));
      expect(visibleMaintenance(d.maintenance).map((t) => t.title),
          isNot(contains('Septic Drains and Toilets')));
      applyOp(d,
          Ops.googleTasks(google)); // phone hasn't ticked it off in Google yet
      expect(
          d.maintenance.firstWhere((t) => t.id == 'g:a').doneRequested, isTrue);
      applyOp(
          d,
          Ops.googleTasks(
              google.skip(1).toList())); // now it's gone from Google
      expect(d.maintenance.where((t) => t.id == 'g:a'), isEmpty);

      final back = CalendarData.fromJson(d.toJson());
      expect(back.maintenance.length, d.maintenance.length);
      expect(back.googleSyncedAt, isNotNull);
    });
  });

  group('ics', () {
    const feed = '''BEGIN:VCALENDAR\r
VERSION:2.0\r
BEGIN:VEVENT\r
UID:pd@school\r
DTSTART;VALUE=DATE:20261204\r
DTEND;VALUE=DATE:20261205\r
SUMMARY:PD Day\\, no school\r
END:VEVENT\r
BEGIN:VEVENT\r
UID:break@school\r
DTSTART;VALUE=DATE:20261221\r
DTEND;VALUE=DATE:20270102\r
SUMMARY:Winter break\r
END:VEVENT\r
BEGIN:VEVENT\r
UID:hockey\r
DTSTART;TZID=America/Toronto:20261202T180000\r
DTEND;TZID=America/Toronto:20261202T191500\r
RRULE:FREQ=WEEKLY;BYDAY=WE,SA;UNTIL=20261219T235959Z\r
EXDATE;TZID=America/Toronto:20261209T180000\r
SUMMARY:Hockey practice with a very long title that is folded across\r
  two lines\r
BEGIN:VALARM\r
TRIGGER:-PT30M\r
END:VALARM\r
END:VEVENT\r
BEGIN:VEVENT\r
UID:hockey\r
RECURRENCE-ID;TZID=America/Toronto:20261216T180000\r
DTSTART;TZID=America/Toronto:20261216T190000\r
DTEND;TZID=America/Toronto:20261216T200000\r
SUMMARY:Hockey practice (moved)\r
END:VEVENT\r
BEGIN:VEVENT\r
UID:assembly\r
DTSTART:20261210T143000Z\r
DURATION:PT1H\r
SUMMARY:Assembly\r
END:VEVENT\r
BEGIN:VEVENT\r
UID:monthly\r
DTSTART;VALUE=DATE:20261201\r
RRULE:FREQ=MONTHLY;BYDAY=1TU;COUNT=3\r
SUMMARY:Council meeting\r
END:VEVENT\r
END:VCALENDAR\r
''';

    test('parses and expands a school/sports feed', () {
      final evs = icsToEvents(parseIcs(feed),
          idPrefix: 'sub:s1:',
          source: 'School',
          from: DateTime(2026, 11, 1),
          to: DateTime(2027, 6, 1));
      String fmt(CalendarEvent e) =>
          '${e.date.month}/${e.date.day}${e.endDate == null ? '' : '-${e.endDate!.month}/${e.endDate!.day}'} ${e.label}';
      final labels = evs.map(fmt).toList();
      expect(labels, contains('12/4 PD Day, no school'));
      expect(labels, contains('12/21-1/1 Winter break'));
      final hockey =
          evs.where((e) => e.title.startsWith('Hockey')).map(fmt).toList();
      expect(hockey, [
        '12/2 6–7:15pm Hockey practice with a very long title that is folded across two lines',
        '12/5 6–7:15pm Hockey practice with a very long title that is folded across two lines',
        '12/12 6–7:15pm Hockey practice with a very long title that is folded across two lines',
        '12/19 6–7:15pm Hockey practice with a very long title that is folded across two lines',
        '12/16 7–8pm Hockey practice (moved)',
      ]); // the 9th is cancelled (EXDATE), the 16th moved
      expect(
          evs
              .where((e) => e.title == 'Council meeting')
              .map((e) => '${e.date.month}/${e.date.day}'),
          ['12/1', '1/5', '2/2']);
      expect(evs.every((e) => e.source == 'School'), isTrue);
      final assembly = evs.firstWhere((e) => e.title == 'Assembly');
      expect((assembly.end!.minutes - assembly.start!.minutes) % 1440,
          60); // converted from UTC, 1 hour
    });

    test('webcal links become https', () {
      expect(feedUri('webcal://example.com/cal.ics').toString(),
          'https://example.com/cal.ics');
      expect(feedUri('example.com/x.ics').scheme, 'https');
    });
  });
}
