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
const _focus = Color(0xFFF08A24); // remote highlight
const _chipFill = Color(0xFFFFE8CC);
const _chipIcon = Color(0xFFB85C00);
const _chipText = Color(0xFF7A3E00);

/// Colours shared with the TV's slide-in panels.
abstract final class CalColors {
  static const blue = _barBlue;
  static const ink = _ink;
  static const pencil = _pencil;
  static const paper = _paper;
  static const focus = _focus;
  static const ruled = _ruled;
}

const monthNames = _monthNames;
const weekdayNames = _weekdays;

const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December'
];
const _weekdays = [
  'Sunday',
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday'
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
    this.selectedDay,
    this.notesFocus,
    this.maintenance = const [],
  });

  /// Maintenance tasks: shown on their due day and under the notes.
  final List<MaintenanceTask> maintenance;

  /// Day highlighted by the remote (null: no highlight).
  final DateTime? selectedDay;

  /// Row highlighted in the notes list: 0 = "Add note", 1.. = notes; null
  /// when the remote is on the calendar.
  final int? notesFocus;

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
                _Header(
                    month: month,
                    now: now,
                    current: current,
                    todayWeather: weather[dateOnly(now)]),
                const _WeekdayBar(),
                Expanded(
                    child: _MonthGrid(
                        month: month,
                        now: now,
                        selectedDay: notesFocus == null ? selectedDay : null,
                        maintenance: {
                          for (final t in visibleMaintenance(maintenance))
                            if (t.due != null) t.due!: [],
                        }..forEach((day, list) => list.addAll([
                              for (final t in visibleMaintenance(maintenance))
                                if (t.due == day) t.title
                            ])),
                        events: events,
                        weather: weather)),
              ],
            ),
          ),
          SizedBox(
            width: MediaQuery.sizeOf(context).width * 0.2,
            child: _NotesPanel(
                notes: notes,
                hint: emptyHint,
                focus: notesFocus,
                maintenance: maintenance,
                now: now),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(
      {required this.month,
      required this.now,
      this.current,
      this.todayWeather});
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
          // Month and year shrink a little if the header gets crowded.
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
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
              ]),
            ),
          ),
          const SizedBox(width: 12),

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
                      style:
                          const TextStyle(color: Colors.white, fontSize: 13)),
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
                  TextSpan(
                      text: ' $ampm', style: const TextStyle(fontSize: 14)),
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

const _eventFont = 12.0;
const _minScale =
    0.72; // smallest text size, relative to normal, before cutting off

/// How many lines [text] needs in a cell [width] wide at text size [scale].
int _linesNeeded(String text, double width, double scale) {
  if (text.isEmpty || width <= 0) return 0;
  final tp = TextPainter(
    text: TextSpan(text: text, style: TextStyle(fontSize: _eventFont * scale)),
    textDirection: TextDirection.ltr,
    strutStyle: StrutStyle(
        fontSize: _eventFont * scale,
        height: _lineHeight / _eventFont,
        forceStrutHeight: true),
  )..layout(maxWidth: width);
  final n = tp.computeLineMetrics().length;
  tp.dispose();
  return n;
}

/// Splits [total] height between week rows: busy weeks get taller, quiet
/// weeks give up space, nobody goes below [minH].
List<double> allocateRowHeights(
    List<double> wanted, double total, double minH) {
  final n = wanted.length;
  if (n == 0) return const [];
  final want = [for (final w in wanted) w < minH ? minH : w];
  final sum = want.fold<double>(0, (a, b) => a + b);
  if (sum <= total) {
    final extra = (total - sum) / n;
    return [for (final w in want) w + extra];
  }
  final rest = total - n * minH;
  if (rest <= 0) return List.filled(n, total / n);
  final over = sum - n * minH;
  return [for (final w in want) minH + (w - minH) * rest / over];
}

/// A multi-day event's piece within one week row.
class _Bar {
  _Bar(this.event, this.startCol, this.endCol, this.startsHere, this.endsHere);
  final CalendarEvent event;
  final int startCol, endCol;
  final bool startsHere, endsHere;
  int lane = 0;
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid(
      {required this.month,
      required this.now,
      required this.events,
      required this.weather,
      this.selectedDay,
      this.maintenance = const {}});
  final Map<DateTime, List<String>> maintenance;
  final DateTime month, now;
  final DateTime? selectedDay;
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
    final multiDay = events.where((e) => e.isMultiDay).toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    DateTime? dayAt(int w, int c) {
      final n = w * 7 + c - leading + 1;
      return n < 1 || n > total ? null : DateTime(month.year, month.month, n);
    }

