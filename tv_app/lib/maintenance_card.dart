import 'package:calendar_core/calendar_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'wall_calendar.dart';

const _late = Color(0xFFC0392B);

/// Pop-up "A": a corner card for maintenance that's due.
///
/// ◀ ▶ choose Done / Snooze / Add to notes, OK presses it, ↑ ↓ switch between
/// due tasks, BACK snoozes the one showing. Snooze only hides it on the TV
/// until tomorrow.
class MaintenanceCard extends StatefulWidget {
  const MaintenanceCard({
    super.key,
    required this.tasks,
    required this.now,
    required this.onDone,
    required this.onSnooze,
    required this.onAddToNotes,
  });

  final List<MaintenanceTask> tasks;
  final DateTime now;
  final void Function(MaintenanceTask) onDone, onSnooze, onAddToNotes;

  @override
  State<MaintenanceCard> createState() => MaintenanceCardState();
}

class MaintenanceCardState extends State<MaintenanceCard> {
  final _focus = FocusNode(debugLabel: 'maintenance card');
  int _index = 0, _button = 0;
  final _added = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  MaintenanceTask get _task =>
      widget.tasks[_index.clamp(0, widget.tasks.length - 1)];

  void back() => widget.onSnooze(_task);

  void _press() {
    final t = _task;
    switch (_button) {
      case 0:
        widget.onDone(t);
      case 1:
        widget.onSnooze(t);
      case 2:
        if (_added.add(t.id)) widget.onAddToNotes(t);
        setState(() {});
    }
    _button = 0;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent)
      return KeyEventResult.ignored;
    final k = event.logicalKey;
    final n = widget.tasks.length;
    if (k == LogicalKeyboardKey.arrowLeft) {
      setState(() => _button = (_button - 1).clamp(0, 2));
    } else if (k == LogicalKeyboardKey.arrowRight) {
      setState(() => _button = (_button + 1).clamp(0, 2));
    } else if (k == LogicalKeyboardKey.arrowUp) {
      setState(() => _index = (_index - 1 + n) % n);
    } else if (k == LogicalKeyboardKey.arrowDown) {
      setState(() => _index = (_index + 1) % n);
    } else if (k == LogicalKeyboardKey.escape ||
        k == LogicalKeyboardKey.goBack) {
      back();
    } else if ((k == LogicalKeyboardKey.select ||
            k == LogicalKeyboardKey.enter ||
            k == LogicalKeyboardKey.numpadEnter ||
            k == LogicalKeyboardKey.gameButtonA) &&
        event is KeyDownEvent) {
      _press();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final t = _task;
    final d = daysUntilDue(t, widget.now) ?? 0;
    final header = d < 0
        ? 'Maintenance overdue'
        : d == 0
            ? 'Maintenance due today'
            : 'Maintenance coming up';
    Widget button(int i, String label, IconData icon, {bool primary = false}) {
      final focused = _button == i;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: primary ? CalColors.blue : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
              color: focused ? CalColors.focus : const Color(0xFFD5D8DD),
              width: focused ? 3 : 1),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: primary ? Colors.white : CalColors.ink),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(
                  fontSize: 13.5,
                  color: primary ? Colors.white : CalColors.ink,
                  fontWeight: FontWeight.w500)),
        ]),
      );
    }

    final details = [
      t.repeatText,
      if (!t.isGoogle && t.lastDone != null)
        'last done ${monthNames[t.lastDone!.month - 1].substring(0, 3)} ${t.lastDone!.day}',
    ].join(' · ');
    return Focus(
      focusNode: _focus,
      onKeyEvent: _onKey,
      child: Material(
        elevation: 14,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: d < 0 ? _late : CalColors.focus,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Row(children: [
                  const Icon(Icons.build, color: Colors.white, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(header,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w600)),
                  ),
                  if (widget.tasks.length > 1)
                    Text('${_index + 1} of ${widget.tasks.length}  ↑↓',
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 12)),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 22,
                              color: CalColors.ink,
                              fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text(dueLabel(t, widget.now),
                          style: TextStyle(
                              color: d < 0 ? _late : CalColors.ink,
                              fontSize: 14,
                              fontWeight: FontWeight.w600)),
                      Text(details,
                          style: const TextStyle(
                              color: CalColors.pencil, fontSize: 13)),
                      if (t.notes.isNotEmpty)
                        Text(t.notes,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: CalColors.pencil, fontSize: 13)),
                      const SizedBox(height: 12),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        button(0, 'Done', Icons.check, primary: true),
                        button(1, 'Snooze 1 day', Icons.snooze),
                        button(
                            2,
                            _added.contains(t.id) ? 'Added ✓' : 'Add to notes',
                            Icons.playlist_add),
                      ]),
                    ]),
              ),
            ]),
      ),
    );
  }
}
