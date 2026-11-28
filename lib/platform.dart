/// Things that differ between the Android app and the web version.
library;

export 'platform_io.dart' if (dart.library.js_interop) 'platform_web.dart';
