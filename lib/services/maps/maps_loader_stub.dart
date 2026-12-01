import 'dart:io' show Platform;

/// Android는 AndroidManifest의 키를 쓴다 (build.gradle.kts가 env.json 값을 넣는다).
/// iOS는 아직 키를 설정하지 않아 지도를 보여주지 않는다.
Future<bool> ensureMapsReady(String key) async => Platform.isAndroid;
