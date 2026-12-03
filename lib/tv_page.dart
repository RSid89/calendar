import 'package:calendar_core/calendar_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'store.dart';

/// Pairing with the TV, and TV-side settings (weather town).
class TvPage extends StatelessWidget {
  const TvPage({super.key, required this.store});
  final PhoneStore store;

  @override
  Widget build(BuildContext context) =>
      store.paired ? _PairedView(store: store) : _PairView(store: store);
}

class _PairView extends StatefulWidget {
  const _PairView({required this.store});
  final PhoneStore store;
  @override
  State<_PairView> createState() => _PairViewState();
}

class _PairViewState extends State<_PairView> {
  List<FoundTv>? _found;
  bool _searching = false, _busy = false;
  final _manual = TextEditingController();

  final _invite = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (!isWebVersion) _search();
  }

  Future<void> _pairInvite() async {
    final host = widget.store.host;
    if (host == null || _invite.text.trim().isEmpty) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.store
          .pairWithInvite(host, _invite.text, port: widget.store.port);
      messenger.showSnackBar(const SnackBar(
          content: Text('Paired! You can add events and notes now.')));
    } on TvException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _webView(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Pair with your TV',
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        const Text('Enter the invite code from a phone that is already paired '
            '(Calendar App > TV > Add another phone).'),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _invite,
              textCapitalization: TextCapitalization.characters,
              autocorrect: false,
              maxLength: 6,
              onSubmitted: (_) => _pairInvite(),
              style: const TextStyle(fontSize: 22, letterSpacing: 6),
              decoration: const InputDecoration(
                  labelText: 'Invite code',
                  counterText: '',
                  border: OutlineInputBorder()),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
              onPressed: _busy ? null : _pairInvite, child: const Text('Pair')),
        ]),
        const SizedBox(height: 32),
        Text('Near the TV?', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 4),
        Text('You can also pair with a code shown on the TV screen.',
            style: TextStyle(color: scheme.onSurfaceVariant)),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _busy || widget.store.host == null
              ? null
              : () => _pair(widget.store.host!),
          icon: const Icon(Icons.tv),
          label: const Text('Show a code on the TV'),
        ),
      ],
    );
  }

  Future<void> _search() async {
    setState(() => _searching = true);
    try {
      final tvs = await discoverTvs();
      if (mounted) setState(() => _found = tvs);
    } catch (_) {
      if (mounted) setState(() => _found = const []);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _pair(String host) async {
    if (host.trim().isEmpty) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final client =
          await widget.store.startPairing(host, port: widget.store.port);
      if (!mounted) return;
      final code = await _askCode(context);
      if (code == null) return;
      await widget.store.finishPairing(client, code);
      messenger.showSnackBar(const SnackBar(
          content: Text('Paired! Your changes now show on the TV.')));
    } on TvException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isWebVersion) return _webView(context);
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Pair with your TV',
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        const Text(
            'Open Calendar App on the TV and make sure your phone is on the same Wi-Fi.'),
        const SizedBox(height: 16),
        Row(children: [
          Text('TVs on this Wi-Fi',
              style: Theme.of(context).textTheme.titleSmall),
          const Spacer(),
          if (_searching)
            const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2))
          else
            TextButton.icon(
                onPressed: _search,
                icon: const Icon(Icons.refresh),
                label: const Text('Search again')),
        ]),
        if (_found != null && _found!.isEmpty && !_searching)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
                "No TV found yet. Check the TV is showing Calendar App, or type its address below.",
                style: TextStyle(color: scheme.onSurfaceVariant)),
          ),
        for (final tv in _found ?? const <FoundTv>[])
          Card(
            child: ListTile(
              leading: Icon(Icons.tv, color: scheme.primary),
              title: Text(tv.name),
              subtitle: Text(tv.host),
              trailing: FilledButton(
                  onPressed: _busy ? null : () => _pair(tv.host),
                  child: const Text('Pair')),
            ),
          ),
        const SizedBox(height: 24),
        Text('Or enter the TV\'s address',
            style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _manual,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                  hintText: 'e.g. 10.0.0.45', border: OutlineInputBorder()),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.tonal(
              onPressed: _busy ? null : () => _pair(_manual.text),
              child: const Text('Pair')),
        ]),
        const SizedBox(height: 8),
        Text(
            'On the Streamer: Settings > System > About > Network shows its address.',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
      ],
    );
  }
}

Future<String?> _askCode(BuildContext context) {
  final c = TextEditingController();
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      title: const Text('Enter the code on the TV'),
      content: TextField(
        controller: c,
        autofocus: true,
        maxLength: 4,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 28, letterSpacing: 12),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: const Text('Pair')),
      ],
    ),
  );
}

class _PairedView extends StatefulWidget {
  const _PairedView({required this.store});
  final PhoneStore store;
  @override
  State<_PairedView> createState() => _PairedViewState();
}

