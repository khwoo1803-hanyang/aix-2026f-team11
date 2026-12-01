import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

Future<bool>? _loading;

/// Maps JavaScript API 스크립트를 한 번만 붙이고, 다 불러올 때까지 기다린다.
Future<bool> ensureMapsReady(String key) {
  return _loading ??= _load(key);
}

Future<bool> _load(String key) {
  final done = Completer<bool>();
  final script = web.HTMLScriptElement()
    ..src =
        'https://maps.googleapis.com/maps/api/js'
        '?key=${Uri.encodeQueryComponent(key)}&language=ko&region=KR'
    ..async = true;
  script.onload = ((web.Event _) => done.complete(true)).toJS;
  script.onerror = ((web.Event _) {
    _loading = null;
    done.complete(false);
  }).toJS;
  web.document.head!.append(script);
  return done.future;
}
