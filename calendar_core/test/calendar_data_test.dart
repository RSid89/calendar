import 'package:calendar_core/calendar_core.dart';
import 'package:flutter_test/flutter_test.dart';

// Dates are checked in Eastern time (run with TZ=America/Toronto), like the printed calendar.
void main() {
  test('moon phases match the printed November 2026 calendar', () {
    final phases = <int, MoonPhase>{};
    for (var d = 1; d <= 30; d++) {
      final p = moonPhaseOn(DateTime(2026, 11, d));
      if (p != null) phases[d] = p;
    }
    expect(phases, {
      1: MoonPhase.lastQuarter,
      9: MoonPhase.newMoon,
      17: MoonPhase.firstQuarter,
      24: MoonPhase.fullMoon,
    });
  });

  test('holidays printed on the November 2026 calendar', () {
    final h = holidaysFor(2026);
    expect(h[DateTime(2026, 11, 1)], 'Daylight Saving Ends');
    expect(h[DateTime(2026, 11, 11)], 'Remembrance Day');
    expect(h[DateTime(2026, 11, 26)], 'Thanksgiving (U.S.)');
    expect(h[DateTime(2026, 4, 3)], 'Good Friday'); // Easter 2026 is Apr 5
    expect(h[DateTime(2026, 5, 18)], 'Victoria Day');
  });
}
