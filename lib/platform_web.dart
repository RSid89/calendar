import 'found_tv.dart';

const isWebVersion = true;
const deviceName = 'iPhone / browser';

/// The web version is served by the TV itself, so the TV is where it came from.
({String host, int port})? get servedByTv =>
    Uri.base.host.isEmpty ? null : (host: Uri.base.host, port: Uri.base.port);

Future<bool> requestLocalNetwork() async => true;

Future<List<FoundTv>> discoverTvs({Duration wait = Duration.zero}) async =>
    const [];
