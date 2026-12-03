import 'package:calendar_core/calendar_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'voice.dart';
import 'wall_calendar.dart';

typedef Listen = Future<String?> Function({String prompt});

String _newId() =>
    'tv${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';

String _shortDate(DateTime d) =>
    '${weekdayNames[d.weekday % 7].substring(0, 3)} ${monthNames[d.month - 1].substring(0, 3)} ${d.day}';

bool _isOk(LogicalKeyboardKey k) =>
    k == LogicalKeyboardKey.select ||
    k == LogicalKeyboardKey.enter ||
    k == LogicalKeyboardKey.numpadEnter ||
    k == LogicalKeyboardKey.gameButtonA;

/// White panel that slides in from the right, with a blue header and a hint
/// line at the bottom.
class _PanelFrame extends StatelessWidget {
  const _PanelFrame(
      {required this.title,
      this.subtitle,
      required this.child,
      required this.hint});
  final String title;
  final Widget? subtitle;
  final Widget child;
  final String hint;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        elevation: 16,
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            color: CalColors.blue,
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 14),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w500)),
              if (subtitle != null) ...[const SizedBox(height: 4), subtitle!],
            ]),
          ),
          Expanded(child: child),
          Container(
            color: const Color(0xFFF1F2F4),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Text(hint,
                textAlign: TextAlign.center,
                style: const TextStyle(color: CalColors.pencil, fontSize: 13)),
          ),
        ]),
      );
}

/// One focusable row in a panel.
class _Row extends StatelessWidget {
  const _Row(
      {required this.selected,
      required this.child,
      this.leading,
      this.trailing});
  final bool selected;
  final Widget child;
  final Widget? leading, trailing;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFF1E3) : null,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
              color: selected ? CalColors.focus : Colors.transparent,
              width: 2.5),
        ),
        child: DefaultTextStyle(
          style: const TextStyle(color: CalColors.ink, fontSize: 17),
          child: Row(children: [
            if (leading != null) ...[leading!, const SizedBox(width: 12)],
            Expanded(child: child),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          ]),
        ),
      );
}

/// "◀ value ▶" shown for rows changed with left/right.
Widget _stepper(String value, bool selected) =>
    Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.chevron_left,
          size: 22, color: selected ? CalColors.focus : Colors.transparent),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w500)),
      Icon(Icons.chevron_right,
          size: 22, color: selected ? CalColors.focus : Colors.transparent),
    ]);

// ---------------------------------------------------------------------------
// Day panel: the day's entries, and the add/edit form.

enum _F { what, speak, from, to, starts, ends, repeat, until, save, delete }

class DayPanel extends StatefulWidget {
  const DayPanel({
    super.key,
    required this.day,
    required this.events,
    required this.onOps,
    required this.onChangeDay,
    required this.onClose,
    this.weather,
    this.listen = listenForSpeech,
  });

  final DateTime day;
  final List<CalendarEvent> events;
  final DayWeather? weather;
  final void Function(List<Map<String, Object?>> ops) onOps;
  final void Function(int days) onChangeDay;
  final VoidCallback onClose;
  final Listen listen;
  static const Listen defaultListen = listenForSpeech;

  @override
  State<DayPanel> createState() => DayPanelState();
}

