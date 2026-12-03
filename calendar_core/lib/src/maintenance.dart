/// Home maintenance tasks: ones added in the app (with their own repeat
/// rules) and ones synced from Google Tasks.
library;

import 'models.dart';

enum IntervalUnit { days, weeks, months, years }

enum ScheduleKind {
  /// Next due date counts from when it was actually done.
  fromDone,

  /// Fixed dates (e.g. every Apr 15), whenever it was done.
  fixed,
}

DateTime addInterval(DateTime d, int n, IntervalUnit unit) {
  switch (unit) {
    case IntervalUnit.days:
      return DateTime(d.year, d.month, d.day + n);
    case IntervalUnit.weeks:
      return DateTime(d.year, d.month, d.day + 7 * n);
    case IntervalUnit.months:
    case IntervalUnit.years:
      final months = unit == IntervalUnit.months ? n : 12 * n;
      final first = DateTime(d.year, d.month + months, 1);
      final day = d.day.clamp(1, daysInMonth(first.year, first.month));
      return DateTime(first.year, first.month, day);
  }
}

String _ymd(DateTime d) => '${d.year}-${d.month}-${d.day}';
DateTime? _date(Object? s) {
  if (s is! String || s.isEmpty) return null;
  final p = s.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

class MaintenanceTask {
  const MaintenanceTask({
    required this.id,
    required this.title,
    this.notes = '',
    this.due,
    this.every = 0,
    this.unit = IntervalUnit.months,
    this.kind = ScheduleKind.fromDone,
    this.lastDone,
    this.remindDays = 0,
    this.popUp = true,
    this.listName,
    this.googleListId,
    this.googleTaskId,
    this.doneRequested = false,
  });

  final String id;
  final String title;
  final String notes;

  /// Next due date (date only). Google tasks may have none.
  final DateTime? due;

  /// Repeat every [every] [unit]s; 0 = once.
  final int every;
  final IntervalUnit unit;
  final ScheduleKind kind;
  final DateTime? lastDone;

  /// Show the TV pop-up this many days before it is due.
  final int remindDays;
  final bool popUp;

  /// Google Tasks: which list and task it came from.
  final String? listName, googleListId, googleTaskId;

  /// Google Tasks: marked done here, waiting for the phone to tick it off in
  /// Google. Hidden meanwhile.
  final bool doneRequested;

  bool get isGoogle => googleTaskId != null;

  String get repeatText {
    if (isGoogle)
      return listName == null ? 'Google Tasks' : 'Google Tasks · $listName';
    if (every == 0) return 'Once';
    final u = unit.name.substring(0, unit.name.length - 1);
    return every == 1 ? 'Every $u' : 'Every $every ${unit.name}';
  }

  /// When it is next due after being done on [doneOn]; null if it doesn't repeat.
  DateTime? nextDueAfter(DateTime doneOn) {
    if (every <= 0) return null;
    final done = dateOnly(doneOn);
    if (kind == ScheduleKind.fromDone || due == null)
      return addInterval(done, every, unit);
    var next = addInterval(due!, every, unit);
    while (!next.isAfter(done)) {
      next = addInterval(next, every, unit);
    }
    return next;
  }

  MaintenanceTask copyWith(
          {DateTime? due, DateTime? lastDone, bool? doneRequested}) =>
      MaintenanceTask(
        id: id,
        title: title,
        notes: notes,
        due: due ?? this.due,
        every: every,
        unit: unit,
        kind: kind,
        lastDone: lastDone ?? this.lastDone,
        remindDays: remindDays,
        popUp: popUp,
        listName: listName,
        googleListId: googleListId,
        googleTaskId: googleTaskId,
        doneRequested: doneRequested ?? this.doneRequested,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'notes': notes,
        'due': due == null ? null : _ymd(due!),
        'every': every,
        'unit': unit.name,
        'kind': kind.name,
        'lastDone': lastDone == null ? null : _ymd(lastDone!),
        'remindDays': remindDays,
        'popUp': popUp,
        'listName': listName,
        'googleListId': googleListId,
        'googleTaskId': googleTaskId,
        'doneRequested': doneRequested,
      };

  factory MaintenanceTask.fromJson(Map<String, Object?> j) => MaintenanceTask(
        id: j['id'] as String,
        title: j['title'] as String? ?? '',
        notes: j['notes'] as String? ?? '',
        due: _date(j['due']),
        every: (j['every'] as num?)?.toInt() ?? 0,
        unit: IntervalUnit.values.asNameMap()[j['unit']] ?? IntervalUnit.months,
        kind:
            ScheduleKind.values.asNameMap()[j['kind']] ?? ScheduleKind.fromDone,
        lastDone: _date(j['lastDone']),
        remindDays: (j['remindDays'] as num?)?.toInt() ?? 0,
        popUp: j['popUp'] != false,
        listName: j['listName'] as String?,
        googleListId: j['googleListId'] as String?,
        googleTaskId: j['googleTaskId'] as String?,
        doneRequested: j['doneRequested'] == true,
      );
}

/// Days until due (negative = late); null if it has no date.
int? daysUntilDue(MaintenanceTask t, DateTime today) =>
    t.due == null ? null : t.due!.difference(dateOnly(today)).inDays.round();

/// "2 days late", "Due today", "Due tomorrow", "Due in 3 days", "Sat", "Dec 15".
String dueLabel(MaintenanceTask t, DateTime today, {bool short = false}) {
  final d = daysUntilDue(t, today);
  if (d == null) return 'No date';
  if (d < 0) return d == -1 ? '1 day late' : '${-d} days late';
  if (d == 0) return short ? 'Today' : 'Due today';
  if (d == 1) return short ? 'Tomorrow' : 'Due tomorrow';
  if (!short) return 'Due in $d days';
  const wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const mo = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec'
  ];
  if (d < 7) return wd[t.due!.weekday - 1];
  return '${mo[t.due!.month - 1]} ${t.due!.day}';
}

