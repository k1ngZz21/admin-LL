import 'dart:async';

import 'package:flutter/foundation.dart';

import '../learnlite/models.dart';
import 'sample_data.dart';

/// Data shown by a page: value, error and loading flag.
class Loadable<T> {
  const Loadable({this.data, this.error, this.loading = false});
  final T? data;
  final String? error;
  final bool loading;

  Loadable<T> start() => Loadable(data: data, loading: true);
}

/// Where the app is in signing in. Only [authenticated] opens the admin
/// interface; the other states show the login screen.
enum AdminAuthState {
  /// No session. The login screen is shown.
  unauthenticated,

  /// The sign-in button was pressed.
  authenticating,

  /// The admin interface is shown.
  authenticated,

  /// The demo session reached its time limit or idle limit.
  sessionExpired,
}

/// The signed-in demo account.
class DemoAccount {
  const DemoAccount({required this.uid, required this.email});
  final String uid;
  final String email;
}

/// App state for the UI. There is no backend and no Firebase: every page
/// reads and edits in-memory sample data ([SampleData]), which resets when
/// the app restarts. Replace the bodies of the load and save methods to
/// connect a real backend later; the screens only use this class.
class AdminStore extends ChangeNotifier {
  AdminStore({this.latency = const Duration(milliseconds: 250)});

  /// Simulated wait for each load and save, so loading states are visible.
  /// Tests pass [Duration.zero].
  final Duration latency;

  /// Shown where the UI used to show the server address.
  static const dataSourceLabel = 'Sample data (no backend)';

  static const _sessionLength = Duration(hours: 12);
  static const _idleTimeout = Duration(minutes: 60);

  final SampleData _data = SampleData();

  AdminAuthState _authState = AdminAuthState.unauthenticated;
  AdminAuthState get authState => _authState;

  bool get busy => _authState == AdminAuthState.authenticating;

  void _setState(AdminAuthState s) {
    if (_authState == s) return;
    _authState = s;
    notifyListeners();
  }

  DemoAccount? _session;
  DemoAccount? get session => _session;

  StartedSession? _adminSession;

  /// The demo session (id, expiry, idle limit).
  StartedSession? get adminSession => _adminSession;

  AdminIdentity? _identity;

  /// Roles and permissions of the demo account: Super Admin, all permissions.
  AdminIdentity? get identity => _identity;

  bool get signedIn =>
      _authState == AdminAuthState.authenticated &&
      _session != null &&
      _adminSession != null &&
      _identity != null;

  bool can(String permission) => _identity?.can(permission) ?? false;
  bool canAny(Iterable<String> permissions) => _identity?.canAny(permissions) ?? false;

  DateTime _lastActivity = DateTime.now();
  DateTime get lastActivity => _lastActivity;

  Loadable<AdminSummary> summary = const Loadable();
  Loadable<HealthStatus> health = const Loadable();
  Loadable<List<LearnModule>> modules = const Loadable();
  Loadable<List<DictionaryEntry>> dictionary = const Loadable();
  String dictionaryQuery = '';

  Loadable<SecurityOverview> security = const Loadable();
  Loadable<List<AdminSessionInfo>> sessions = const Loadable();
  bool sessionsShowAll = false;
  Loadable<List<AdminAccount>> admins = const Loadable();
  Loadable<AuditPage> audit = const Loadable();
  String auditOutcome = '';
  Loadable<AuditVerification> auditCheck = const Loadable();

  // ---- Session ----

  /// Why the last session ended without the admin signing out. Shown on the
  /// login screen, cleared on sign-in.
  String? signOutReason;

  /// Demo sign-in: any well-formed email and non-empty password is accepted.
  Future<void> signIn(String email, String password) async {
    if (busy) return; // no double submit
    signOutReason = null;
    _setState(AdminAuthState.authenticating);
    await _wait();
    final now = DateTime.now();
    final account = DemoAccount(uid: SampleData.demoUid, email: email.trim());
    _session = account;
    _identity = AdminIdentity(
      uid: account.uid,
      email: account.email,
      roles: const ['SUPER_ADMIN'],
      permissions: SampleData.allPermissions,
      bootstrap: true,
    );
    _adminSession = StartedSession(
      secret: 'demo',
      id: 'demo-session',
      startedAt: now,
      expiresAt: now.add(_sessionLength),
      idleTimeout: _idleTimeout,
      identity: _identity!,
    );
    _data.signedIn(account.email, now, now.add(_sessionLength));
    _lastActivity = now;
    _setState(AdminAuthState.authenticated);
  }

