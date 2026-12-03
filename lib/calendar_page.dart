import 'package:calendar_core/calendar_core.dart';
import 'package:flutter/material.dart';

import 'store.dart';

const _months = [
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
const _wd = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

String longDate(DateTime d) => '${[
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday'
    ][d.weekday - 1]}, '
    '${_months[d.month - 1]} ${d.day}';

/// Month overview with dots on busy days, and the selected day's events.
class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key, required this.store});
  final PhoneStore store;
  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  late DateTime _selected = dateOnly(DateTime.now());
  late DateTime _month = DateTime(_selected.year, _selected.month);

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final scheme = Theme.of(context).colorScheme;
    final dayEvents = eventsOn(store.allEvents, _selected);
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showEventSheet(context, store, _selected),
        icon: const Icon(Icons.add),
        label: const Text('Add event'),
      ),
      body: RefreshIndicator(
        onRefresh: store.sync,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
          children: [
            Row(children: [
              IconButton(
                  onPressed: () => setState(
                      () => _month = DateTime(_month.year, _month.month - 1)),
                  icon: const Icon(Icons.chevron_left)),
              Expanded(
                child: Text('${_months[_month.month - 1]} ${_month.year}',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge),
              ),
              IconButton(
                  onPressed: () => setState(
                      () => _month = DateTime(_month.year, _month.month + 1)),
                  icon: const Icon(Icons.chevron_right)),
            ]),
            _MiniMonth(
              month: _month,
              selected: _selected,
              events: store.allEvents,
              onTap: (d) => setState(() => _selected = d),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Text(longDate(_selected),
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(color: scheme.primary)),
            ),
            if (dayEvents.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                    'Nothing planned. Tap "Add event" to put something on the TV.'),
              ),
            for (final e in dayEvents)
              Card(
                margin: const EdgeInsets.symmetric(vertical: 4),
                child: ListTile(
                  onTap: () => e.source != null
                      ? ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text(
                              'From "${e.source}". Change it in that calendar.')))
                      : showEventSheet(context, store, _selected, existing: e),
                  leading: SizedBox(
                    width: 64,
                    child: Text(
                      e.isMultiDay
                          ? (e.date == _selected && e.start != null
                              ? e.start!.format()
                              : 'Trip')
                          : e.start == null
                              ? 'All day'
                              : e.start!.format(),
                      style: TextStyle(
                          color: scheme.primary, fontWeight: FontWeight.w600),
                    ),
                  ),
                  title: Text(e.title),
                  subtitle: Text([
                    if (e.source != null) 'From ${e.source}',
                    if (describeEvent(e).isNotEmpty) describeEvent(e),
                  ].join(' · ')),
                  trailing: e.source != null
                      ? const Icon(Icons.lock_outline, size: 18)
                      : IconButton(
                          tooltip: 'Delete',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => store.deleteEvent(e.id),
                        ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MiniMonth extends StatelessWidget {
  const _MiniMonth({
    required this.month,
    required this.selected,
    required this.events,
    required this.onTap,
  });
  final DateTime month, selected;
  final List<CalendarEvent> events;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final today = dateOnly(DateTime.now());
    // Weeks start on Sunday, like the TV.
    final lead = DateTime(month.year, month.month, 1).weekday % 7;
    final total = daysInMonth(month.year, month.month);
    final cells = ((lead + total) / 7).ceil() * 7;
    return Column(children: [
      Row(children: [
        for (final d in _wd)
          Expanded(
              child: Center(
                  child: Text(d,
                      style: TextStyle(
                          fontSize: 12, color: scheme.onSurfaceVariant)))),
      ]),
      const SizedBox(height: 4),
      GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        childAspectRatio: 1.05,
        children: [
          for (var i = 0; i < cells; i++)
            () {
              final n = i - lead + 1;
              if (n < 1 || n > total) return const SizedBox();
              final day = DateTime(month.year, month.month, n);
              final isSel = day == selected, isToday = day == today;
              final count = eventsOn(events, day).length;
              return InkWell(
                customBorder: const CircleBorder(),
                onTap: () => onTap(day),
                child: Container(
                  margin: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSel ? scheme.primary : null,
                    border: isToday && !isSel
                        ? Border.all(color: scheme.primary, width: 1.5)
                        : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('$n',
                          style: TextStyle(
                              color: isSel ? scheme.onPrimary : null,
                              fontWeight:
                                  isToday ? FontWeight.w700 : FontWeight.w400)),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var k = 0; k < count.clamp(0, 3); k++)
                            Container(
                              width: 4,
                              height: 4,
                              margin: const EdgeInsets.symmetric(
                                  horizontal: 1, vertical: 2),
                              decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isSel
                                      ? scheme.onPrimary
                                      : scheme.primary),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }(),
        ],
      ),
    ]);
  }
}

String shortDate(DateTime d) =>
    '${['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][d.weekday - 1]} '
    '${_months[d.month - 1].substring(0, 3)} ${d.day}';

/// Second line under an event in the list, e.g. "Until 6pm · Every Sunday until Dec 13".
String describeEvent(CalendarEvent e) {
  if (e.isMultiDay) {
    final from =
        '${shortDate(e.date)}${e.start == null ? '' : ' ${e.start!.format()}'}';
    final to =
        '${shortDate(e.endDate!)}${e.end == null ? '' : ' ${e.end!.format()}'}';
    return '$from → $to';
  }
  return [
    if (e.end != null) 'Until ${e.end!.format()}',
    if (e.repeat == Repeat.weekly)
      'Every ${longDate(e.date).split(',').first}'
          '${e.repeatUntil == null ? '' : ' until ${shortDate(e.repeatUntil!)}'}',
  ].join(' · ');
}

