/// Build-time switches. Everything here is empty by default and the app runs
/// without any of it. Pass values with --dart-define, see the README.
///
/// There is no AI key here on purpose. A key inside an app can be read by
/// anyone who has the app. It lives on the server in server/, or on the device
/// of the person who pasted it in.
abstract final class Config {
  /// Address of the server function, such as /api/ask or https://example.workers.dev/api/ask.
  static const aiServer = String.fromEnvironment('ALFREDO_SERVER');

  static const firebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const firebaseAppId = String.fromEnvironment('FIREBASE_APP_ID');
  static const firebaseSenderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const firebaseProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const firebaseAuthDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');

  static bool get hasFirebase =>
      firebaseApiKey != '' && firebaseAppId != '' && firebaseSenderId != '' && firebaseProjectId != '';
}
