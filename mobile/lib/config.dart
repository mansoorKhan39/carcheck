/// Server address. The app talks to the deployed backend on Vercel, so nothing has to run on your laptop.
/// To use a local backend instead, run with:  --dart-define=API_BASE=http://localhost:4000/api/v1
const String kApiBase = String.fromEnvironment(
  'API_BASE',
  defaultValue: 'https://backend-tau-six-16.vercel.app/api/v1',
);

/// Fonts are bundled in assets/fonts (Montserrat), so this flag is no longer used.
/// If the fonts ever give trouble, set this to false and the app uses the normal system font.
const bool kUseGoogleFonts = true;
