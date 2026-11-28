/// Connection settings for the LearnLite backend and its Firebase project.
///
/// Values come from `--dart-define` at build/run time, for example:
///
/// ```
/// flutter run -d windows \
///   --dart-define=FIREBASE_API_KEY=<web API key of learnlite-f1dd5> \
///   --dart-define=LEARNLITE_API_BASE_URL=http://127.0.0.1:8000
/// ```
class LearnLiteConfig {
  const LearnLiteConfig({
    required this.apiBaseUrl,
    required this.firebaseApiKey,
    this.firebaseProjectId = expectedProjectId,
  });

  factory LearnLiteConfig.fromEnvironment() => const LearnLiteConfig(
        apiBaseUrl: String.fromEnvironment(
          'LEARNLITE_API_BASE_URL',
          defaultValue: 'http://127.0.0.1:8000',
        ),
        // Web/client key of learnlite-f1dd5 (same one the LearnLite app ships
        // in google-services.json). Not committed: pass it with
        // --dart-define=FIREBASE_API_KEY=<key>.
        firebaseApiKey: String.fromEnvironment(
          'FIREBASE_API_KEY',
          defaultValue: '',
        ),
        firebaseProjectId: String.fromEnvironment(
          'FIREBASE_PROJECT_ID',
          defaultValue: expectedProjectId,
        ),
      );

  /// The Firebase project LearnLite accounts live in.
  static const expectedProjectId = 'learnlite-f1dd5';

  final String apiBaseUrl;
  final String firebaseApiKey;
  final String firebaseProjectId;

  /// Base URL without a trailing slash.
  String get normalizedBaseUrl => apiBaseUrl.endsWith('/')
      ? apiBaseUrl.substring(0, apiBaseUrl.length - 1)
      : apiBaseUrl;

  /// A message explaining what is missing, or null when ready to sign in.
  String? get configurationError {
    if (firebaseProjectId != expectedProjectId) {
      return 'FIREBASE_PROJECT_ID must be $expectedProjectId (LearnLite).';
    }
    if (firebaseApiKey.isEmpty) {
      return 'FIREBASE_API_KEY is not set. Run the admin with '
          '--dart-define=FIREBASE_API_KEY=<web API key from Firebase Console '
          '> Project settings > General>.';
    }
    final uri = Uri.tryParse(apiBaseUrl);
    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https')) || uri.host.isEmpty) {
      return 'LEARNLITE_API_BASE_URL must be an http(s) address, for example http://127.0.0.1:8000.';
    }
    return null;
  }
}
