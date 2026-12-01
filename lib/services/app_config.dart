/// 빌드할 때 `--dart-define-from-file=env.json`으로 전달되는 설정값.
abstract final class AppConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  static const isSupabaseConfigured =
      supabaseUrl != '' && supabasePublishableKey != '';

  /// 일정표 지도 표시용 Google Maps 키 (선택). 웹 주소와 Android 앱으로 제한한 키를 쓴다.
  /// 장소 검색 키(GOOGLE_MAPS_API_KEY)와는 다른 키다. 그 키는 Supabase Secrets에만 둔다.
  static const googleMapsKey = String.fromEnvironment('GOOGLE_MAPS_KEY');
}