/// Tasks to show, soonest first (late ones first, undated last).
List<MaintenanceTask> visibleMaintenance(List<MaintenanceTask> all) {
  final list = all.where((t) => !t.doneRequested).toList()
    ..sort((a, b) {
      if (a.due == null || b.due == null) {
        return a.due == null
            ? (b.due == null ? a.title.compareTo(b.title) : 1)
            : -1;
      }
      return a.due!.compareTo(b.due!);
    });
  return list;
}

/// Tasks the TV should pop up today: due (or within their early reminder),
/// pop-up on, and not snoozed past today.
List<MaintenanceTask> popUpsFor(
    List<MaintenanceTask> all, Map<String, DateTime> snoozed, DateTime now) {
  final today = dateOnly(now);
  return visibleMaintenance(all).where((t) {
    if (!t.popUp || t.due == null) return false;
    final until = snoozed[t.id];
    if (until != null && until.isAfter(today)) return false;
    return daysUntilDue(t, today)! <= t.remindDays;
  }).toList();
}

/// Reads Google Tasks API responses (tasks.list) into maintenance tasks.
/// Only the date of a Google due date is used (Google doesn't share the time).
List<MaintenanceTask> parseGoogleTasks(
    String listId, String listName, Map<String, Object?> json) {
  final items = (json['items'] as List?)?.cast<Map>() ?? const [];
  return [
    for (final t in items)
      if (t['status'] != 'completed' &&
          t['deleted'] != true &&
          t['hidden'] != true &&
          (t['title'] as String? ?? '').trim().isNotEmpty)
        MaintenanceTask(
          id: 'g:${t['id']}',
          title: (t['title'] as String).trim(),
          notes: (t['notes'] as String? ?? '').trim(),
          due: t['due'] is String
              ? _date((t['due'] as String).substring(0, 10))
              : null,
          listName: listName,
          googleListId: listId,
          googleTaskId: t['id'] as String,
          popUp: true,
        ),
  ];
}
