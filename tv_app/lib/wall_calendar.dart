import 'package:flutter/material.dart';

import 'package:calendar_core/calendar_core.dart';

// Colours taken from the paper wall calendar.
const _headerGrey = Color(0xFF8E8F92);
const _barBlue = Color(0xFF2F8FDB);
const _dayBlue = Color(0xFF3A7DC4);
const _paper = Color(0xFFF8F8FA);
const _outsideMonth = Color(0xFFEDEEF1);
const _todayFill = Color(0xFFFFF4CC);
const _ruled = Color(0xFFDDE0E6);
const _gridLine = Color(0xFFB7BBC2);
const _ink = Color(0xFF2A2C30);
const _pencil = Color(0xFF6B6E74);
const _notesBg = Color(0xFFC6C7CA);
const _notesRuled = Color(0xFFADAFB3);
const _tempHigh = Color(0xFFB8432F);
const _tempLow = Color(0xFF3A6FA8);

const _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July',
  'August', 'September', 'October', 'November', 'December'
];
const _weekdays = [
  'Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'
];

const _numberRow = 24.0; // height of the day-number row in a cell
const _lineHeight = 17.0; // spacing of ruled lines / event lines
const _holidayRow = 12.0;

/// The full-screen wall calendar: month grid on the left, notes on the right.
class WallCalendar extends StatelessWidget {
  const WallCalendar({
    super.key,
    required this.month,
    required this.now,
    required this.events,
    required this.notes,
    this.weather = const {},
    this.current,
    this.emptyHint,
  });

  final DateTime month; // any date in the month to show
  final DateTime now;
  final List<CalendarEvent> events;
  final List<NoteItem> notes;
  final Map<DateTime, DayWeather> weather;
  final CurrentWeather? current;
  final String? emptyHint;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: _paper,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Header(month: month, now: now, current: current, todayWeather: weather[dateOnly(now)]),
                const _WeekdayBar(),
                Expanded(
                    child: _MonthGrid(
                        month: month, now: now, events: events, weather: weather)),
              ],
            ),
          ),
          SizedBox(
            width: MediaQuery.sizeOf(context).width * 0.2,
            child: _NotesPanel(notes: notes, hint: emptyHint),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(
      {required this.month, required this.now, this.current, this.todayWeather});
  final DateTime month, now;
  final CurrentWeather? current;
  final DayWeather? todayWeather;

  @override
  Widget build(BuildContext context) {
    final hour = now.hour % 12 == 0 ? 12 : now.hour % 12;
    final time = '$hour:${now.minute.toString().padLeft(2, '0')}';
    final ampm = now.hour < 12 ? 'AM' : 'PM';
    final today =
        '${_weekdays[now.weekday % 7]}, ${_monthNames[now.month - 1]} ${now.day}';
    return Container(
      height: 72,
      color: _headerGrey,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            _monthNames[month.month - 1].toUpperCase(),
            style: const TextStyle(
                color: Colors.white,
                fontSize: 44,
                fontWeight: FontWeight.w600,
                letterSpacing: 2,
                height: 1),
          ),
          const SizedBox(width: 18),
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text('${month.year}',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w600,
                    height: 1)),
          ),
          const Spacer(),
          if (current != null) ...[
            WeatherIcon(current!.sky, size: 34, onDark: true),
            const SizedBox(width: 8),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${current!.temp}°C',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w500,
                        height: 1.1)),
                if (todayWeather != null)
                  Text('H ${todayWeather!.high}°  L ${todayWeather!.low}°',
                      style: const TextStyle(color: Colors.white, fontSize: 13)),
              ],
            ),
            Container(
                width: 1,
                height: 40,
                margin: const EdgeInsets.symmetric(horizontal: 18),
                color: Colors.white54),
          ],
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: time),
                  TextSpan(text: ' $ampm', style: const TextStyle(fontSize: 14)),
                ]),
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w500,
                    height: 1.1),
              ),
              Text(today,
                  style: const TextStyle(color: Colors.white, fontSize: 13)),
            ],
          ),
        ],
      ),
    );
  }
}

class _WeekdayBar extends StatelessWidget {
  const _WeekdayBar();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 28,
      color: _barBlue,
      child: Row(
        children: [
          for (final d in _weekdays)
            Expanded(
              child: Center(
                child: Text(d.toUpperCase(),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 1)),
              ),
            ),
        ],
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid(
      {required this.month,
      required this.now,
      required this.events,
      required this.weather});
  final DateTime month, now;
  final List<CalendarEvent> events;
  final Map<DateTime, DayWeather> weather;

