import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// A signed-in LearnLite Firebase account.
class AuthSession {
  const AuthSession({
    required this.uid,
    required this.email,
    required this.idToken,
    required this.refreshToken,
    required this.expiresAt,
  });

  final String uid;
  final String email;
  final String idToken;
  final String refreshToken;
  final DateTime expiresAt;

  /// True when the ID token expires within two minutes.
  bool get needsRefresh =>
      DateTime.now().isAfter(expiresAt.subtract(const Duration(minutes: 2)));
}

class AuthException implements Exception {
  const AuthException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// The password was right but the email is not verified yet. Carries the
/// ID token only so the login screen can resend the verification email; the
/// account is not signed in.
class EmailNotVerifiedException extends AuthException {
  const EmailNotVerifiedException(this.idToken)
      : super('Verify your email before signing in. Open the link Firebase sent '
            'to your inbox, then sign in again.');
  final String idToken;
}

/// Firebase Authentication over its REST API, so the admin runs on Windows,
/// web and mobile without native Firebase plugins. Uses the same accounts as
/// the LearnLite app (project learnlite-f1dd5).
class FirebaseAuthRest {
  FirebaseAuthRest({required this.apiKey, http.Client? client})
      : _client = client ?? http.Client();

  final String apiKey;
  final http.Client _client;

  static const _timeout = Duration(seconds: 20);

  Future<AuthSession> signIn(String email, String password) async {
    final uri = Uri.https(
      'identitytoolkit.googleapis.com',
      '/v1/accounts:signInWithPassword',
      {'key': apiKey},
    );
    final body = await _post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'password': password,
        'returnSecureToken': true,
      }),
    );
    return AuthSession(
      uid: '${body['localId']}',
      email: '${body['email'] ?? email}',
      idToken: '${body['idToken']}',
      refreshToken: '${body['refreshToken']}',
      expiresAt: _expiry(body['expiresIn']),
    );
  }

  /// Whether the account's email is verified. The backend refuses admin
  /// calls from unverified accounts, so sign-in checks this first.
  Future<bool> isEmailVerified(String idToken) async {
    final uri = _identity('accounts:lookup');
    final body = await _post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'idToken': idToken}),
    );
    final users = body['users'];
    return users is List &&
        users.isNotEmpty &&
        users.first is Map &&
        (users.first as Map)['emailVerified'] == true;
  }

  /// Sends Firebase's password-reset email. Firebase answers the same way
  /// whether or not the address has an account.
  Future<void> sendPasswordReset(String email) async {
    await _post(
      _identity('accounts:sendOobCode'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'requestType': 'PASSWORD_RESET', 'email': email}),
    );
  }

  /// Sends the verification email to the account that owns [idToken].
  Future<void> sendEmailVerification(String idToken) async {
    await _post(
      _identity('accounts:sendOobCode'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'requestType': 'VERIFY_EMAIL', 'idToken': idToken}),
    );
  }

  Uri _identity(String method) =>
      Uri.https('identitytoolkit.googleapis.com', '/v1/$method', {'key': apiKey});

  Future<AuthSession> refresh(AuthSession session) async {
    final uri = Uri.https('securetoken.googleapis.com', '/v1/token', {'key': apiKey});
    final body = await _post(uri, body: {
      'grant_type': 'refresh_token',
      'refresh_token': session.refreshToken,
    });
    return AuthSession(
      uid: '${body['user_id'] ?? session.uid}',
      email: session.email,
      idToken: '${body['id_token']}',
      refreshToken: '${body['refresh_token'] ?? session.refreshToken}',
      expiresAt: _expiry(body['expires_in']),
    );
  }

  DateTime _expiry(Object? seconds) => DateTime.now()
      .add(Duration(seconds: int.tryParse('$seconds') ?? 3600));

  Future<Map<String, dynamic>> _post(
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
  }) async {
    final http.Response res;
    try {
      res = await _client.post(uri, headers: headers, body: body).timeout(_timeout);
    } on TimeoutException {
      throw const AuthException('Firebase did not answer in time. Check your internet connection.');
    } on Exception {
      throw const AuthException('Cannot reach Firebase. Check your internet connection.');
    }
    Map<String, dynamic> decoded = const {};
    try {
      final d = jsonDecode(res.body);
      if (d is Map<String, dynamic>) decoded = d;
    } on FormatException {
      // handled below
    }
    if (res.statusCode != 200) {
      final error = decoded['error'];
      final code = error is Map ? '${error['message'] ?? ''}' : '';
      throw AuthException(friendlyError(code));
    }
    return decoded;
  }

  static String friendlyError(String code) {
    if (code.startsWith('EMAIL_NOT_FOUND') ||
        code.startsWith('INVALID_PASSWORD') ||
        code.startsWith('INVALID_LOGIN_CREDENTIALS') ||
        code.startsWith('INVALID_EMAIL')) {
      return 'Wrong email or password.';
    }
    if (code.startsWith('USER_DISABLED')) return 'This account has been disabled.';
    if (code.startsWith('TOO_MANY_ATTEMPTS')) {
      return 'Too many attempts. Wait a few minutes and try again.';
    }
    if (code.startsWith('TOKEN_EXPIRED') || code.startsWith('INVALID_REFRESH_TOKEN')) {
      return 'Your session expired. Sign in again.';
    }
    if (code.contains('API key not valid') || code.startsWith('API_KEY')) {
      return 'The Firebase API key is invalid. Check FIREBASE_API_KEY.';
    }
    if (code.startsWith('OPERATION_NOT_ALLOWED')) {
      return 'Email/password sign-in is disabled in Firebase.';
    }
    if (code.startsWith('MISSING_EMAIL')) return 'Enter your email address first.';
    return code.isEmpty ? 'Sign-in failed. Try again.' : 'Sign-in failed ($code).';
  }
}