    return LayoutBuilder(builder: (context, box) {
      final cellW = box.maxWidth / 7;
      final textW = cellW - 11;
      final rows = <({List<_Bar> bars, int lanes, List<String> texts})>[];
      final wanted = <double>[];

      for (var w = 0; w < weeks; w++) {
        // Multi-day bars in this week, stacked into lanes.
        final cols = [for (var c = 0; c < 7; c++) dayAt(w, c)];
        final firstCol = cols.indexWhere((d) => d != null);
        final lastCol = cols.lastIndexWhere((d) => d != null);
        final bars = <_Bar>[];
        for (final e in multiDay) {
          final inWeek = [
            for (var c = firstCol; c <= lastCol; c++)
              if (e.occursOn(cols[c]!)) c
          ];
          if (inWeek.isEmpty) continue;
          bars.add(_Bar(e, inWeek.first, inWeek.last,
              cols[inWeek.first] == e.date, cols[inWeek.last] == e.endDate));
        }
        final laneEnds = <int>[];
        for (final b in bars) {
          var lane = laneEnds.indexWhere((end) => end < b.startCol);
          if (lane < 0) {
            lane = laneEnds.length;
            laneEnds.add(b.endCol);
          } else {
            laneEnds[lane] = b.endCol;
          }
          b.lane = lane;
        }

        final texts = [
          for (final d in cols)
            d == null
                ? ''
                : [for (final e in singleDayEventsOn(events, d)) e.label]
                    .join('\n')
        ];
        var maxLines = 0;
        for (var c = 0; c < 7; c++) {
          final l = _linesNeeded(texts[c], textW, 1);
          if (l > maxLines) maxLines = l;
        }
        final hasHoliday =
            cols.any((d) => d != null && holidays.containsKey(d));
        wanted.add(_numberRow +
            (laneEnds.length + maxLines.clamp(2, 99)) * _lineHeight +
            (hasHoliday ? _holidayRow : 4) +
            4);
        rows.add((bars: bars, lanes: laneEnds.length, texts: texts));
      }

      final heights = allocateRowHeights(
          wanted, box.maxHeight, _numberRow + 2 * _lineHeight + _holidayRow);

      return Column(children: [
        for (var w = 0; w < weeks; w++)
          SizedBox(
            height: heights[w],
            child: Stack(children: [
              Positioned.fill(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var c = 0; c < 7; c++)
                      Expanded(child: () {
                        final day = dayAt(w, c);
                        if (day == null) return const _EmptyCell();
                        return _DayCell(
                          day: day,
                          isToday: day == today,
                          isSelected: day == selectedDay,
                          maintenance: maintenance[day] ?? const [],
                          isPast: day.isBefore(today),
                          eventsText: rows[w].texts[c],
                          lanes: rows[w].lanes,
                          weather: weather[day],
                          holiday: holidays[day],
                          moon: moonPhaseOn(day),
                        );
                      }()),
                  ],
                ),
              ),
              for (final b in rows[w].bars)
                Positioned(
                  left: b.startCol * cellW + (b.startsHere ? 4 : 0),
                  width: (b.endCol - b.startCol + 1) * cellW -
                      (b.startsHere ? 4 : 0) -
                      (b.endsHere ? 4 : 0),
                  top: _numberRow + b.lane * _lineHeight + 1,
                  height: _lineHeight - 2,
                  child: _MultiDayBar(
                      bar: b, past: b.event.endDate!.isBefore(today)),
                ),
            ]),
          ),
      ]);
    });
  }
}

/// A trip or other multi-day entry: a tinted band with an arrow at its end.
class _MultiDayBar extends StatelessWidget {
  const _MultiDayBar({required this.bar, required this.past});
  final _Bar bar;
  final bool past;