  @override
  Widget build(BuildContext context) {
    final first = DateTime(month.year, month.month, 1);
    final leading = first.weekday % 7; // Sunday = 0
    final total = daysInMonth(month.year, month.month);
    final weeks = ((leading + total) / 7).ceil();
    final today = dateOnly(now);
    final holidays = holidaysFor(month.year);

    return Column(
      children: [
        for (var w = 0; w < weeks; w++)
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var c = 0; c < 7; c++)
                  Expanded(child: () {
                    final dayNum = w * 7 + c - leading + 1;
                    if (dayNum < 1 || dayNum > total) {
                      return const _EmptyCell();
                    }
                    final day = DateTime(month.year, month.month, dayNum);
                    return _DayCell(
                      day: day,
                      isToday: day == today,
                      isPast: day.isBefore(today),
                      events: [for (final e in eventsOn(events, day)) e.label],
                      weather: weather[day],
                      holiday: holidays[day],
                      moon: moonPhaseOn(day),
                    );
                  }()),
              ],
            ),
          ),
      ],
    );
  }
}

const _cellBorder = Border(
  right: BorderSide(color: _gridLine, width: 0.6),
  bottom: BorderSide(color: _gridLine, width: 0.6),
);

class _EmptyCell extends StatelessWidget {
  const _EmptyCell();
  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(color: _outsideMonth, border: _cellBorder),
        child: CustomPaint(painter: _RuledPainter(top: _numberRow)),
      );
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.isToday,
    required this.isPast,
    required this.events,
    required this.holiday,
    required this.moon,
    this.weather,
  });

  final DateTime day;
  final bool isToday, isPast;
  final List<String> events;
  final String? holiday;
  final MoonPhase? moon;
  final DayWeather? weather;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: isToday ? _todayFill : _paper,
        border: _cellBorder,
      ),
      foregroundDecoration: isToday
          ? BoxDecoration(border: Border.all(color: _barBlue, width: 2.5))
          : null,
      child: LayoutBuilder(builder: (context, box) {
        final room = box.maxHeight - _numberRow - (holiday != null ? _holidayRow : 2);
        final capacity = (room / _lineHeight).floor().clamp(1, 99);
        return CustomPaint(
          painter: _RuledPainter(top: _numberRow),
          foregroundPainter: isPast ? _CrossOutPainter() : null,
          child: Stack(
            children: [
              Positioned(
                left: 6,
                top: 3,
                child: Text('${day.day}',
                    style: TextStyle(
                        color: _dayBlue,
                        fontSize: 17,
                        fontWeight: isToday ? FontWeight.w700 : FontWeight.w400,
                        height: 1.1)),
              ),
              if (moon != null)
                Positioned(
                    left: day.day < 10 ? 22 : 31,
                    top: 7,
                    child: _MoonIcon(phase: moon!, size: 11)),
              if (weather != null)
                Positioned(
                  right: 6,
                  top: 3,
                  child: Opacity(
                    opacity: isPast ? 0.55 : 1,
                    child: Row(children: [
                      WeatherIcon(weather!.sky, size: 15),
                      const SizedBox(width: 4),
                      Text('${weather!.high}°',
                          style: const TextStyle(
                              color: _tempHigh,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              height: 1.4)),
                      Text(' / ${weather!.low}°',
                          style: const TextStyle(
                              color: _tempLow, fontSize: 13, height: 1.4)),
                    ]),
                  ),
                ),
              // Events wrap onto the ruled lines like handwriting; each new
              // event starts on a fresh line.
              Positioned(
                left: 7,
                right: 4,
                top: _numberRow + 1,
                child: Text(
                  events.join('\n'),
                  maxLines: capacity,
                  overflow: TextOverflow.ellipsis,
                  strutStyle: const StrutStyle(
                      fontSize: 12, height: _lineHeight / 12, forceStrutHeight: true),
                  style: const TextStyle(color: _ink, fontSize: 12),
                ),
              ),
              if (holiday != null)
                Positioned(
                  left: 2,
                  right: 2,
                  bottom: 2,
                  child: Text(holiday!,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: _pencil, fontSize: 8.5, height: 1.2)),
                ),
            ],
          ),
        );
      }),
    );
  }
}

/// Faint horizontal lines like the ruled boxes on the paper calendar.
class _RuledPainter extends CustomPainter {
  _RuledPainter({required this.top});
  final double top;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = _ruled
      ..strokeWidth = 0.6;
    for (var y = top + _lineHeight; y < size.height - 4; y += _lineHeight) {
      canvas.drawLine(Offset(4, y), Offset(size.width - 4, y), p);
    }
  }

  @override
  bool shouldRepaint(_RuledPainter old) => old.top != top;
}