class _PairedViewState extends State<_PairedView> {
  late final _place = TextEditingController(text: widget.store.data.place);

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final scheme = Theme.of(context).colorScheme;
    final status = switch (store.link) {
      Link.connected => 'Connected · changes show on the TV right away',
      Link.connecting => 'Connecting…',
      Link.offline => store.pending.isEmpty
          ? "Can't reach the TV right now"
          : "Can't reach the TV · ${store.pending.length} change(s) will be sent when it's back",
      Link.notPaired => 'Not paired',
    };
    final resolved = store.data.placeResolved;
    return RefreshIndicator(
      onRefresh: store.sync,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                Icon(Icons.tv, size: 40, color: scheme.primary),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(store.tvName,
                            style: Theme.of(context).textTheme.titleMedium),
                        Text(status,
                            style: TextStyle(color: scheme.onSurfaceVariant)),
                        if (store.host != null)
                          Text(store.host!,
                              style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 12)),
                      ]),
                ),
                IconButton(
                    tooltip: 'Try again',
                    onPressed: store.sync,
                    icon: const Icon(Icons.sync)),
              ]),
            ),
          ),
          const SizedBox(height: 24),
          Text('Weather', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          TextField(
            controller: _place,
            textCapitalization: TextCapitalization.words,
            onSubmitted: store.setPlace,
            decoration: InputDecoration(
              labelText: 'Town and province',
              hintText: 'e.g. Guelph, ON',
              prefixIcon: const Icon(Icons.place_outlined),
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                  icon: const Icon(Icons.check),
                  onPressed: () => store.setPlace(_place.text)),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            store.data.place.isEmpty
                ? 'Set a town to show daily highs and lows (°C) on the TV.'
                : resolved.isEmpty
                    ? 'The TV is looking up "${store.data.place}"…'
                    : 'Showing weather for $resolved',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 24),
          Text('Subscribed calendars',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
              'School, sports or holiday calendars (webcal or .ics links). They show on the TV but are changed at their source.',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13)),
          for (final sub in store.data.subscriptions)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_note_outlined),
              title: Text(sub.name),
              subtitle: Text(
                  store.data.subscriptionStatus[sub.id] ??
                      'Waiting for the TV to download it…',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
              trailing: IconButton(
                tooltip: 'Remove',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => store.removeSubscription(sub.id),
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _addSubscription(context, store),
              icon: const Icon(Icons.add_link),
              label: const Text('Add a calendar link'),
            ),
          ),
          const SizedBox(height: 16),
          Text('Screen', style: Theme.of(context).textTheme.titleMedium),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.wb_twilight),
            title: const Text('Keep the calendar on screen'),
            subtitle: Text(store.data.keepAwake
                ? 'The screensaver never comes on while the calendar is open.'
                : "The Streamer's screensaver comes on after it's idle. Press any remote button to get back to the calendar."),
            value: store.data.keepAwake,
            onChanged: store.setKeepAwake,
          ),
          const SizedBox(height: 16),
          FilledButton.tonalIcon(
            onPressed: store.link == Link.connected
                ? () => _invite(context, store)
                : null,
            icon: const Icon(Icons.person_add_alt),
            label: const Text('Add another phone (e.g. an iPhone)'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Forget this TV?'),
                content: const Text(
                    'Events and notes stay on the TV. You can pair again any time.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        store.forgetTv();
                      },
                      child: const Text('Forget')),
                ],
              ),
            ),
            icon: const Icon(Icons.link_off),
            label: const Text('Forget TV / pair again'),
          ),
        ],
      ),
    );
  }
}

Future<void> _invite(BuildContext context, PhoneStore store) async {
  final messenger = ScaffoldMessenger.of(context);
  String code;
  try {
    code = await store.createInvite();
  } on TvException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
    return;
  }
  if (!context.mounted) return;
  final address = 'http://${store.host}:${store.port}';
  final message = 'Calendar App for your phone:\n'
      '1. On our home Wi-Fi, open $address in Safari\n'
      '2. Tap Share > Add to Home Screen\n'
      '3. Open Calendar App from the Home Screen, go to TV, and enter the invite code $code';
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Add another phone'),
      content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('On the other phone (on your home Wi-Fi):'),
            const SizedBox(height: 8),
            Text('1. Open $address in Safari or Chrome'),
            const Text('2. Share > Add to Home Screen'),
            const Text(
                '3. Open Calendar App from the Home Screen, go to TV, enter:'),
            const SizedBox(height: 12),
            Center(
              child: SelectableText(code,
                  style: const TextStyle(
                      fontSize: 34,
                      letterSpacing: 8,
                      fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: 8),
            const Text('The code works once, for 24 hours.',
                style: TextStyle(fontSize: 12)),
          ]),
      actions: [
        TextButton.icon(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: message));
            messenger.showSnackBar(const SnackBar(
                content: Text('Copied. Paste it into a text message.')));
          },
          icon: const Icon(Icons.copy),
          label: const Text('Copy instructions'),
        ),
        FilledButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('Done')),
      ],
    ),
  );
}

Future<void> _addSubscription(BuildContext context, PhoneStore store) {
  final url = TextEditingController();
  final name = TextEditingController();
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Add a calendar link'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(
          controller: url,
          autofocus: true,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
              labelText: 'Link',
              hintText: 'webcal://… or https://….ics',
              border: OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: name,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
              labelText: 'Name',
              hintText: 'e.g. School',
              border: OutlineInputBorder()),
        ),
        const SizedBox(height: 8),
        const Text(
            'Google Calendar: Settings > your calendar > "Secret address in iCal format". '
            'iPhone/iCloud: share the calendar as a Public Calendar and copy the link.',
            style: TextStyle(fontSize: 12)),
      ]),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            if (url.text.trim().isEmpty) return;
            store.addSubscription(url.text, name.text);
            Navigator.pop(ctx);
          },
          child: const Text('Add'),
        ),
      ],
    ),
  );
}
