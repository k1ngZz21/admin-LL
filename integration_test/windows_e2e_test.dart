// TEMPORARY real-device check on Windows: the real app, real DPAPI secure
// storage, real LearnLite backend (throwaway DB on 127.0.0.1:8765). Only
// Google's Firebase endpoints are faked. Each PHASE runs as its own app
// process, so a "restart" is a real process restart.
//
//   flutter test integration_test/windows_e2e_test.dart -d windows --dart-define=PHASE=signin
import 'dart:convert';
import 'dart:io';

import 'package:admin/data/admin_store.dart';
import 'package:admin/learnlite/config.dart';
import 'package:admin/main.dart';
import 'package:admin/screens/admin_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';

const phase = String.fromEnvironment('PHASE');
const api = 'http://127.0.0.1:8765';

/// Fakes only Google's Firebase endpoints; the LearnLite server is real.
class _Client extends http.BaseClient {
  final _real = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.url.host == 'securetoken.googleapis.com') {
      final rt = (request as http.Request).bodyFields['refresh_token'];
      if (rt != 'r-boss') return _json(400, {'error': {'message': 'TOKEN_EXPIRED'}});
      return _json(200, {'id_token': 'admin-token', 'refresh_token': rt, 'expires_in': '3600', 'user_id': 'boot-admin'});
    }
    if (request.url.host.endsWith('googleapis.com')) {
      final body = jsonDecode((request as http.Request).body) as Map;
      return _json(200, request.url.path.endsWith('accounts:lookup')
          ? {'users': [{'emailVerified': true}]}
          : {'localId': 'boot-admin', 'email': body['email'], 'idToken': 'admin-token', 'refreshToken': 'r-boss', 'expiresIn': '3600'});
    }
    return _real.send(request);
  }

  static http.StreamedResponse _json(int status, Object json) =>
      http.StreamedResponse(Stream.value(utf8.encode(jsonEncode(json))), status);
}

/// The DPAPI-encrypted file the Windows plugin writes.
File? storageFile() {
  final appData = Platform.environment['APPDATA']!;
  for (final e in Directory(appData).listSync(recursive: true, followLinks: false)) {
    if (e is File && e.path.endsWith('flutter_secure_storage.dat') && e.path.contains('admin')) return e;
  }
  return null;
}

Future<bool> pumpUntil(WidgetTester tester, Finder f, {int seconds = 30}) async {
  for (var i = 0; i < seconds * 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (f.evaluate().isNotEmpty) return true;
  }
  return false;
}

Future<void> launch(WidgetTester tester) async {
  await tester.pumpWidget(AdminApp(
    store: AdminStore(
      config: const LearnLiteConfig(apiBaseUrl: api, firebaseApiKey: 'k'),
      httpClient: _Client(),
      // Default vault: the real platform secure storage (DPAPI on Windows).
    ),
  ));
}

Future<void> signIn(WidgetTester tester) async {
  expect(await pumpUntil(tester, find.text('Sign in')), isTrue, reason: 'login screen');
  await tester.enterText(find.byType(TextFormField).at(0), 'boss@learnlite.test');
  await tester.enterText(find.byType(TextFormField).at(1), 'pw');
  await tester.tap(find.text('Sign in'));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('windows phase $phase', (tester) async {
    await launch(tester);
    switch (phase) {
      case 'signin':
        await signIn(tester);
        expect(await pumpUntil(tester, find.text('Signed in as administrator: boss@learnlite.test')), isTrue,
            reason: 'welcome notice after authorization');
        expect(await pumpUntil(tester, find.text('You are signed in as Super Admin')), isTrue);
        await tester.pump(const Duration(seconds: 2)); // vault write
        final file = storageFile();
        expect(file, isNotNull, reason: 'DPAPI storage file written');
        final bytes = file!.readAsStringSync();
        expect(bytes.contains('r-boss'), isFalse, reason: 'refresh token not in plaintext');
        expect(bytes.contains('session_secret'), isFalse, reason: 'session record not in plaintext');
        // ignore: avoid_print
        print('STORAGE_FILE=${file.path} (${file.lengthSync()} bytes, encrypted)');

      case 'restore':
        expect(await pumpUntil(tester, find.text('Session resumed. Signed in as administrator: boss@learnlite.test')),
            isTrue, reason: 'restored without signing in');
        expect(await pumpUntil(tester, find.text('You are signed in as Super Admin')), isTrue);
        expect(find.byType(AdminShell), findsOneWidget);
        await tester.tap(find.byTooltip('Sign out'));
        expect(await pumpUntil(tester, find.text('Sign in')), isTrue, reason: 'logout returns to login');

      case 'afterlogout':
        expect(await pumpUntil(tester, find.text('Sign in')), isTrue);
        await tester.pump(const Duration(seconds: 3));
        expect(find.byType(AdminShell), findsNothing, reason: 'nothing resumed after logout');
        // Sign in again, then another device revokes this session.
        await signIn(tester);
        expect(await pumpUntil(tester, find.text('You are signed in as Super Admin')), isTrue);
        final c = http.Client();
        final other = jsonDecode((await c.post(Uri.parse('$api/admin/sessions'),
            headers: {'Authorization': 'Bearer admin-token'})).body) as Map;
        final h = {'Authorization': 'Bearer admin-token', 'X-Admin-Session': '${other['session']}'};
        final list = jsonDecode((await c.get(Uri.parse('$api/admin/sessions'), headers: h)).body) as List;
        final target = list.firstWhere((s) => s['active'] == true && s['current'] != true) as Map;
        final r = await c.post(Uri.parse('$api/admin/sessions/${target['id']}/revoke'), headers: h);
        expect(r.statusCode, 200);

      case 'revoked':
        expect(await pumpUntil(tester, find.textContaining('no longer valid')), isTrue,
            reason: 'revoked session refused on restart');
        expect(find.byType(AdminShell), findsNothing);
        final file = storageFile();
        final cleared = file == null || !file.readAsStringSync().contains('learnlite_admin_session');
        expect(cleared, isTrue, reason: 'stored session removed');

      default:
        fail('unknown PHASE "$phase"');
    }
  });
}
