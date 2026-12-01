import '../app_config.dart';
import 'maps_loader_stub.dart'
    if (dart.library.js_interop) 'maps_loader_web.dart'
    as platform;

/// 지도를 그릴 수 있는지. 웹에서는 처음 부를 때 Maps JavaScript API를 불러온다.
/// 키가 없거나 지원하지 않는 기기(iOS, 데스크톱)면 false.
Future<bool> ensureMapsReady() {
  if (AppConfig.googleMapsKey.isEmpty) return Future.value(false);
  return platform.ensureMapsReady(AppConfig.googleMapsKey);
}
