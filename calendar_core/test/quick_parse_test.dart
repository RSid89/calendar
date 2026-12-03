import 'package:calendar_core/calendar_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String p(String s) {
    final q = parseQuickEntry(s);
    return '${q.title}|${q.start?.format() ?? '-'}|${q.end?.format() ?? '-'}';
  }

  test('times are picked out of typed or spoken text', () {
    expect(p('Dentist at 3pm'), 'Dentist|3pm|-');
    expect(p('dentist at 3 p.m.'), 'dentist|3pm|-');
    expect(p('Hair appt @ 1:30pm'), 'Hair appt|1:30pm|-');
    expect(p('10:30am swimming'), 'swimming|10:30am|-');
    expect(p('Soccer 5:50-6:35pm'), 'Soccer|5:50pm|6:35pm');
    expect(p('Brunch from 11 to 1pm'), 'Brunch|11am|1pm');
    expect(p('Book club 6 to 8 p.m.'), 'Book club|6pm|8pm');
    expect(p('Lunch with Sam at noon'), 'Lunch with Sam|12pm|-');
    expect(p('PD Day'), 'PD Day|-|-');
    expect(
        p('Buy 2 pizzas'), 'Buy 2 pizzas|-|-'); // a number alone is not a time
    expect(p('Call at 13pm'), 'Call at 13pm|-|-'); // not a real time
  });

  test('sentence case', () {
    expect(sentenceCase('milk and eggs'), 'Milk and eggs');
    expect(sentenceCase(''), '');
  });
}