  @override
  Widget build(BuildContext context) {
    final e = bar.event;
    const r = Radius.circular(4);
    return Opacity(
      opacity: past ? 0.6 : 1,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        decoration: BoxDecoration(
          color: const Color(0x262F8FDB),
          borderRadius: BorderRadius.horizontal(
              left: bar.startsHere ? r : Radius.zero,
              right: bar.endsHere ? r : Radius.zero),
          border: bar.startsHere
              ? const Border(left: BorderSide(color: _barBlue, width: 3))
              : null,
        ),
        child: Row(children: [
          Expanded(
            child: Text(
              bar.startsHere ? e.barLabel : '… ${e.title}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: _ink, fontSize: 11.5, height: 1.1),
            ),
          ),
          if (bar.endsHere && e.end != null)
            Text(e.end!.format(),
                style:
                    const TextStyle(color: _ink, fontSize: 11.5, height: 1.1)),
          Icon(bar.endsHere ? Icons.arrow_forward : Icons.east,
              size: 13,
              color: bar.endsHere ? _barBlue : const Color(0x992F8FDB)),
        ]),
      ),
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
        decoration:
            const BoxDecoration(color: _outsideMonth, border: _cellBorder),
        child: CustomPaint(painter: _RuledPainter(top: _numberRow)),
      );
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.isToday,
    required this.isPast,
    required this.eventsText,
    this.isSelected = false,
    required this.lanes,
    required this.holiday,
    required this.moon,
    this.weather,
    this.maintenance = const [],
  });

  final List<String> maintenance;
  final DateTime day;
  final bool isToday, isPast, isSelected;
  final String eventsText; // one event per line
  final int lanes; // rows used by multi-day bars in this week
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
      foregroundDecoration: isSelected
          ? BoxDecoration(
              border: Border.all(color: _focus, width: 4),
              boxShadow: const [
                  BoxShadow(color: Color(0x66F08A24), blurRadius: 10)
                ])
          : isToday
              ? BoxDecoration(border: Border.all(color: _barBlue, width: 2.5))
              : null,
      child: LayoutBuilder(builder: (context, box) {
        final top = _numberRow + lanes * _lineHeight;
        final room = box.maxHeight - top - (holiday != null ? _holidayRow : 2);
        // Shrink the text a little before anything gets cut off.
        var scale = 1.0;
        while (scale > _minScale &&
            _linesNeeded(eventsText, box.maxWidth - 11, scale) *
                    _lineHeight *
                    scale >
                room) {
          scale -= 0.04;
        }
        final line = _lineHeight * scale;
        final capacity = (room / line).floor().clamp(1, 99);
        return CustomPaint(
          painter: _RuledPainter(top: _numberRow, lanes: lanes, spacing: line),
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
                top: top + 1,
                child: Text(
                  eventsText,
                  maxLines: capacity,
                  overflow: TextOverflow.ellipsis,
                  strutStyle: StrutStyle(
                      fontSize: _eventFont * scale,
                      height: _lineHeight / _eventFont,
                      forceStrutHeight: true),
                  style: TextStyle(color: _ink, fontSize: _eventFont * scale),
                ),
              ),
              if (maintenance.isNotEmpty)
                Positioned(
                  left: 5,
                  right: 5,
                  bottom: holiday != null ? 13 : 4,
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final m in maintenance.take(2))
                          Container(
                            margin: const EdgeInsets.only(top: 2),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(
                                color: _chipFill,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: _focus, width: 0.8)),
                            child: Row(children: [
                              const Icon(Icons.build,
                                  size: 10, color: _chipIcon),
                              const SizedBox(width: 3),
                              Expanded(
                                child: Text(
                                    maintenance.length > 2 &&
                                            m == maintenance[1]
                                        ? '$m +${maintenance.length - 2}'
                                        : m,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 10,
                                        color: _chipText,
                                        height: 1.2)),
                              ),
                            ]),
                          ),
                      ]),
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
  _RuledPainter(
      {required this.top, this.lanes = 0, this.spacing = _lineHeight});
  final double top, spacing;
  final int lanes;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = _ruled
      ..strokeWidth = 0.6;
    final textTop = top + lanes * _lineHeight;
    for (var y = top + _lineHeight; y <= textTop; y += _lineHeight) {
      canvas.drawLine(Offset(4, y), Offset(size.width - 4, y), p);
    }
    for (var y = textTop + spacing; y < size.height - 4; y += spacing) {
      canvas.drawLine(Offset(4, y), Offset(size.width - 4, y), p);
    }
  }

  @override
  bool shouldRepaint(_RuledPainter old) =>
      old.top != top || old.lanes != lanes || old.spacing != spacing;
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

class _NotesPanel extends StatefulWidget {
  const _NotesPanel(
      {required this.notes,
      this.hint,
      this.focus,
      this.maintenance = const [],
      required this.now});
  final List<MaintenanceTask> maintenance;
  final DateTime now;
  final List<NoteItem> notes;
  final String? hint;
  final int? focus; // 0 = "Add note", 1.. = notes

