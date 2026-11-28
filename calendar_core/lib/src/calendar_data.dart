/// Holidays and moon phases.
library;

import 'dart:math' as math;

import 'models.dart';

// ---------------------------------------------------------------------------
// Holidays (Canada, plus a few popular observances).

DateTime _nthWeekday(int year, int month, int weekday, int n) {
  var d = DateTime(year, month, 1);
  while (d.weekday != weekday) {
    d = d.add(const Duration(days: 1));
  }
  return DateTime(year, month, d.day + 7 * (n - 1));
}

DateTime _easter(int y) {
  final a = y % 19, b = y ~/ 100, c = y % 100, d = b ~/ 4, e = b % 4;
  final f = (b + 8) ~/ 25, g = (b - f + 1) ~/ 3;
  final h = (19 * a + b - d - g + 15) % 30;
  final i = c ~/ 4, k = c % 4;
  final l = (32 + 2 * e + 2 * i - h - k) % 7;
  final m = (a + 11 * h + 22 * l) ~/ 451;
  final month = (h + l - 7 * m + 114) ~/ 31;
  final day = ((h + l - 7 * m + 114) % 31) + 1;
  return DateTime(y, month, day);
}

Map<DateTime, String> holidaysFor(int y) {
  const mon = DateTime.monday, sun = DateTime.sunday, thu = DateTime.thursday;
  var victoria = DateTime(y, 5, 24);
  while (victoria.weekday != mon) {
    victoria = DateTime(y, 5, victoria.day - 1);
  }
  final easter = _easter(y);
  return {
    DateTime(y, 1, 1): "New Year's Day",
    _nthWeekday(y, 2, mon, 3): 'Family Day',
    DateTime(y, 2, 14): "Valentine's Day",
    _nthWeekday(y, 3, sun, 2): 'Daylight Saving Begins',
    DateTime(y, 3, 17): "St. Patrick's Day",
    DateTime(y, easter.month, easter.day - 2): 'Good Friday',
    easter: 'Easter Sunday',
    DateTime(y, easter.month, easter.day + 1): 'Easter Monday',
    _nthWeekday(y, 5, sun, 2): "Mother's Day",
    victoria: 'Victoria Day',
    _nthWeekday(y, 6, sun, 3): "Father's Day",
    DateTime(y, 7, 1): 'Canada Day',
    _nthWeekday(y, 8, mon, 1): 'Civic Holiday',
    _nthWeekday(y, 9, mon, 1): 'Labour Day',
    DateTime(y, 9, 30): 'Truth & Reconciliation',
    _nthWeekday(y, 10, mon, 2): 'Thanksgiving',
    DateTime(y, 10, 31): 'Halloween',
    _nthWeekday(y, 11, sun, 1): 'Daylight Saving Ends',
    DateTime(y, 11, 11): 'Remembrance Day',
    _nthWeekday(y, 11, thu, 4): 'Thanksgiving (U.S.)',
    DateTime(y, 12, 24): 'Christmas Eve',
    DateTime(y, 12, 25): 'Christmas Day',
    DateTime(y, 12, 26): 'Boxing Day',
    DateTime(y, 12, 31): "New Year's Eve",
  };
}

// ---------------------------------------------------------------------------
// Moon phases, using Jean Meeus' "Astronomical Algorithms" (ch. 49).
// Accurate to a few minutes, so the icon lands on the same day as printed
// calendars.

enum MoonPhase { newMoon, firstQuarter, fullMoon, lastQuarter }

double _rad(double deg) => deg * math.pi / 180;

