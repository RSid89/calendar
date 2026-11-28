import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'vizio_api.dart';

void main() => runApp(const VizioRemoteApp());

class VizioRemoteApp extends StatelessWidget {
  const VizioRemoteApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'TV Remote',
        theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
        darkTheme: ThemeData(
            colorSchemeSeed: Colors.indigo,
            brightness: Brightness.dark,
            useMaterial3: true),
        home: const HomePage(),
      );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  SharedPreferences? _prefs;
  VizioTv? _tv; // non-null once paired
  late String _deviceId;
  bool? _isOn;
  bool _busy = false;
  final _ipController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    _deviceId = prefs.getString('deviceId') ??
        'phone-remote-${Random().nextInt(1 << 32).toRadixString(16)}';
    await prefs.setString('deviceId', _deviceId);
    final host = prefs.getString('host');
    final token = prefs.getString('token');
    setState(() {
      _prefs = prefs;
      _ipController.text = host ?? '';
      if (host != null && token != null) {
        _tv = VizioTv(
            host: host, port: prefs.getInt('port') ?? 7345, authToken: token);
      }
    });
    if (_tv != null) _refresh();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pair() => _run(() async {
        final tv = VizioTv(host: _ipController.text.trim());
        await tv.detectPort();
        final challenge = await tv.startPairing(_deviceId, 'Phone Remote');
        final pin = await _askForPin();
        if (pin == null || pin.isEmpty) return;
        final token = await tv.finishPairing(_deviceId, challenge, pin);
        await _prefs!.setString('host', tv.host);
        await _prefs!.setInt('port', tv.port);
        await _prefs!.setString('token', token);
        setState(() => _tv = tv);
        await _refreshState();
      });

  Future<String?> _askForPin() {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Enter the PIN'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: TextInputType.number,
          maxLength: 4,
          decoration:
              const InputDecoration(hintText: 'PIN shown on your TV'),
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

  Future<void> _refreshState() async {
    final on = await _tv!.isOn();
    setState(() => _isOn = on);
  }

  Future<void> _refresh() => _run(_refreshState);

  Future<void> _power(Future<void> Function() cmd) => _run(() async {
        await cmd();
        // Give the TV a moment to change state before asking it.
        await Future.delayed(const Duration(seconds: 2));
        await _refreshState();
      });

  Future<void> _forget() async {
    await _prefs!.remove('token');
    setState(() {
      _tv = null;
      _isOn = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_prefs == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('TV Remote'),
        actions: [
          if (_tv != null)
            IconButton(
                tooltip: 'Forget this TV',
                onPressed: _busy ? null : _forget,
                icon: const Icon(Icons.link_off)),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: _tv == null ? _setupView() : _remoteView(),
        ),
      ),
    );
  }

  Widget _setupView() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Connect to your Vizio TV',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text(
              'Find the TV\'s IP address under Menu > Network > Network '
              'Information. Your phone must be on the same Wi-Fi.'),
          const SizedBox(height: 24),
          TextField(
            controller: _ipController,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
                labelText: 'TV IP address',
                hintText: '192.168.1.50',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy ? null : _pair,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.tv),
            label: const Text('Pair with TV'),
          ),
        ],
      );

  Widget _remoteView() {
    final status = switch (_isOn) {
      true => 'TV is ON',
      false => 'TV is OFF',
      null => 'Status unknown',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(_tv!.host, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(status,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
        const Spacer(),
        Center(
          child: SizedBox(
            width: 160,
            height: 160,
            child: FilledButton(
              style: FilledButton.styleFrom(shape: const CircleBorder()),
              onPressed: _busy ? null : () => _power(_tv!.powerToggle),
              child: const Icon(Icons.power_settings_new, size: 72),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Row(children: [
          Expanded(
              child: OutlinedButton(
                  onPressed: _busy ? null : () => _power(_tv!.powerOn),
                  child: const Text('On'))),
          const SizedBox(width: 16),
          Expanded(
              child: OutlinedButton(
                  onPressed: _busy ? null : () => _power(_tv!.powerOff),
                  child: const Text('Off'))),
        ]),
        const Spacer(),
        TextButton.icon(
            onPressed: _busy ? null : _refresh,
            icon: const Icon(Icons.refresh),
            label: const Text('Refresh status')),
      ],
    );
  }
}