class DayPanelState extends State<DayPanel> {
  @override
  void initState() {
    super.initState();
    // Take the remote's keys as soon as the panel slides in.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _root.requestFocus();
    });
  }

  final _root = FocusNode(debugLabel: 'day panel');
  final _textFocus = FocusNode(debugLabel: 'entry title');
  final _title = TextEditingController();
  int _listIndex = 0;

  // Form state (null _formFor = list mode).
  bool _form = false;
  CalendarEvent? _editing;
  late DateTime _from;
  DateTime? _to, _until;
  TimeOfDayMinutes? _start, _end;
  bool _weekly = false;
  _F _row = _F.what;
  bool _typing = false;
  String? _message;

  List<CalendarEvent> get _dayEvents => eventsOn(widget.events, widget.day);

  @override
  void didUpdateWidget(DayPanel old) {
    super.didUpdateWidget(old);
    if (old.day != widget.day) _listIndex = 0;
    _listIndex = _listIndex.clamp(0, _dayEvents.length);
  }

  @override
  void dispose() {
    _root.dispose();
    _textFocus.dispose();
    _title.dispose();
    super.dispose();
  }

  /// Back button: leaves typing, then the form, then closes the panel.
  void back() {
    if (_typing) return _stopTyping();
    if (_form) {
      setState(() => _form = false);
      return;
    }
    widget.onClose();
  }

  void _openForm(CalendarEvent? e) {
    setState(() {
      _form = true;
      _editing = e;
      _title.text = e?.title ?? '';
      _from = e?.date ?? widget.day;
      _to = e?.endDate;
      _start = e?.start;
      _end = e?.end;
      _weekly = e?.repeat == Repeat.weekly;
      _until = e?.repeatUntil;
      _row = _F.what;
      _message = null;
    });
  }

  List<_F> get _rows {
    final multi = _to != null && _to!.isAfter(_from);
    return [
      _F.what,
      _F.speak,
      _F.from,
      _F.to,
      _F.starts,
      _F.ends,
      if (!multi) _F.repeat,
      if (!multi && _weekly) _F.until,
      _F.save,
      if (_editing != null) _F.delete,
    ];
  }

  void _applyQuickTime() {
    if (_start != null) return;
    final q = parseQuickEntry(_title.text);
    if (q.start != null) {
      _start = q.start;
      _end ??= q.end;
      _title.text = q.title;
    }
  }

  void _startTyping() {
    setState(() => _typing = true);
    _textFocus.requestFocus();
  }

  void _stopTyping() {
    setState(() {
      _typing = false;
      _applyQuickTime();
    });
    _root.requestFocus();
  }

  Future<void> _speak() async {
    try {
      final said =
          await widget.listen(prompt: 'Say the entry, e.g. "Dentist at 3pm"');
      if (said == null || said.trim().isEmpty || !mounted) return;
      setState(() {
        _title.text = sentenceCase(said.trim());
        _applyQuickTime();
        _message = null;
      });
    } on VoiceUnavailable {
      if (mounted) {
        setState(() => _message =
            "Voice isn't available here. Use the keyboard's mic key instead.");
      }
    }
  }

  void _save() {
    _applyQuickTime();
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() {
        _message = 'Add what it is first.';
        _row = _F.what;
      });
      return;
    }
    final multi = _to != null && _to!.isAfter(_from);
    widget.onOps([
      Ops.addEvent(CalendarEvent(
        id: _editing?.id ?? _newId(),
        date: dateOnly(_from),
        endDate: multi ? _to : null,
        title: title,
        start: _start,
        end: _end,
        repeat: !multi && _weekly ? Repeat.weekly : Repeat.none,
        repeatUntil: !multi && _weekly ? _until : null,
      ))
    ]);
    setState(() => _form = false);
  }

  void _adjust(int dir) {
    setState(() {
      switch (_row) {
        case _F.from:
          _from = _from.add(Duration(days: dir));
          if (_to != null && !_to!.isAfter(_from)) _to = null;
        case _F.to:
          final next = (_to ?? _from).add(Duration(days: dir));
          _to = next.isAfter(_from) ? next : null;
        case _F.starts:
          _start = _stepTime(_start, dir, const TimeOfDayMinutes.hm(9, 0));
        case _F.ends:
          _end = _stepTime(
              _end,
              dir,
              _start == null
                  ? const TimeOfDayMinutes.hm(10, 0)
                  : TimeOfDayMinutes(
                      (_start!.minutes + 60).clamp(0, 23 * 60 + 45)));
        case _F.repeat:
          _weekly = dir > 0;
        case _F.until:
          final next = (_until ?? _from.add(const Duration(days: 21)))
              .add(Duration(days: 7 * dir));
          _until = next.isBefore(_from) ? null : next;
        default:
      }
    });
  }

  static TimeOfDayMinutes? _stepTime(
      TimeOfDayMinutes? t, int dir, TimeOfDayMinutes first) {
    if (t == null) return dir > 0 ? first : null;
    final m = t.minutes + 15 * dir;
    if (m < 0) return null;
    return TimeOfDayMinutes(m.clamp(0, 23 * 60 + 45));
  }

  void _activate() {
    switch (_row) {
      case _F.what:
        _startTyping();
      case _F.speak:
        _speak();
      case _F.repeat:
        setState(() => _weekly = !_weekly);
      case _F.save:
        _save();
      case _F.delete:
        widget.onOps([Ops.deleteEvent(_editing!.id)]);
        setState(() => _form = false);
      default:
        _adjust(1);
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent)
      return KeyEventResult.ignored;
    final k = event.logicalKey;
    if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.goBack) {
      back();
      return KeyEventResult.handled;
    }
    if (!_form) {
      final count = _dayEvents.length + 1;
      if (k == LogicalKeyboardKey.arrowUp) {
        setState(() {
          _listIndex = (_listIndex - 1).clamp(0, count - 1);
          _message = null;
        });
      } else if (k == LogicalKeyboardKey.arrowDown) {
        setState(() {
          _listIndex = (_listIndex + 1).clamp(0, count - 1);
          _message = null;
        });
      } else if (k == LogicalKeyboardKey.arrowLeft) {
        widget.onChangeDay(-1);
      } else if (k == LogicalKeyboardKey.arrowRight) {
        widget.onChangeDay(1);
      } else if (_isOk(k) && event is KeyDownEvent) {
        final picked = _listIndex == 0 ? null : _dayEvents[_listIndex - 1];
        if (picked?.source != null) {
          setState(() => _message =
              'From "${picked!.source}". Change it in that calendar.');
        } else {
          _openForm(picked);
        }
      } else {
        return KeyEventResult.ignored;
      }
      return KeyEventResult.handled;
    }
    final rows = _rows;
    final i = rows.indexOf(_row).clamp(0, rows.length - 1);
    if (k == LogicalKeyboardKey.arrowUp) {
      setState(() => _row = rows[(i - 1).clamp(0, rows.length - 1)]);
    } else if (k == LogicalKeyboardKey.arrowDown) {
      setState(() => _row = rows[(i + 1).clamp(0, rows.length - 1)]);
    } else if (k == LogicalKeyboardKey.arrowLeft) {
      _adjust(-1);
    } else if (k == LogicalKeyboardKey.arrowRight) {
      _adjust(1);
    } else if (_isOk(k) && event is KeyDownEvent) {
      _activate();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.day;
    final w = widget.weather;
    return Focus(
      focusNode: _root,
      autofocus: true,
      onKeyEvent: _onKey,
      child: _PanelFrame(
        title: _form
            ? (_editing == null ? 'New entry' : 'Edit entry')
            : '${weekdayNames[d.weekday % 7]}, ${monthNames[d.month - 1]} ${d.day}',
        subtitle: !_form && w != null
            ? Row(children: [
                WeatherIcon(w.sky, size: 18, onDark: true),
                const SizedBox(width: 6),
                Text('High ${w.high}°  Low ${w.low}°',
                    style: const TextStyle(color: Colors.white, fontSize: 15)),
              ])
            : null,
        hint: _form
            ? (_typing
                ? 'Type with the on-screen keyboard (it has a mic key) · Done or ↓ to finish'
                : '↑ ↓ move · ◀ ▶ change · OK select · BACK cancel')
            : '↑ ↓ choose · OK open · ◀ ▶ other days · BACK close',
        child: _form ? _buildForm() : _buildList(),
      ),
    );
  }

  Widget _buildList() {
    final events = _dayEvents;
    return ListView(
        padding: const EdgeInsets.symmetric(vertical: 10),
        children: [
          _Row(
            selected: _listIndex == 0,
            leading:
                const Icon(Icons.add_circle_outline, color: CalColors.blue),
            child: const Text('Add entry',
                style: TextStyle(fontWeight: FontWeight.w500)),
          ),
          if (events.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('Nothing on this day yet.',
                  style: TextStyle(color: CalColors.pencil, fontSize: 16)),
            ),
          for (var i = 0; i < events.length; i++)
            _Row(
              selected: _listIndex == i + 1,
              leading: SizedBox(
                width: 76,
                child: Text(
                  events[i].isMultiDay
                      ? 'Trip'
                      : (events[i].start?.format() ?? 'All day'),
                  style: const TextStyle(
                      color: CalColors.blue,
                      fontWeight: FontWeight.w600,
                      fontSize: 16),
                ),
              ),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(events[i].title),
                    if (_describe(events[i]).isNotEmpty)
                      Text(_describe(events[i]),
                          style: const TextStyle(
                              color: CalColors.pencil, fontSize: 13)),
                  ]),
            ),
        ]);
  }

  static String _describe(CalendarEvent e) {
    final from = e.source == null ? '' : 'From ${e.source}';
    final rest = _describeTime(e);
    return [if (from.isNotEmpty) from, if (rest.isNotEmpty) rest].join(' · ');
  }

  static String _describeTime(CalendarEvent e) {
    if (e.isMultiDay) {
      return '${_shortDate(e.date)}${e.start == null ? '' : ' ${e.start!.format()}'} → '
          '${_shortDate(e.endDate!)}${e.end == null ? '' : ' ${e.end!.format()}'}';
    }
    return [
      if (e.end != null) 'Until ${e.end!.format()}',
      if (e.repeat == Repeat.weekly)
        'Every ${weekdayNames[e.date.weekday % 7]}${e.repeatUntil == null ? '' : ' until ${_shortDate(e.repeatUntil!)}'}',
    ].join(' · ');
  }

  Widget _buildForm() {
    final multi = _to != null && _to!.isAfter(_from);
    Widget row(_F f, String label, Widget value, {IconData? icon}) => _Row(
          selected: _row == f,
          leading: Icon(icon, color: CalColors.pencil, size: 22),
          trailing: value,
          child: Text(label),
        );
    return ListView(
        padding: const EdgeInsets.symmetric(vertical: 10),
        children: [
          _Row(
            selected: _row == _F.what,
            leading: const Icon(Icons.edit_outlined,
                color: CalColors.pencil, size: 22),
            child: Focus(
              // While typing, ↑/↓ finish typing and move between rows.
              onKeyEvent: (node, event) {
                if (_typing &&
                    event is KeyDownEvent &&
                    (event.logicalKey == LogicalKeyboardKey.arrowDown ||
                        event.logicalKey == LogicalKeyboardKey.arrowUp)) {
                  _stopTyping();
                  if (event.logicalKey == LogicalKeyboardKey.arrowDown)
                    setState(() => _row = _F.speak);
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: TextField(
                controller: _title,
                focusNode: _textFocus,
                readOnly: !_typing,
                showCursor: _typing,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _stopTyping(),
                style: const TextStyle(fontSize: 18, color: CalColors.ink),
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: _row == _F.what
                      ? 'Press OK to type, e.g. "Dentist 3pm"'
                      : 'What',
                ),
              ),
            ),
          ),
          row(_F.speak, 'Speak instead', const SizedBox(),
              icon: Icons.mic_none),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 4),
              child: Text(_message!,
                  style:
                      const TextStyle(color: Color(0xFFB3261E), fontSize: 14)),
            ),
          row(_F.from, multi ? 'From' : 'Date',
              _stepper(_shortDate(_from), _row == _F.from),
              icon: Icons.event),
          row(_F.to, 'To',
              _stepper(multi ? _shortDate(_to!) : 'Same day', _row == _F.to),
              icon: Icons.date_range),
          row(_F.starts, multi ? 'Starts (first day)' : 'Starts',
              _stepper(_start?.format() ?? 'None', _row == _F.starts),
              icon: Icons.schedule),
          row(_F.ends, multi ? 'Ends (last day)' : 'Ends',
              _stepper(_end?.format() ?? 'None', _row == _F.ends),
              icon: Icons.schedule_outlined),
          if (!multi)
            row(
                _F.repeat,
                'Repeat every week',
                Switch(
                    value: _weekly,
                    onChanged: (v) => setState(() => _weekly = v)),
                icon: Icons.repeat),
          if (!multi && _weekly)
            row(
                _F.until,
                'Repeat until',
                _stepper(_until == null ? 'No end' : _shortDate(_until!),
                    _row == _F.until),
                icon: Icons.event_repeat),
          const SizedBox(height: 8),
          _Row(
            selected: _row == _F.save,
            leading: const Icon(Icons.check_circle, color: CalColors.blue),
            child: Text(_editing == null ? 'Add to calendar' : 'Save changes',
                style: const TextStyle(
                    fontWeight: FontWeight.w600, color: CalColors.blue)),
          ),
          if (_editing != null)
            _Row(
              selected: _row == _F.delete,
              leading:
                  const Icon(Icons.delete_outline, color: Color(0xFFB3261E)),
              child: Text(
                  _editing!.repeat == Repeat.weekly
                      ? 'Delete (every week)'
                      : 'Delete',
                  style: const TextStyle(color: Color(0xFFB3261E))),
            ),
        ]);
  }
}

