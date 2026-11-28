import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// What is kept on the device so a still-valid admin session can be resumed
/// after the app restarts. Restoring never trusts this record on its own:
/// the Firebase refresh token is exchanged for a new ID token, and the
/// backend must accept the session secret (GET /admin/session) before the
/// dashboard opens. Roles and permissions are never stored; they are
/// always loaded from the server.
class StoredAdminSession {
  const StoredAdminSession({
    required this.uid,
    required this.email,
    required this.refreshToken,
    required this.sessionSecret,
    required this.sessionId,
    required this.startedAt,
    required this.expiresAt,
    required this.idleTimeout,
    required this.lastActivity,
  });

  static const _version = 1;

  final String uid;
  final String email;
  final String refreshToken;
  final String sessionSecret;
  final String sessionId;
  final DateTime startedAt;
  final DateTime expiresAt;
  final Duration idleTimeout;
  final DateTime lastActivity;

  StoredAdminSession withActivity(DateTime t) => StoredAdminSession(
        uid: uid,
        email: email,
        refreshToken: refreshToken,
        sessionSecret: sessionSecret,
        sessionId: sessionId,
        startedAt: startedAt,
        expiresAt: expiresAt,
        idleTimeout: idleTimeout,
        lastActivity: t,
      );

  String encode() => jsonEncode({
        'v': _version,
        'uid': uid,
        'email': email,
        'refresh_token': refreshToken,
        'session_secret': sessionSecret,
        'session_id': sessionId,
        'started_at': startedAt.toUtc().toIso8601String(),
        'expires_at': expiresAt.toUtc().toIso8601String(),
        'idle_minutes': idleTimeout.inMinutes,
        'last_activity': lastActivity.toUtc().toIso8601String(),
      });

  /// Null for anything unreadable, from another version, or incomplete.
  static StoredAdminSession? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final j = jsonDecode(raw);
      if (j is! Map || j['v'] != _version) return null;
      String s(String k) {
        final v = j[k];
        if (v is! String || v.isEmpty) throw const FormatException();
        return v;
      }

      return StoredAdminSession(
        uid: s('uid'),
        email: s('email'),
        refreshToken: s('refresh_token'),
        sessionSecret: s('session_secret'),
        sessionId: s('session_id'),
        startedAt: DateTime.parse(s('started_at')).toLocal(),
        expiresAt: DateTime.parse(s('expires_at')).toLocal(),
        idleTimeout: Duration(minutes: (j['idle_minutes'] as num).toInt()),
        lastActivity: DateTime.parse(s('last_activity')).toLocal(),
      );
    } catch (_) {
      return null;
    }
  }
}

/// Device storage for [StoredAdminSession].
abstract class SessionVault {
  Future<StoredAdminSession?> read();
  Future<void> write(StoredAdminSession session);
  Future<void> clear();
}

/// Platform secure storage: Windows Credential Manager / DPAPI, Android
/// Keystore, iOS/macOS Keychain, Linux libsecret. On the web it is
/// encrypted with WebCrypto but lives in the browser profile, like the
/// Firebase JS SDK's own refresh token.
class SecureSessionVault implements SessionVault {
  SecureSessionVault([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'learnlite_admin_session';
  final FlutterSecureStorage _storage;

  @override
  Future<StoredAdminSession?> read() async => StoredAdminSession.decode(await _storage.read(key: _key));

  @override
  Future<void> write(StoredAdminSession session) => _storage.write(key: _key, value: session.encode());

  @override
  Future<void> clear() => _storage.delete(key: _key);
}

/// In-memory vault: for tests, and as the stand-in when nothing may be kept.
class MemorySessionVault implements SessionVault {
  MemorySessionVault([this._value]);

  String? _value;

  /// The raw stored record (tests inspect it).
  String? get raw => _value;

  @override
  Future<StoredAdminSession?> read() async => StoredAdminSession.decode(_value);

  @override
  Future<void> write(StoredAdminSession session) async => _value = session.encode();

  @override
  Future<void> clear() async => _value = null;
}
