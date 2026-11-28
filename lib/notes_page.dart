import 'package:flutter/material.dart';

import 'store.dart';

/// The NOTES list shown on the right side of the TV.
class NotesPage extends StatefulWidget {
  const NotesPage({super.key, required this.store});
  final PhoneStore store;
  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  final _input = TextEditingController();

  void _add() {
    final t = _input.text.trim();
    if (t.isEmpty) return;
    widget.store.addNote(t);
    _input.clear();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final scheme = Theme.of(context).colorScheme;
    final open = store.notes.where((n) => !n.done).length;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            controller: _input,
            textCapitalization: TextCapitalization.sentences,
            onSubmitted: (_) => _add(),
            decoration: InputDecoration(
              hintText: 'Add to notes…',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton.filled(
                  onPressed: _add, icon: const Icon(Icons.add)),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            Text('$open to get · ${store.notes.length - open} done',
                style: TextStyle(color: scheme.onSurfaceVariant)),
            const Spacer(),
            TextButton.icon(
              onPressed:
                  store.notes.any((n) => n.done) ? store.clearDone : null,
              icon: const Icon(Icons.cleaning_services_outlined, size: 18),
              label: const Text('Clear crossed off'),
            ),
          ]),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: store.sync,
            child: ListView(
              children: [
                for (final n in store.notes)
                  Dismissible(
                    key: ValueKey(n.id),
                    direction: DismissDirection.endToStart,
                    onDismissed: (_) => store.deleteNote(n.id),
                    background: Container(
                      color: scheme.errorContainer,
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 24),
                      child: Icon(Icons.delete, color: scheme.onErrorContainer),
                    ),
                    child: CheckboxListTile(
                      controlAffinity: ListTileControlAffinity.leading,
                      value: n.done,
                      onChanged: (_) => store.toggleNote(n.id),
                      title: Text(
                        n.text,
                        style: TextStyle(
                          decoration:
                              n.done ? TextDecoration.lineThrough : null,
                          color: n.done ? scheme.onSurfaceVariant : null,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