  /// Time left before the demo session's maximum length is reached.
  Duration? get sessionRemaining => _adminSession?.expiresAt.difference(DateTime.now());

  /// Time left before the demo session ends for inactivity.
  Duration? get idleRemaining {
    final s = _adminSession;
    if (s == null) return null;
    return s.idleTimeout - DateTime.now().difference(_lastActivity);
  }

  /// Called regularly by the shell: signs out when the session ran out.
  void checkSessionClock() {
    if (!signedIn) return;
    if (sessionRemaining! <= Duration.zero) {
      signOut(reason: 'Your session reached its time limit. Sign in again to continue.');
    } else if (idleRemaining! <= Duration.zero) {
      signOut(
        reason: 'You were signed out after ${_idleTimeout.inMinutes} minutes without activity. '
            'Sign in again to continue.',
      );
    }
  }

  /// Keeps the session from timing out.
  Future<void> stayActive() => refreshIdentity();

  /// Kept for the screens' refresh buttons; the demo roles never change.
  Future<void> refreshIdentity() async {
    _touch();
    notifyListeners();
  }

  /// Without [reason] this is the admin signing out. With a reason the
  /// session ended, and the reason is shown on the login screen.
  void signOut({String? reason}) {
    _session = null;
    _adminSession = null;
    _identity = null;
    signOutReason = reason;
    _authState = reason == null ? AdminAuthState.unauthenticated : AdminAuthState.sessionExpired;
    summary = const Loadable();
    health = const Loadable();
    modules = const Loadable();
    dictionary = const Loadable();
    dictionaryQuery = '';
    security = const Loadable();
    sessions = const Loadable();
    sessionsShowAll = false;
    admins = const Loadable();
    audit = const Loadable();
    auditOutcome = '';
    auditCheck = const Loadable();
    notifyListeners();
  }

  void _touch() => _lastActivity = DateTime.now();

  Future<void> _wait() async {
    _touch();
    if (latency > Duration.zero) await Future<void>.delayed(latency);
  }

  // ---- Loading ----

  Future<void> loadDashboard() async {
    await Future.wait([
      if (can('dashboard.view')) loadSummary(),
      checkHealth(),
      if (can('security.view')) loadSecurity(),
    ]);
  }

  Future<void> loadSummary() async {
    summary = summary.start();
    notifyListeners();
    await _wait();
    summary = Loadable(data: _data.summary());
    notifyListeners();
  }

  Future<void> checkHealth() async {
    health = health.start();
    notifyListeners();
    await _wait();
    health = const Loadable(data: HealthStatus(ok: true, model: 'demo'));
    notifyListeners();
  }

  Future<void> loadModules() async {
    modules = modules.start();
    notifyListeners();
    await _wait();
    modules = Loadable(data: _data.modules());
    notifyListeners();
  }

  Future<void> loadDictionary([String? query]) async {
    if (query != null) dictionaryQuery = query;
    dictionary = dictionary.start();
    notifyListeners();
    await _wait();
    dictionary = Loadable(data: _data.dictionary(dictionaryQuery));
    notifyListeners();
  }

  // ---- Modules ----

  Future<void> saveModule({
    int? id,
    required String title,
    required String description,
    required List<LessonDraft> lessons,
  }) async {
    await _wait();
    final saved = _data.saveModule(id: id, title: title, description: description, lessons: lessons);
    final list = [...?modules.data];
    final i = list.indexWhere((m) => m.id == saved.id);
    if (i >= 0) {
      list[i] = saved;
    } else {
      list.insert(0, saved);
    }
    modules = Loadable(data: list);
    notifyListeners();
  }

