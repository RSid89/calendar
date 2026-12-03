import 'dart:async';

import 'package:calendar_core/calendar_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'forecast_source.dart';
import 'maintenance_card.dart';
import 'panels.dart';
import 'tv_store.dart';
import 'wall_calendar.dart';

enum _Panel { day, addNote, deleteNote }

/// The TV screen: the wall calendar plus remote control.
///
/// Arrows move a highlight around the days (→ from Saturday goes into the
/// notes). OK on a day slides in its panel; OK on a note crosses it off and
/// holding OK deletes it. ⏪ ⏩ / channel buttons flip months. BACK closes
/// panels, then returns to today. After 5 idle minutes everything resets.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({
    super.key,
    required this.store,
    required this.weather,
    required this.pairingCode,
    this.listen,
    this.clock = DateTime.now,
  });

  final TvStore store;
  final ForecastSource weather;
  final ValueListenable<String?> pairingCode;
  final Listen? listen;
  final DateTime Function() clock;

  @override
  State<CalendarScreen> createState() => CalendarScreenState();
}

class CalendarScreenState extends State<CalendarScreen> {
  late DateTime _now = widget.clock();
  late DateTime _sel = dateOnly(_now);
  int? _noteFocus; // null: on the calendar; 0: "Add note"; 1..: notes
  bool _remoteActive = false; // show the highlight only while in use
  _Panel? _panel;
  NoteItem? _noteToDelete;
  final _dayKey = GlobalKey<DayPanelState>();
  final _noteKey = GlobalKey<NotePanelState>();
  final _focus = FocusNode(debugLabel: 'calendar');
  final _cardKey = GlobalKey<MaintenanceCardState>();
  bool _cardShowing = false;
  Timer? _tick, _idle;
  bool _okDown = false, _okLong = false;

  DateTime get selectedDay => _sel;
  int? get noteFocus => _noteFocus;
  bool get panelOpen => _panel != null;