  @override
  State<_NotesPanel> createState() => _NotesPanelState();
}

class _NotesPanelState extends State<_NotesPanel> {
  static const _rowH = 26.0;
  final _scroll = ScrollController();

  @override
  void didUpdateWidget(_NotesPanel old) {
    super.didUpdateWidget(old);
    final f = widget.focus;
    if (f != null && f != old.focus && _scroll.hasClients) {
      // Keep the highlighted note on screen.
      final pos = _scroll.position;
      final top = (f - 1).clamp(0, 1 << 20) * _rowH;
      final target = top < pos.pixels
          ? top
          : top + _rowH > pos.pixels + pos.viewportDimension
              ? top + _rowH - pos.viewportDimension
              : null;
      if (target != null) {
        _scroll.animateTo(target.clamp(0, pos.maxScrollExtent),
            duration: const Duration(milliseconds: 150), curve: Curves.easeOut);
      }
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notes = widget.notes, focus = widget.focus;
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
          if (focus != null)
            _row(
              selected: focus == 0,
              child: const Row(children: [
                Icon(Icons.add, size: 16, color: _ink),
                SizedBox(width: 4),
                Text('Add note', style: TextStyle(fontSize: 15, color: _ink)),
              ]),
            ),
          if (notes.isEmpty && widget.hint != null && focus == null)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(widget.hint!,
                  style: const TextStyle(
                      color: _pencil, fontSize: 14, height: 1.4)),
            ),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: EdgeInsets.zero,
              itemCount: notes.length,
              itemExtent: _rowH,
              itemBuilder: (context, i) {
                final n = notes[i];
                return _row(
                  selected: focus == i + 1,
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
                );
              },
            ),
          ),
          if (visibleMaintenance(widget.maintenance).isNotEmpty)
            _maintenanceSection(),
          if (focus != null)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('OK: cross off · Hold OK: delete',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _pencil, fontSize: 11)),
            ),
        ],
      ),
    );
  }

  /// Next few maintenance tasks, sharing the panel with the notes.
  Widget _maintenanceSection() {
    final tasks = visibleMaintenance(widget.maintenance).take(5).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Padding(
        padding: EdgeInsets.only(top: 10, bottom: 2),
        child: Text('MAINTENANCE',
            textAlign: TextAlign.center,
            style: TextStyle(
                color: _ink,
                fontSize: 20,
                fontWeight: FontWeight.w300,
                letterSpacing: 1)),
      ),
      for (final t in tasks)
        () {
          final d = daysUntilDue(t, widget.now);
          final due = d != null && d <= 0;
          final color = d != null && d < 0
              ? const Color(0xFFB3261E)
              : (due ? _chipIcon : _pencil);
          return Container(
            height: _rowH,
            decoration: const BoxDecoration(
                border:
                    Border(bottom: BorderSide(color: _notesRuled, width: 0.8))),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(children: [
              Icon(Icons.build, size: 12, color: due ? _chipIcon : _pencil),
              const SizedBox(width: 6),
              Expanded(
                child: Text(t.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 14,
                        color: _ink,
                        fontWeight: due ? FontWeight.w600 : null)),
              ),
              const SizedBox(width: 4),
              Text(dueLabel(t, widget.now, short: true),
                  style: TextStyle(
                      fontSize: 12.5,
                      color: color,
                      fontWeight: due ? FontWeight.w600 : null)),
            ]),
          );
        }(),
    ]);
  }

  Widget _row({required bool selected, required Widget child}) => Container(
        height: _rowH,
        decoration: BoxDecoration(
          color: selected ? Colors.white : null,
          border: Border(
            left: BorderSide(
                color: selected ? _focus : Colors.transparent, width: 4),
            bottom: const BorderSide(color: _notesRuled, width: 0.8),
          ),
        ),
        alignment: Alignment.bottomLeft,
        padding: const EdgeInsets.only(left: 4, bottom: 3),
        child: child,
      );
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
                  style: TextStyle(
                      fontSize: 22, color: _ink, fontWeight: FontWeight.w500)),
              const SizedBox(height: 4),
              const Text('Enter this code in Calendar App',
                  style: TextStyle(fontSize: 15, color: _pencil)),
              const SizedBox(height: 16),
              Text(code,
                  style: const TextStyle(
                      fontSize: 64,
                      letterSpacing: 16,
                      color: _ink,
                      fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );
}