/// Bottom sheet for adding an event, or editing [existing].
Future<void> showEventSheet(
    BuildContext context, PhoneStore store, DateTime initialDate,
    {CalendarEvent? existing}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) =>
        EventSheet(store: store, initialDate: initialDate, existing: existing),
  );
}

class EventSheet extends StatefulWidget {
  const EventSheet(
      {super.key,
      required this.store,
      required this.initialDate,
      this.existing,
      this.initialTitle = ''});
  final PhoneStore store;
  final DateTime initialDate;
  final CalendarEvent? existing;
  final String initialTitle;
  @override
  State<EventSheet> createState() => _EventSheetState();
}

class _EventSheetState extends State<EventSheet> {
  late final CalendarEvent? _e = widget.existing;
  late final _title =
      TextEditingController(text: _e?.title ?? widget.initialTitle);
  late DateTime _date = _e?.date ?? widget.initialDate;
  late DateTime? _endDate = _e?.endDate;
  late TimeOfDay? _start = _toTod(_e?.start), _end = _toTod(_e?.end);
  late bool _weekly = _e?.repeat == Repeat.weekly;
  late DateTime? _repeatUntil = _e?.repeatUntil;

  static TimeOfDay? _toTod(TimeOfDayMinutes? t) =>
      t == null ? null : TimeOfDay(hour: t.hour, minute: t.minute);
  TimeOfDayMinutes? _conv(TimeOfDay? t) =>
      t == null ? null : TimeOfDayMinutes.hm(t.hour, t.minute);

  bool get _multiDay => _endDate != null && _endDate!.isAfter(_date);

  Future<DateTime?> _pickDate(DateTime initial, {DateTime? first}) =>
      showDatePicker(
          context: context,
          initialDate: initial,
          firstDate: first ?? DateTime(initial.year - 1),
          lastDate: DateTime(initial.year + 3));

  Future<void> _pickTime(bool start) async {
    final t = await showTimePicker(
        context: context,
        initialTime: (start ? _start : _end) ??
            (start
                ? const TimeOfDay(hour: 9, minute: 0)
                : (_start ?? const TimeOfDay(hour: 10, minute: 0))));
    if (t != null) setState(() => start ? _start = t : _end = t);
  }

  void _save() {
    if (_title.text.trim().isEmpty) return;
    widget.store.saveEvent(
      id: _e?.id,
      title: _title.text.trim(),
      date: _date,
      endDate: _multiDay ? _endDate : null,
      start: _conv(_start),
      end: _conv(_end),
      repeat: _weekly ? Repeat.weekly : Repeat.none,
      repeatUntil: _repeatUntil,
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    String fmt(TimeOfDay? t) =>
        t == null ? 'None' : TimeOfDayMinutes.hm(t.hour, t.minute).format();
    Widget clear(VoidCallback onTap) => IconButton(
        tooltip: 'Clear',
        icon: const Icon(Icons.close, size: 18),
        onPressed: onTap);
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_e == null ? 'Add to the TV calendar' : 'Edit event',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            TextField(
              controller: _title,
              autofocus: _e == null && widget.initialTitle.isEmpty,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                  labelText: 'What',
                  hintText: 'e.g. Dentist',
                  border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: Text(_multiDay ? 'From' : 'Date'),
              trailing: Text(longDate(_date)),
              onTap: () async {
                final d = await _pickDate(_date);
                if (d == null) return;
                setState(() {
                  _date = d;
                  if (_endDate != null && !_endDate!.isAfter(d))
                    _endDate = null;
                });
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.date_range),
              title: const Text('To'),
              subtitle: const Text('For trips and other multi-day entries'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(_multiDay ? longDate(_endDate!) : 'Same day'),
                if (_multiDay) clear(() => setState(() => _endDate = null)),
              ]),
              onTap: () async {
                final d = await _pickDate(
                    _endDate ?? _date.add(const Duration(days: 1)),
                    first: _date);
                if (d != null) setState(() => _endDate = d);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule),
              title: Text(_multiDay ? 'Starts (first day)' : 'Starts'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(fmt(_start)),
                if (_start != null) clear(() => setState(() => _start = null)),
              ]),
              onTap: () => _pickTime(true),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule_outlined),
              title: Text(_multiDay ? 'Ends (last day)' : 'Ends'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(fmt(_end)),
                if (_end != null) clear(() => setState(() => _end = null)),
              ]),
              onTap: () => _pickTime(false),
            ),
            if (!_multiDay) ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.repeat),
                title: const Text('Repeat every week'),
                value: _weekly,
                onChanged: (v) => setState(() => _weekly = v),
              ),
              if (_weekly)
                ListTile(
                  contentPadding: const EdgeInsets.only(left: 40),
                  title: const Text('Repeat until'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(_repeatUntil == null
                        ? 'No end date'
                        : longDate(_repeatUntil!)),
                    if (_repeatUntil != null)
                      clear(() => setState(() => _repeatUntil = null)),
                  ]),
                  onTap: () async {
                    final d = await _pickDate(
                        _repeatUntil ?? _date.add(const Duration(days: 28)),
                        first: _date);
                    if (d != null) setState(() => _repeatUntil = d);
                  },
                ),
            ],
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _save,
              child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(_e == null ? 'Add to calendar' : 'Save changes')),
            ),
            if (_e != null)
              TextButton.icon(
                onPressed: () {
                  widget.store.deleteEvent(_e.id);
                  Navigator.pop(context);
                },
                icon: const Icon(Icons.delete_outline),
                label: Text(_e.repeat == Repeat.weekly
                    ? 'Delete (every week)'
                    : 'Delete'),
              ),
          ],
        ),
      ),
    );
  }
}