  bool get _panelOnLeft =>
      _panel == _Panel.day && _noteFocus == null && _sel.weekday % 7 >= 5;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 20), (_) {
      final n = widget.clock();
      if (n.minute != _now.minute) {
        setState(() {
          if (!_remoteActive && dateOnly(n) != dateOnly(_now))
            _sel = dateOnly(n);
          _now = n;
        });
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _idle?.cancel();
    _focus.dispose();
    super.dispose();
  }

  void _touch() {
    _remoteActive = true;
    _idle?.cancel();
    _idle = Timer(const Duration(minutes: 5), _reset);
  }

  void _reset() {
    if (!mounted) return;
    setState(() {
      _panel = null;
      _noteFocus = null;
      _sel = dateOnly(widget.clock());
      _remoteActive = false;
    });
    _focus.requestFocus();
  }

  void _closePanel() {
    setState(() => _panel = null);
    _focus.requestFocus();
  }

  void _apply(List<Map<String, Object?>> ops) => widget.store.apply(ops);

  /// Maintenance pop-ups due now (style A corner card).
  List<MaintenanceTask> dueTasks(CalendarData data) {
    final due = popUpsFor(data.maintenance, data.snoozed, _now);
    final showing = due.isNotEmpty;
    if (showing != _cardShowing) {
      _cardShowing = showing;
      if (!showing) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _panel == null) _focus.requestFocus();
        });
      }
    }
    return due;
  }

  void _maintenanceAction(Map<String, Object?> op) {
    _apply([op]);
  }

  void _moveDays(int days) =>
      setState(() => _sel = DateTime(_sel.year, _sel.month, _sel.day + days));

  void _moveMonths(int months) => setState(() {
        final y = _sel.year, m = _sel.month + months;
        _sel = DateTime(
            y,
            m,
            _sel.day.clamp(
                1, daysInMonth(DateTime(y, m).year, DateTime(y, m).month)));
      });

  void _ok({required bool long}) {
    final notes = widget.store.data.notes;
    final nf = _noteFocus;
    if (nf == null) {
      setState(() => _panel = _Panel.day);
    } else if (nf == 0) {
      setState(() => _panel = _Panel.addNote);
    } else if (nf - 1 < notes.length) {
      final note = notes[nf - 1];
      if (long) {
        setState(() {
          _noteToDelete = note;
          _panel = _Panel.deleteNote;
        });
      } else {
        _apply([Ops.setNoteDone(note.id, !note.done)]);
      }
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (_panel != null) return KeyEventResult.ignored;
    final k = event.logicalKey;
    final isOk = k == LogicalKeyboardKey.select ||
        k == LogicalKeyboardKey.enter ||
        k == LogicalKeyboardKey.numpadEnter ||
        k == LogicalKeyboardKey.gameButtonA;
    if (isOk) {
      _touch();
      if (event is KeyDownEvent) {
        _okDown = true;
        _okLong = false;
      } else if (event is KeyRepeatEvent && _okDown && !_okLong) {
        _okLong = true; // held down
        _ok(long: true);
      } else if (event is KeyUpEvent) {
        if (_okDown && !_okLong) _ok(long: false);
        _okDown = false;
      }
      return KeyEventResult.handled;
    }
    if (event is! KeyDownEvent && event is! KeyRepeatEvent)
      return KeyEventResult.ignored;
    final wasActive = _remoteActive;
    _touch();
    if (!wasActive && _noteFocus == null) {
      // First press just shows the highlight on today.
      setState(() => _sel = dateOnly(widget.clock()));
      if (k == LogicalKeyboardKey.arrowLeft ||
          k == LogicalKeyboardKey.arrowRight ||
          k == LogicalKeyboardKey.arrowUp ||
          k == LogicalKeyboardKey.arrowDown) {
        return KeyEventResult.handled;
      }
    }
    final notesCount = widget.store.data.notes.length;
    final nf = _noteFocus;
    if (nf != null) {
      if (k == LogicalKeyboardKey.arrowUp) {
        setState(() => _noteFocus = (nf - 1).clamp(0, notesCount));
      } else if (k == LogicalKeyboardKey.arrowDown) {
        setState(() => _noteFocus = (nf + 1).clamp(0, notesCount));
      } else if (k == LogicalKeyboardKey.arrowLeft) {
        setState(() => _noteFocus = null);
      } else {
        return KeyEventResult.ignored;
      }
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowLeft) {
      _moveDays(-1);
    } else if (k == LogicalKeyboardKey.arrowRight) {
      if (_sel.weekday == DateTime.saturday) {
        setState(() => _noteFocus = 0);
      } else {
        _moveDays(1);
      }
    } else if (k == LogicalKeyboardKey.arrowUp) {
      _moveDays(-7);
    } else if (k == LogicalKeyboardKey.arrowDown) {
      _moveDays(7);
    } else if (k == LogicalKeyboardKey.mediaRewind ||
        k == LogicalKeyboardKey.channelDown ||
        k == LogicalKeyboardKey.pageUp) {
      _moveMonths(-1);
    } else if (k == LogicalKeyboardKey.mediaFastForward ||
        k == LogicalKeyboardKey.channelUp ||
        k == LogicalKeyboardKey.pageDown) {
      _moveMonths(1);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  /// BACK: close panels, leave the notes, go back to today, then exit.
  void handleBack() {
    _touch();
    if (_panel == null && _cardShowing && _cardKey.currentState != null) {
      _cardKey.currentState!.back();
      return;
    }
    if (_panel == _Panel.day) {
      final p = _dayKey.currentState;
      p == null ? _closePanel() : p.back();
      return;
    }
    if (_panel != null) {
      final p = _noteKey.currentState;
      p == null ? _closePanel() : p.back();
      return;
    }
    if (_noteFocus != null) {
      setState(() => _noteFocus = null);
      return;
    }
    final today = dateOnly(widget.clock());
    if (_sel != today) {
      setState(() => _sel = today);
      return;
    }
    SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final panelW = width * 0.36;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) handleBack();
      },
      child: Scaffold(
        body: Focus(
          focusNode: _focus,
          autofocus: true,
          onKeyEvent: _onKey,
          child: ListenableBuilder(
            listenable: Listenable.merge(
                [widget.store, widget.weather, widget.pairingCode]),
            builder: (context, _) {
              final data = widget.store.data;
              final code = widget.pairingCode.value;
              final forecast = widget.weather.forecast;
              final listen = widget.listen;
              return Stack(children: [
                Positioned.fill(
                  child: WallCalendar(
                    month: DateTime(_sel.year, _sel.month),
                    now: _now,
                    events: data.allEvents,
                    notes: data.notes,
                    maintenance: data.maintenance,
                    weather: forecast.days,
                    current: forecast.current,
                    selectedDay: _remoteActive ? _sel : null,
                    notesFocus: _noteFocus,
                    emptyHint: widget.store.phones.isEmpty
                        ? 'Open Calendar App on your phone to add events and notes, or press → from Saturday to add one here.'
                        : null,
                  ),
                ),
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  top: 0,
                  bottom: 0,
                  width: panelW,
                  // Slides in from the right, or from the left for Friday and
                  // Saturday so the highlighted day stays visible.
                  left: _panelOnLeft
                      ? (_panel == null ? -panelW - 24 : 0)
                      : (_panel == null ? width + 24 : width - panelW),
                  child: switch (_panel) {
                    _Panel.day => DayPanel(
                        key: _dayKey,
                        day: _sel,
                        events: data.allEvents,
                        weather: forecast.days[_sel],
                        onOps: _apply,
                        onChangeDay: _moveDays,
                        onClose: _closePanel,
                        listen: listen ?? DayPanel.defaultListen,
                      ),
                    _Panel.addNote => NotePanel.add(
                        key: _noteKey,
                        onOps: _apply,
                        onClose: _closePanel,
                        listen: listen ?? NotePanel.defaultListen,
                      ),
                    _Panel.deleteNote => NotePanel.delete(
                        _noteToDelete!,
                        key: _noteKey,
                        onOps: _apply,
                        onClose: _closePanel,
                      ),
                    null => const SizedBox(),
                  },
                ),
                if (_panel == null && dueTasks(data).isNotEmpty)
                  Positioned(
                    right: width * 0.2 + 18,
                    bottom: 18,
                    width: 360,
                    child: MaintenanceCard(
                      key: _cardKey,
                      tasks: dueTasks(data),
                      now: _now,
                      onDone: (t) => _maintenanceAction(
                          Ops.maintenanceDone(t.id, widget.clock())),
                      onSnooze: (t) {
                        final n = widget.clock();
                        _maintenanceAction(Ops.snoozeMaintenance(
                            t.id, DateTime(n.year, n.month, n.day + 1)));
                      },
                      onAddToNotes: (t) => _apply([
                        Ops.addNote(NoteItem(
                            id:
                                'tv${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}',
                            text: t.notes.isEmpty
                                ? t.title
                                : '${t.title} (${t.notes})'))
                      ]),
                    ),
                  ),
                if (code != null) PairingOverlay(code: code),
              ]);
            },
          ),
        ),
      ),
    );
  }
}
