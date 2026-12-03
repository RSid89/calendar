import 'package:calendar_core/calendar_core.dart';
import 'package:flutter/material.dart';

import 'calendar_page.dart' show longDate, shortDate;
import 'google_tasks.dart';
import 'store.dart';

const _orange = Color(0xFFF08A24);
const _late = Color(0xFFC0392B);

int _intervalDays(MaintenanceTask t) => switch (t.unit) {
      IntervalUnit.days => t.every,
      IntervalUnit.weeks => 7 * t.every,
      IntervalUnit.months => 30 * t.every,
      IntervalUnit.years => 365 * t.every,
    };

/// Home maintenance: tasks added here plus everything on Google Tasks.
class MaintenancePage extends StatelessWidget {
  const MaintenancePage({super.key, required this.store});
  final PhoneStore store;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final today = DateTime.now();
    final tasks = visibleMaintenance(store.data.maintenance);
    final due = tasks.where((t) => (daysUntilDue(t, today) ?? 1) <= 0).toList();
    final soon = tasks.where((t) => (daysUntilDue(t, today) ?? 0) > 0).toList();
    final undated = tasks.where((t) => t.due == null).toList();
    Widget heading(String text, Color c) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 4),
          child: Text(text,
              style: TextStyle(color: c, fontWeight: FontWeight.w600)),
        );
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showMaintenanceSheet(context, store),
        icon: const Icon(Icons.add),
        label: const Text('Add task'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await store.sync();
          await store.syncGoogle();
        },
        child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
            children: [
              if (GoogleTasksBridge.available) _GoogleCard(store: store),
              if (tasks.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                      'No maintenance yet. Add things like the furnace filter or '
                      'smoke alarm batteries, or connect Google Tasks.'),
                ),
              if (due.isNotEmpty) heading('Needs doing', scheme.error),
              for (final t in due)
                _TaskCard(store: store, task: t, today: today, showDone: true),
              if (soon.isNotEmpty) heading('Coming up', scheme.primary),
              for (final t in soon)
                _TaskCard(store: store, task: t, today: today),
              if (undated.isNotEmpty)
                heading('No due date', scheme.onSurfaceVariant),
              for (final t in undated)
                _TaskCard(store: store, task: t, today: today),
            ]),
      ),
    );
  }
}

class _GoogleCard extends StatelessWidget {
  const _GoogleCard({required this.store});
  final PhoneStore store;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final synced = store.data.googleSyncedAt;
    String ago(DateTime t) {
      final m = DateTime.now().difference(t).inMinutes;
      return m < 1
          ? 'just now'
          : m < 60
              ? '$m min ago'
              : '${m ~/ 60} h ago';
    }