  Future<void> setPublished(LearnModule module, bool published) async {
    await _wait();
    final updated = _data.setPublished(module.id, published);
    modules = Loadable(data: [
      for (final m in modules.data ?? const <LearnModule>[]) m.id == module.id ? updated : m,
    ]);
    notifyListeners();
  }

  Future<void> deleteModule(LearnModule module) async {
    await _wait();
    _data.deleteModule(module.id);
    modules = Loadable(data: [
      for (final m in modules.data ?? const <LearnModule>[])
        if (m.id != module.id) m,
    ]);
    notifyListeners();
  }

  // ---- Dictionary ----

  Future<DictionaryEntry> createEntry(Map<String, Object?> fields) async {
    await _wait();
    final entry = _data.createEntry(fields);
    dictionary = Loadable(data: [entry, ...?dictionary.data]);
    notifyListeners();
    return entry;
  }

  Future<DictionaryEntry> updateEntry(DictionaryEntry entry, Map<String, Object?> changes) async {
    await _wait();
    final updated = _data.updateEntry(entry.id, changes);
    dictionary = Loadable(data: [
      for (final e in dictionary.data ?? const <DictionaryEntry>[]) e.id == updated.id ? updated : e,
    ]);
    notifyListeners();
    return updated;
  }

  Future<void> deactivateEntry(DictionaryEntry entry) async {
    await _wait();
    _data.updateEntry(entry.id, {'is_active': false});
    await loadDictionary();
  }

  // ---- Security Center ----

  Future<void> loadSecurity() async {
    if (!can('security.view')) return;
    security = security.start();
    notifyListeners();
    await _wait();
    security = Loadable(data: _data.securityOverview(_idleTimeout, _sessionLength));
    notifyListeners();
  }

  Future<void> loadSessions({bool? all}) async {
    if (all != null) sessionsShowAll = all && can('sessions.view_all');
    sessions = sessions.start();
    notifyListeners();
    await _wait();
    sessions = Loadable(data: _data.sessions(all: sessionsShowAll));
    notifyListeners();
  }

  /// Revokes one session. Revoking the current one signs this app out.
  Future<void> revokeSession(AdminSessionInfo s) async {
    await _wait();
    _data.revokeSession(s.id);
    if (s.current || s.id == _adminSession?.id) {
      signOut(reason: 'You ended this session from the Security Center.');
      return;
    }
    await loadSessions();
  }

  /// Ends every session of [uid]. For your own account this signs you out.
  Future<void> revokeAllSessions(String uid) async {
    await _wait();
    _data.revokeAllSessions(uid);
    if (uid == _identity?.uid) {
      signOut(reason: 'You signed out all your sessions from the Security Center.');
      return;
    }
    await Future.wait([loadSessions(), loadAdmins()]);
  }

  Future<void> loadAdmins() async {
    if (!can('admins.view')) return;
    admins = admins.start();
    notifyListeners();
    await _wait();
    admins = Loadable(data: _data.admins());
    notifyListeners();
  }

  Future<void> createAdmin({required String uid, String? email, required List<String> roles}) async {
    await _wait();
    _data.createAdmin(uid: uid, email: email, roles: roles);
    await loadAdmins();
  }

  Future<void> updateAdmin(AdminAccount a, {List<String>? roles, String? status}) async {
    await _wait();
    _data.updateAdmin(a.uid, roles: roles, status: status);
    await loadAdmins();
  }

  /// First page of the audit log, or the next older page with [more].
  Future<void> loadAudit({bool more = false, String? outcome}) async {
    if (!can('audit.view')) return;
    if (outcome != null) auditOutcome = outcome;
    final before = more ? audit.data?.nextBeforeSeq : null;
    if (more && before == null) return;
    audit = audit.start();
    notifyListeners();
    await _wait();
    final page = _data.audit(beforeSeq: before, outcome: auditOutcome);
    audit = Loadable(
      data: more
          ? AuditPage(items: [...?audit.data?.items, ...page.items], nextBeforeSeq: page.nextBeforeSeq)
          : page,
    );
    notifyListeners();
  }

  Future<void> verifyAudit() async {
    auditCheck = auditCheck.start();
    notifyListeners();
    await _wait();
    auditCheck = Loadable(data: _data.verifyAudit());
    notifyListeners();
  }
}