DateTime _phaseTime(int k, MoonPhase phase) {
  final kk = k + phase.index * 0.25;
  final t = kk / 1236.85, t2 = t * t, t3 = t2 * t, t4 = t3 * t;
  var jde = 2451550.09766 +
      29.530588861 * kk +
      0.00015437 * t2 -
      0.000000150 * t3 +
      0.00000000073 * t4;
  final e = 1 - 0.002516 * t - 0.0000074 * t2;
  final m = _rad(2.5534 + 29.10535670 * kk - 0.0000014 * t2 - 0.00000011 * t3);
  final mp = _rad(201.5643 +
      385.81693528 * kk +
      0.0107582 * t2 +
      0.00001238 * t3 -
      0.000000058 * t4);
  final f = _rad(160.7108 +
      390.67050284 * kk -
      0.0016118 * t2 -
      0.00000227 * t3 +
      0.000000011 * t4);
  final om =
      _rad(124.7746 - 1.56375588 * kk + 0.0020672 * t2 + 0.00000215 * t3);
  final sin = math.sin, cos = math.cos;

  switch (phase) {
    case MoonPhase.newMoon:
    case MoonPhase.fullMoon:
      final isNew = phase == MoonPhase.newMoon;
      jde += (isNew ? -0.40720 : -0.40614) * sin(mp) +
          (isNew ? 0.17241 : 0.17302) * e * sin(m) +
          (isNew ? 0.01608 : 0.01614) * sin(2 * mp) +
          (isNew ? 0.01039 : 0.01043) * sin(2 * f) +
          (isNew ? 0.00739 : 0.00734) * e * sin(mp - m) -
          (isNew ? 0.00514 : 0.00515) * e * sin(mp + m) +
          (isNew ? 0.00208 : 0.00209) * e * e * sin(2 * m) -
          0.00111 * sin(mp - 2 * f) -
          0.00057 * sin(mp + 2 * f) +
          0.00056 * e * sin(2 * mp + m) -
          0.00042 * sin(3 * mp) +
          0.00042 * e * sin(m + 2 * f) +
          0.00038 * e * sin(m - 2 * f) -
          0.00024 * e * sin(2 * mp - m) -
          0.00017 * sin(om);
    case MoonPhase.firstQuarter:
    case MoonPhase.lastQuarter:
      jde += -0.62801 * sin(mp) +
          0.17172 * e * sin(m) -
          0.01183 * e * sin(mp + m) +
          0.00862 * sin(2 * mp) +
          0.00804 * sin(2 * f) +
          0.00454 * e * sin(mp - m) +
          0.00204 * e * e * sin(2 * m) -
          0.00180 * sin(mp - 2 * f) -
          0.00070 * sin(mp + 2 * f) -
          0.00040 * sin(3 * mp) -
          0.00034 * e * sin(2 * mp - m) +
          0.00032 * e * sin(m + 2 * f) +
          0.00032 * e * sin(m - 2 * f) -
          0.00028 * e * e * sin(mp + 2 * m) +
          0.00027 * e * sin(2 * mp + m) -
          0.00017 * sin(om);
      final w = 0.00306 -
          0.00038 * e * cos(m) +
          0.00026 * cos(mp) -
          0.00002 * cos(mp - m) +
          0.00002 * cos(mp + m) +
          0.00002 * cos(2 * f);
      jde += phase == MoonPhase.firstQuarter ? w : -w;
  }
  final ms = ((jde - 2440587.5) * 86400000).round();
  return DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toLocal();
}

final _phaseCache = <int, Map<DateTime, MoonPhase>>{};

Map<DateTime, MoonPhase> _phasesInMonth(int year, int month) =>
    _phaseCache.putIfAbsent(year * 12 + month, () {
      final out = <DateTime, MoonPhase>{};
      final k0 = ((year + (month - 1) / 12.0 - 2000) * 12.3685).floor();
      for (var k = k0 - 2; k <= k0 + 2; k++) {
        for (final phase in MoonPhase.values) {
          final t = _phaseTime(k, phase);
          if (t.year == year && t.month == month) out[dateOnly(t)] = phase;
        }
      }
      return out;
    });

/// The major moon phase that happens during [day] (local time), if any.
MoonPhase? moonPhaseOn(DateTime day) =>
    _phasesInMonth(day.year, day.month)[dateOnly(day)];