    final count = store.data.maintenance.where((t) => t.isGoogle).length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(children: [
          Icon(Icons.task_alt, color: scheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Google Tasks',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              Text(
                !GoogleTasksBridge.configured
                    ? 'Not set up in this build yet (see the Google setup guide).'
                    : store.googleError ??
                        (!store.googleLinked
                            ? 'Connect to show every Google Tasks list here and on the TV.'
                            : '${store.googleAccount ?? ''}\n$count tasks · synced ${synced == null ? 'not yet' : ago(synced)}'),
                style: TextStyle(
                    color: store.googleError != null
                        ? scheme.error
                        : scheme.onSurfaceVariant,
                    fontSize: 13),
              ),
            ]),
          ),
          if (GoogleTasksBridge.configured && !store.googleLinked)
            FilledButton(
                onPressed: store.connectGoogle, child: const Text('Connect'))
          else if (store.googleLinked) ...[
            if (store.googleError?.contains('connect again') ?? false)
              FilledButton(
                  onPressed: store.connectGoogle, child: const Text('Connect'))
            else
              IconButton(
                tooltip: 'Sync now',
                onPressed: store.googleBusy ? null : store.syncGoogle,
                icon: store.googleBusy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.sync),
              ),
            PopupMenuButton<String>(
              onSelected: (_) => store.disconnectGoogle(),
              itemBuilder: (_) => [
                const PopupMenuItem(
                    value: 'x', child: Text('Disconnect Google'))
              ],
            ),
          ],
        ]),
      ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard(
      {required this.store,
      required this.task,
      required this.today,
      this.showDone = false});
  final PhoneStore store;
  final MaintenanceTask task;
  final DateTime today;
  final bool showDone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = task;
    final d = daysUntilDue(t, today);
    final c = d == null
        ? scheme.outline
        : d < 0
            ? _late
            : d == 0
                ? _orange
                : scheme.primary;
    final progress = t.every > 0 && d != null
        ? (1 - d / _intervalDays(t)).clamp(0.0, 1.0)
        : null;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => t.isGoogle
            ? _googleInfo(context)
            : showMaintenanceSheet(context, store, existing: t),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(t.isGoogle ? Icons.task_alt : Icons.build,
                  size: 18, color: c),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(t.title,
                      style: Theme.of(context).textTheme.titleMedium)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                    color: c.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(6)),
                child: Text(
                    d != null && d > 0
                        ? dueLabel(t, today, short: true)
                        : dueLabel(t, today),
                    style: TextStyle(
                        color: c, fontWeight: FontWeight.w600, fontSize: 12.5)),
              ),
            ]),
            const SizedBox(height: 4),
            Text([t.repeatText, if (t.notes.isNotEmpty) t.notes].join(' · '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: scheme.onSurfaceVariant)),
            if (progress != null) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 5,
                    color: c,
                    backgroundColor: scheme.surfaceContainerHighest),
              ),
            ],
            if (showDone) ...[
              const SizedBox(height: 8),
              FilledButton.icon(
                  onPressed: () => store.maintenanceDone(t),
                  icon: const Icon(Icons.check),
                  label: const Text('Mark done')),
            ],
          ]),
        ),
      ),
    );
  }

  void _googleInfo(BuildContext context) => showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(task.title),
          content: Text([
            'From Google Tasks${task.listName == null ? '' : ' ("${task.listName}")'}.',
            if (task.due != null) 'Due ${longDate(task.due!)}.',
            if (task.notes.isNotEmpty) task.notes,
            'Repeats and times are set in the Google Tasks app.',
          ].join('\n\n')),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Close')),
            FilledButton(
                onPressed: () {
                  store.maintenanceDone(task);
                  Navigator.pop(ctx);
                },
                child: const Text('Mark done')),
          ],
        ),
      );
}

Future<void> showMaintenanceSheet(BuildContext context, PhoneStore store,
        {MaintenanceTask? existing}) =>
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => MaintenanceSheet(store: store, existing: existing),
    );

class MaintenanceSheet extends StatefulWidget {
  const MaintenanceSheet({super.key, required this.store, this.existing});
  final PhoneStore store;
  final MaintenanceTask? existing;
  @override
  State<MaintenanceSheet> createState() => _MaintenanceSheetState();
}

class _MaintenanceSheetState extends State<MaintenanceSheet> {
  late final MaintenanceTask? _e = widget.existing;
  late final _title = TextEditingController(text: _e?.title ?? '');
  late final _notes = TextEditingController(text: _e?.notes ?? '');
  late final _every = TextEditingController(text: '${_e?.every ?? 3}');
  late bool _repeats = (_e?.every ?? 3) > 0;
  late IntervalUnit _unit = _e?.unit ?? IntervalUnit.months;
  late ScheduleKind _kind = _e?.kind ?? ScheduleKind.fromDone;
  late DateTime? _lastDone = _e?.lastDone;
  late DateTime _due = _e?.due ?? dateOnly(DateTime.now());
  late int _remind = _e?.remindDays ?? 0;
  late bool _popUp = _e?.popUp ?? true;

  int get _n => int.tryParse(_every.text) ?? 0;