/// The pencil slash through days that are over.
class _CrossOutPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0x8C55585E)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(size.width * 0.04, size.height * 0.06),
        Offset(size.width * 0.96, size.height * 0.94), p);
  }

  @override
  bool shouldRepaint(_CrossOutPainter old) => false;
}

class _MoonIcon extends StatelessWidget {
  const _MoonIcon({required this.phase, required this.size});
  final MoonPhase phase;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _MoonPainter(phase));
}

class _MoonPainter extends CustomPainter {
  _MoonPainter(this.phase);
  final MoonPhase phase;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final dark = Paint()..color = const Color(0xFF3C3E42);
    final ring = Paint()
      ..color = const Color(0xFF3C3E42)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final rect = Rect.fromCircle(center: c, radius: r);
    switch (phase) {
      case MoonPhase.newMoon:
        canvas.drawCircle(c, r, dark);
      case MoonPhase.fullMoon:
        canvas.drawCircle(c, r - 0.5, ring);
      case MoonPhase.firstQuarter:
        canvas.drawArc(rect, 1.5708, 3.14159, true, dark); // left half dark
        canvas.drawCircle(c, r - 0.5, ring);
      case MoonPhase.lastQuarter:
        canvas.drawArc(rect, -1.5708, 3.14159, true, dark); // right half dark
        canvas.drawCircle(c, r - 0.5, ring);
    }
  }

  @override
  bool shouldRepaint(_MoonPainter old) => old.phase != phase;
}

class _NotesPanel extends StatelessWidget {
  const _NotesPanel({required this.notes, this.hint});
  final List<NoteItem> notes;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _notesBg,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(
            height: 72,
            child: Center(
              child: Text('NOTES',
                  style: TextStyle(
                      color: _ink,
                      fontSize: 38,
                      fontWeight: FontWeight.w300,
                      letterSpacing: 1)),
            ),
          ),
          if (notes.isEmpty && hint != null)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(hint!,
                  style: const TextStyle(color: _pencil, fontSize: 14, height: 1.4)),
            ),
          for (final n in notes)
            Container(
              height: 26,
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: _notesRuled, width: 0.8)),
              ),
              alignment: Alignment.bottomLeft,
              padding: const EdgeInsets.only(left: 4, bottom: 3),
              child: Text(
                n.text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  color: n.done ? _pencil : _ink,
                  decoration: n.done ? TextDecoration.lineThrough : null,
                  decorationColor: _ink,
                  decorationThickness: 1.5,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Small weather symbol built from Material icons.
class WeatherIcon extends StatelessWidget {
  const WeatherIcon(this.sky, {super.key, this.size = 16, this.onDark = false});
  final Sky sky;
  final double size;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (sky) {
      Sky.clear => (Icons.wb_sunny, const Color(0xFFF2A516)),
      Sky.partlyCloudy => (Icons.wb_cloudy_outlined, const Color(0xFF8A99AA)),
      Sky.cloudy => (Icons.cloud, const Color(0xFF9AA3AD)),
      Sky.fog => (Icons.foggy, const Color(0xFF9AA3AD)),
      Sky.drizzle => (Icons.grain, const Color(0xFF4A8BD0)),
      Sky.rain => (Icons.water_drop, const Color(0xFF3B82D6)),
      Sky.snow => (Icons.ac_unit, const Color(0xFF6FB4E8)),
      Sky.thunder => (Icons.thunderstorm, const Color(0xFF6B5FB5)),
    };
    return Icon(icon, size: size, color: onDark ? Colors.white : color);
  }
}

/// Shown while a phone is pairing: the code to type on the phone.
class PairingOverlay extends StatelessWidget {
  const PairingOverlay({super.key, required this.code});
  final String code;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: const Color(0x99000000),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 32),
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.phone_android, size: 40, color: _barBlue),
              const SizedBox(height: 8),
              const Text('Pair your phone',
                  style: TextStyle(fontSize: 22, color: _ink, fontWeight: FontWeight.w500)),
              const SizedBox(height: 4),
              const Text('Enter this code in Calendar App',
                  style: TextStyle(fontSize: 15, color: _pencil)),
              const SizedBox(height: 16),
              Text(code,
                  style: const TextStyle(
                      fontSize: 64, letterSpacing: 16, color: _ink, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );
}
