/// Google Tasks sync (Android app only; the web version can't sign in).
library;

export 'google_tasks_io.dart'
    if (dart.library.js_interop) 'google_tasks_web.dart';
