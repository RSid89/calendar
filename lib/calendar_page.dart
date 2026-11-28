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
    final dayEvents = eventsOn(store.events, _selected);
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showAddEventSheet(context, store, _selected),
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
              events: store.events,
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
                  leading: SizedBox(
                    width: 64,
                    child: Text(
                      e.start == null ? 'All day' : e.start!.format(),
                      style: TextStyle(
                          color: scheme.primary, fontWeight: FontWeight.w600),
                    ),
                  ),
                  title: Text(e.title),
                  subtitle: Text([
                    if (e.end != null) 'Until ${e.end!.format()}',
                    if (e.repeat == Repeat.weekly)
                      'Every ${longDate(e.date).split(',').first}',
                  ].join(' · ')),
                  trailing: IconButton(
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

/// Bottom sheet for adding an event.
Future<void> showAddEventSheet(
    BuildContext context, PhoneStore store, DateTime initialDate) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => AddEventSheet(store: store, initialDate: initialDate),
  );
}

class AddEventSheet extends StatefulWidget {
  const AddEventSheet(
      {super.key,
      required this.store,
      required this.initialDate,
      this.initialTitle = ''});
  final PhoneStore store;
  final DateTime initialDate;
  final String initialTitle;
  @override
  State<AddEventSheet> createState() => _AddEventSheetState();
}

class _AddEventSheetState extends State<AddEventSheet> {
  late final _title = TextEditingController(text: widget.initialTitle);
  late DateTime _date = widget.initialDate;
  TimeOfDay? _start, _end;
  bool _weekly = false;

  TimeOfDayMinutes? _conv(TimeOfDay? t) =>
      t == null ? null : TimeOfDayMinutes.hm(t.hour, t.minute);

  Future<void> _pickTime(bool start) async {
    final t = await showTimePicker(
        context: context,
        initialTime: (start ? _start : _end) ??
            (start
                ? const TimeOfDay(hour: 9, minute: 0)
                : (_start ?? const TimeOfDay(hour: 10, minute: 0))));
    if (t != null) setState(() => start ? _start = t : _end = t);
  }

  @override
  Widget build(BuildContext context) {
    String fmt(TimeOfDay? t) =>
        t == null ? 'None' : TimeOfDayMinutes.hm(t.hour, t.minute).format();
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Add to the TV calendar',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          TextField(
            controller: _title,
            autofocus: widget.initialTitle.isEmpty,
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
            title: const Text('Date'),
            trailing: Text(longDate(_date)),
            onTap: () async {
              final d = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime(_date.year - 1),
                  lastDate: DateTime(_date.year + 3));
              if (d != null) setState(() => _date = d);
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.schedule),
            title: const Text('Starts'),
            trailing: Text(fmt(_start)),
            onTap: () => _pickTime(true),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.schedule_outlined),
            title: const Text('Ends'),
            trailing: Text(fmt(_end)),
            onTap: () => _pickTime(false),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.repeat),
            title: const Text('Repeat every week'),
            value: _weekly,
            onChanged: (v) => setState(() => _weekly = v),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () {
              if (_title.text.trim().isEmpty) return;
              widget.store.addEvent(
                title: _title.text.trim(),
                date: _date,
                start: _conv(_start),
                end: _conv(_end),
                repeat: _weekly ? Repeat.weekly : Repeat.none,
              );
              Navigator.pop(context);
            },
            child: const Padding(
                padding: EdgeInsets.all(12), child: Text('Add to calendar')),
          ),
        ],
      ),
    );
  }
}
