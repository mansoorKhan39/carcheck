/// Server address. Change it when you run, without editing code:
///   Android emulator:           --dart-define=API_BASE=http://10.0.2.2:4000/api/v1
///   Chrome on this laptop (default): http://localhost:4000/api/v1
///   Real phone on the same WiFi: --dart-define=API_BASE=http://192.168.x.x:4000/api/v1
const String kApiBase = String.fromEnvironment(
  'API_BASE',
  defaultValue: 'http://localhost:4000/api/v1',
);

/// Fonts come from the google_fonts package (needs internet the first time; it caches them).
/// If the fonts ever give trouble, set this to false and the app uses the normal system font.
const bool kUseGoogleFonts = true;