  Future<DateTime?> _pick(DateTime initial) => showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(initial.year - 5),
      lastDate: DateTime(initial.year + 10));

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) return;
    widget.store.saveMaintenance(MaintenanceTask(
      id: _e?.id ?? 'm${widget.store.newId()}',
      title: title,
      notes: _notes.text.trim(),
      due: dateOnly(_due),
      every: _repeats ? _n.clamp(1, 999) : 0,
      unit: _unit,
      kind: _kind,
      lastDone: _lastDone,
      remindDays: _remind,
      popUp: _popUp,
    ));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(_e == null ? 'New maintenance task' : 'Edit task',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 14),
              TextField(
                controller: _title,
                autofocus: _e == null,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                    labelText: 'What',
                    hintText: 'e.g. Furnace filter',
                    border: OutlineInputBorder()),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.repeat),
                title: const Text('Repeats'),
                value: _repeats,
                onChanged: (v) => setState(() => _repeats = v),
              ),
              if (_repeats) ...[
                Row(children: [
                  const SizedBox(width: 40),
                  const Text('Every', style: TextStyle(fontSize: 16)),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 60,
                    child: TextField(
                      controller: _every,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                          isDense: true, border: OutlineInputBorder()),
                    ),
                  ),
                  const SizedBox(width: 12),
                  DropdownButton<IntervalUnit>(
                    value: _unit,
                    onChanged: (u) => setState(() => _unit = u ?? _unit),
                    items: [
                      for (final u in IntervalUnit.values)
                        DropdownMenuItem(value: u, child: Text(u.name)),
                    ],
                  ),
                ]),
                const SizedBox(height: 8),
                SegmentedButton<ScheduleKind>(
                  segments: const [
                    ButtonSegment(
                        value: ScheduleKind.fromDone,
                        label: Text('From when done')),
                    ButtonSegment(
                        value: ScheduleKind.fixed, label: Text('Fixed dates')),
                  ],
                  selected: {_kind},
                  onSelectionChanged: (s) => setState(() => _kind = s.first),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.history),
                  title: const Text('Last done'),
                  trailing: Text(
                      _lastDone == null ? 'Not set' : shortDate(_lastDone!)),
                  onTap: () async {
                    final d = await _pick(_lastDone ?? DateTime.now());
                    if (d == null) return;
                    setState(() {
                      _lastDone = d;
                      if (_n > 0)
                        _due =
                            addInterval(d, _n, _unit); // work out the next one
                    });
                  },
                ),
              ],
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event),
                title: const Text('Next due'),
                trailing: Text(longDate(_due),
                    style: TextStyle(
                        color: scheme.primary, fontWeight: FontWeight.w600)),
                onTap: () async {
                  final d = await _pick(_due);
                  if (d != null) setState(() => _due = d);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.notifications_active_outlined),
                title: const Text('Pop up early'),
                trailing: DropdownButton<int>(
                  value: _remind,
                  onChanged: (v) => setState(() => _remind = v ?? 0),
                  items: const [
                    DropdownMenuItem(value: 0, child: Text('On the day')),
                    DropdownMenuItem(value: 1, child: Text('1 day before')),
                    DropdownMenuItem(value: 3, child: Text('3 days before')),
                    DropdownMenuItem(value: 7, child: Text('1 week before')),
                  ],
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.tv),
                title: const Text('Pop up on the TV when due'),
                value: _popUp,
                onChanged: (v) => setState(() => _popUp = v),
              ),
              TextField(
                controller: _notes,
                decoration: const InputDecoration(
                    labelText: 'Notes (size, part number…)',
                    border: OutlineInputBorder()),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: _save,
                child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(_e == null ? 'Add task' : 'Save changes')),
              ),
              if (_e != null) ...[
                TextButton.icon(
                  onPressed: () {
                    widget.store.maintenanceDone(_e);
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.check),
                  label: const Text('Mark done'),
                ),
                TextButton.icon(
                  onPressed: () {
                    widget.store.deleteMaintenance(_e.id);
                    Navigator.pop(context);
                  },
                  icon: Icon(Icons.delete_outline, color: scheme.error),
                  label: Text('Delete', style: TextStyle(color: scheme.error)),
                ),
              ],
            ]),
      ),
    );
  }
}
