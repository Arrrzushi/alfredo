/// Build-time switches. Everything here is empty by default and the app runs
/// without any of it. Pass values with --dart-define, see the README.
abstract final class Config {
  static const geminiKey = String.fromEnvironment('GEMINI_API_KEY');
  static const geminiModel = String.fromEnvironment(
    'GEMINI_MODEL',
    defaultValue: 'gemini-2.5-flash',
  );

  static const firebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const firebaseAppId = String.fromEnvironment('FIREBASE_APP_ID');
  static const firebaseSenderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const firebaseProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const firebaseAuthDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');

  static bool get hasGemini => geminiKey != '';
  static bool get hasFirebase =>
      firebaseApiKey != '' && firebaseAppId != '' && firebaseSenderId != '' && firebaseProjectId != '';
}