// ---------------------------------------------------------------------------
// Notes: add a note, or confirm deleting one.

enum _N { text, speak, save }

class NotePanel extends StatefulWidget {
  const NotePanel.add(
      {super.key,
      required this.onOps,
      required this.onClose,
      this.listen = listenForSpeech})
      : deleting = null;
  const NotePanel.delete(NoteItem note,
      {super.key,
      required this.onOps,
      required this.onClose,
      this.listen = listenForSpeech})
      : deleting = note;

  final NoteItem? deleting;
  final void Function(List<Map<String, Object?>> ops) onOps;
  final VoidCallback onClose;
  final Listen listen;
  static const Listen defaultListen = listenForSpeech;

  @override
  State<NotePanel> createState() => NotePanelState();
}

class NotePanelState extends State<NotePanel> {
  @override
  void initState() {
    super.initState();
    // Take the remote's keys as soon as the panel slides in.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _root.requestFocus();
    });
  }

  final _root = FocusNode(debugLabel: 'note panel');
  final _textFocus = FocusNode(debugLabel: 'note text');
  final _text = TextEditingController();
  _N _row = _N.text;
  bool _typing = false, _confirm = true;
  String? _message;

  @override
  void dispose() {
    _root.dispose();
    _textFocus.dispose();
    _text.dispose();
    super.dispose();
  }

  void back() {
    if (_typing) {
      _stopTyping();
    } else {
      widget.onClose();
    }
  }

  void _stopTyping() {
    setState(() => _typing = false);
    _root.requestFocus();
  }

  void _save() {
    final t = _text.text.trim();
    if (t.isEmpty) {
      setState(() => _message = 'Type or say the note first.');
      return;
    }
    widget.onOps([Ops.addNote(NoteItem(id: _newId(), text: sentenceCase(t)))]);
    widget.onClose();
  }

  Future<void> _speak() async {
    try {
      final said = await widget.listen(prompt: 'Say the note');
      if (said == null || said.trim().isEmpty || !mounted) return;
      setState(() {
        _text.text = sentenceCase(said.trim());
        _row = _N.save;
        _message = null;
      });
    } on VoiceUnavailable {
      if (mounted)
        setState(() => _message =
            "Voice isn't available here. Use the keyboard's mic key instead.");
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent)
      return KeyEventResult.ignored;
    final k = event.logicalKey;
    if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.goBack) {
      back();
      return KeyEventResult.handled;
    }
    final del = widget.deleting;
    if (del != null) {
      if (k == LogicalKeyboardKey.arrowUp ||
          k == LogicalKeyboardKey.arrowDown) {
        setState(() => _confirm = !_confirm);
      } else if (_isOk(k) && event is KeyDownEvent) {
        if (_confirm) widget.onOps([Ops.deleteNote(del.id)]);
        widget.onClose();
      } else {
        return KeyEventResult.ignored;
      }
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowUp) {
      setState(() => _row = _N.values[(_row.index - 1).clamp(0, 2)]);
    } else if (k == LogicalKeyboardKey.arrowDown) {
      setState(() => _row = _N.values[(_row.index + 1).clamp(0, 2)]);
    } else if (_isOk(k) && event is KeyDownEvent) {
      switch (_row) {
        case _N.text:
          setState(() => _typing = true);
          _textFocus.requestFocus();
        case _N.speak:
          _speak();
        case _N.save:
          _save();
      }
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final del = widget.deleting;
    return Focus(
      focusNode: _root,
      autofocus: true,
      onKeyEvent: _onKey,
      child: _PanelFrame(
        title: del == null ? 'Add a note' : 'Delete note?',
        hint: del != null
            ? '↑ ↓ choose · OK confirm · BACK cancel'
            : _typing
                ? 'Type with the on-screen keyboard (it has a mic key) · Done or ↓ to finish'
                : '↑ ↓ move · OK select · BACK cancel',
        child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 10),
            children: [
              if (del != null) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(28, 12, 28, 16),
                  child: Text('"${del.text}"',
                      style:
                          const TextStyle(fontSize: 20, color: CalColors.ink)),
                ),
                _Row(
                  selected: _confirm,
                  leading: const Icon(Icons.delete_outline,
                      color: Color(0xFFB3261E)),
                  child: const Text('Delete',
                      style: TextStyle(color: Color(0xFFB3261E))),
                ),
                _Row(
                    selected: !_confirm,
                    leading: const Icon(Icons.close),
                    child: const Text('Keep it')),
              ] else ...[
                _Row(
                  selected: _row == _N.text,
                  leading: const Icon(Icons.edit_outlined,
                      color: CalColors.pencil, size: 22),
                  child: Focus(
                    onKeyEvent: (node, event) {
                      if (_typing &&
                          event is KeyDownEvent &&
                          event.logicalKey == LogicalKeyboardKey.arrowDown) {
                        _stopTyping();
                        setState(() => _row = _N.speak);
                        return KeyEventResult.handled;
                      }
                      return KeyEventResult.ignored;
                    },
                    child: TextField(
                      controller: _text,
                      focusNode: _textFocus,
                      readOnly: !_typing,
                      showCursor: _typing,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) {
                        _stopTyping();
                        setState(() => _row = _N.save);
                      },
                      style:
                          const TextStyle(fontSize: 18, color: CalColors.ink),
                      decoration: const InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          hintText: 'Press OK to type'),
                    ),
                  ),
                ),
                _Row(
                    selected: _row == _N.speak,
                    leading:
                        const Icon(Icons.mic_none, color: CalColors.pencil),
                    child: const Text('Speak instead')),
                if (_message != null)
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 28, vertical: 4),
                    child: Text(_message!,
                        style: const TextStyle(
                            color: Color(0xFFB3261E), fontSize: 14)),
                  ),
                const SizedBox(height: 8),
                _Row(
                  selected: _row == _N.save,
                  leading:
                      const Icon(Icons.check_circle, color: CalColors.blue),
                  child: const Text('Add to notes',
                      style: TextStyle(
                          fontWeight: FontWeight.w600, color: CalColors.blue)),
                ),
              ],
            ]),
      ),
    );
  }
}
