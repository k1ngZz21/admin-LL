import '../learnlite/models.dart';

/// In-memory sample content for the UI. Nothing is sent anywhere and
/// everything resets when the app restarts. The words and lessons are
/// placeholders, not real Subanen content.
class SampleData {
  SampleData() {
    final now = DateTime.now();
    _modules = [
      for (var i = 1; i <= 4; i++)
        LearnModule(
          id: i,
          title: 'Sample module $i',
          description: 'Placeholder description for sample module $i.',
          isPublished: i <= 2,
          lessons: [
            for (var j = 1; j <= i + 1; j++)
              LessonDraft(
                title: 'Lesson $j',
                content: 'Placeholder content for lesson $j of module $i.',
                extra: j == 1
                    ? {
                        'quiz': [
                          {'question': 'Sample question?', 'answer': 'Sample answer'},
                        ],
                      }
                    : null,
              ),
          ],
        ),
    ];
    _nextModuleId = _modules.length + 1;

    const topics = ['Greetings', 'Family', 'Numbers', 'Nature'];
    _entries = [
      for (var i = 1; i <= 12; i++)
        DictionaryEntry(
          id: i,
          subanenWord: 'sample word $i',
          englishTranslation: 'English meaning $i',
          bisayaTranslation: 'Bisaya meaning $i',
          definition: 'Placeholder definition $i.',
          exampleSentence: i.isEven ? 'Placeholder example sentence $i.' : null,
          pronunciation: null,
          module: 'Sample module ${(i % 4) + 1}',
          topic: topics[i % topics.length],
          source: i % 3 == 0 ? null : 'Sample source',
          isVerified: i % 3 != 0,
          isActive: i != 12,
        ),
    ].reversed.toList(); // newest first, like the list screens expect
    _nextEntryId = _entries.length + 1;

    _admins = [
      _Admin(demoUid, null, 'active', 'bootstrap', ['SUPER_ADMIN'], now.subtract(const Duration(days: 90))),
      _Admin('demo-content-1', 'content@example.com', 'active', 'managed', ['CONTENT_MANAGER'],
          now.subtract(const Duration(days: 30))),
      _Admin('demo-moderator-1', 'moderator@example.com', 'active', 'managed', ['MODERATOR'],
          now.subtract(const Duration(days: 20))),
      _Admin('demo-analyst-1', 'analyst@example.com', 'suspended', 'managed', ['ANALYST'],
          now.subtract(const Duration(days: 10))),
    ];

    _sessions = [
      _Session('demo-old-1', 'demo-content-1', 'content@example.com', now.subtract(const Duration(hours: 3)),
          now.add(const Duration(hours: 9))),
      _Session('demo-old-2', 'demo-moderator-1', 'moderator@example.com', now.subtract(const Duration(days: 2)),
          now.subtract(const Duration(days: 1, hours: 12)))
        ..revokedAt = now.subtract(const Duration(days: 2))
        ..revokeReason = 'logout',
    ];

    const actions = [
      'admin.sign_in',
      'module.update',
      'dictionary.create',
      'dictionary.verify',
      'module.publish',
      'admin.sign_in',
    ];
    _audit = [
      for (var seq = 1; seq <= 30; seq++)
        AuditRecord(
          seq: seq,
          createdAt: now.subtract(Duration(minutes: (31 - seq) * 47)),
          actorUid: seq % 5 == 0 ? 'demo-content-1' : demoUid,
          actorRoles: seq % 5 == 0 ? const ['CONTENT_MANAGER'] : const ['SUPER_ADMIN'],
          action: actions[seq % actions.length],
          targetType: seq % 2 == 0 ? 'module' : 'dictionary_entry',
          targetId: '${(seq % 4) + 1}',
          outcome: seq % 11 == 0 ? 'denied' : (seq % 13 == 0 ? 'failure' : 'success'),
          detail: const {'note': 'sample record'},
          signed: true,
        ),
    ];
  }

  static const demoUid = 'demo-super-admin';

  /// Every permission the screens check; the demo account has all of them.
  static const allPermissions = {
    'dashboard.view',
    'modules.view',
    'modules.edit',
    'modules.publish',
    'modules.delete',
    'dictionary.view',
    'dictionary.edit',
    'dictionary.verify',
    'dictionary.hide',
    'security.view',
    'sessions.view_all',
    'sessions.revoke',
    'admins.view',
    'admins.manage',
    'roles.manage',
    'audit.view',
  };

  static const _auditPageSize = 20;

  late List<LearnModule> _modules;
  late int _nextModuleId;
  late List<DictionaryEntry> _entries;
  late int _nextEntryId;
  late List<_Admin> _admins;
  late List<_Session> _sessions;
  late List<AuditRecord> _audit;
  _Session? _current;

  // ---- Session ----

  void signedIn(String email, DateTime now, DateTime expiresAt) {
    _admins.firstWhere((a) => a.uid == demoUid)
      ..email = email
      ..lastLoginAt = now;
    _current = _Session('demo-session', demoUid, email, now, expiresAt, current: true);
    _sessions
      ..removeWhere((s) => s.id == 'demo-session')
      ..insert(0, _current!);
  }

  // ---- Dashboard ----

  AdminSummary summary() => AdminSummary(
        totalModules: _modules.length,
        publishedModules: _modules.where((m) => m.isPublished).length,
        totalLessons: _modules.fold(0, (n, m) => n + m.lessons.length),
        verifiedEntries: _entries.where((e) => e.isVerified && e.isActive).length,
        uploadedResources: 3,
        quizAttempts: 42,
        lessonsCompleted: 17,
        recentUploads: [
          for (final (i, (name, type, size)) in const [
            ('sample-audio.mp3', 'audio/mpeg', 482133),
            ('sample-image.png', 'image/png', 120554),
            ('sample-handout.pdf', 'application/pdf', 902311),
          ].indexed)
            ResourceItem(
              id: 'demo-upload-$i',
              name: name,
              mediaType: type,
              sizeBytes: size,
              createdAt: DateTime.now().subtract(Duration(days: i + 1)),
            ),
        ],
      );

  // ---- Modules ----

  List<LearnModule> modules() => [..._modules];

  LearnModule saveModule({
    int? id,
    required String title,
    required String description,
    required List<LessonDraft> lessons,
  }) {
    final existing = id == null ? null : _modules.where((m) => m.id == id).firstOrNull;
    final saved = LearnModule(
      id: id ?? _nextModuleId++,
      title: title.trim(),
      description: description.trim(),
      isPublished: existing?.isPublished ?? false,
      lessons: [
        for (final l in lessons) LessonDraft(title: l.title.trim(), content: l.content.trim(), extra: {...l.extra}),
      ],
    );
    final i = _modules.indexWhere((m) => m.id == saved.id);
    if (i >= 0) {
      _modules[i] = saved;
    } else {
      _modules.insert(0, saved);
    }
    return saved;
  }

  LearnModule setPublished(int id, bool published) {
    final i = _modules.indexWhere((m) => m.id == id);
    final m = _modules[i];
    return _modules[i] = LearnModule(
      id: m.id,
      title: m.title,
      description: m.description,
      isPublished: published,
      lessons: m.lessons,
    );
  }

  void deleteModule(int id) => _modules.removeWhere((m) => m.id == id);

  // ---- Dictionary ----

  List<DictionaryEntry> dictionary(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return [..._entries];
    return [
      for (final e in _entries)
        if ([e.subanenWord, e.englishTranslation, e.bisayaTranslation, e.definition]
            .any((t) => t != null && t.toLowerCase().contains(q)))
          e,
    ];
  }

  DictionaryEntry createEntry(Map<String, Object?> fields) {
    final entry = DictionaryEntry.fromJson({
      ...fields,
      'id': _nextEntryId++,
      // Like the original server: no source means pending review.
      if (fields['source'] == null || '${fields['source']}'.trim().isEmpty) 'is_verified': false,
    });
    _entries.insert(0, entry);
    return entry;
  }

  DictionaryEntry updateEntry(int id, Map<String, Object?> changes) {
    final i = _entries.indexWhere((e) => e.id == id);
    final e = _entries[i];
    return _entries[i] = DictionaryEntry.fromJson({
      ...e.textFields,
      'is_verified': e.isVerified,
      'is_active': e.isActive,
      ...changes,
      'id': e.id,
    });
  }

  // ---- Security Center ----

  SecurityOverview securityOverview(Duration idle, Duration max) {
    final dayAgo = DateTime.now().subtract(const Duration(hours: 24));
    final day = _audit.where((r) => r.createdAt != null && r.createdAt!.isAfter(dayAgo));
    final active = _admins.where((a) => a.status == 'active');
    return SecurityOverview(
      bootstrapSuperAdmins: _admins.where((a) => a.source == 'bootstrap').length,
      activeManaged: active.where((a) => a.source == 'managed').length,
      suspended: _admins.where((a) => a.status == 'suspended').length,
      activeSuperAdmins: active.where((a) => a.roles.contains('SUPER_ADMIN')).length,
      activeSessions: _sessions.where((s) => s.active).length,
      signIns24h: day.where((r) => r.action == 'admin.sign_in').length,
      signInsDenied24h: day.where((r) => r.action == 'admin.sign_in' && r.outcome == 'denied').length,
      accessDenied24h: day.where((r) => r.outcome == 'denied').length,
      failures24h: day.where((r) => r.outcome == 'failure').length,
      audit: verifyAudit(),
      idleMinutes: idle.inMinutes,
      maxHours: max.inHours,
    );
  }

  List<AdminSessionInfo> sessions({required bool all}) => [
        for (final s in _sessions)
          if (all || s.uid == demoUid) s.info(),
      ];

  void revokeSession(String id) {
    for (final s in _sessions) {
      if (s.id == id && s.active) {
        s
          ..revokedAt = DateTime.now()
          ..revokeReason = 'revoked';
      }
    }
  }

  void revokeAllSessions(String uid) {
    for (final s in _sessions) {
      if (s.uid == uid && s.active) {
        s
          ..revokedAt = DateTime.now()
          ..revokeReason = 'revoked_all';
      }
    }
  }

  List<AdminAccount> admins() => [
        for (final a in _admins)
          AdminAccount(
            uid: a.uid,
            email: a.email,
            status: a.status,
            source: a.source,
            roles: [...a.roles],
            version: a.version,
            createdAt: a.createdAt,
            lastLoginAt: a.lastLoginAt,
            activeSessions: _sessions.where((s) => s.uid == a.uid && s.active).length,
            isYou: a.uid == demoUid,
          ),
      ];

  void createAdmin({required String uid, String? email, required List<String> roles}) {
    if (_admins.any((a) => a.uid == uid)) {
      throw StateError('An administrator with UID $uid already exists.');
    }
    _admins.add(_Admin(uid, email, 'active', 'managed', [...roles], DateTime.now()));
  }

  void updateAdmin(String uid, {List<String>? roles, String? status}) {
    final a = _admins.firstWhere((a) => a.uid == uid);
    if (roles != null) a.roles = [...roles];
    if (status != null) {
      a.status = status;
      if (status != 'active') revokeAllSessions(uid);
    }
    a.version++;
  }

  AuditPage audit({int? beforeSeq, required String outcome}) {
    final matching = [
      for (final r in _audit.reversed)
        if ((beforeSeq == null || r.seq < beforeSeq) && (outcome.isEmpty || r.outcome == outcome)) r,
    ];
    final page = matching.take(_auditPageSize).toList();
    return AuditPage(
      items: page,
      nextBeforeSeq: matching.length > _auditPageSize ? page.last.seq : null,
    );
  }

  AuditVerification verifyAudit() => AuditVerification(
        ok: true,
        checked: _audit.length,
        signedRecords: _audit.where((r) => r.signed).length,
        keyConfigured: true,
      );
}

class _Admin {
  _Admin(this.uid, this.email, this.status, this.source, this.roles, this.createdAt);
  final String uid;
  String? email;
  String status;
  final String source;
  List<String> roles;
  int version = 1;
  final DateTime createdAt;
  DateTime? lastLoginAt;
}

class _Session {
  _Session(this.id, this.uid, this.email, this.createdAt, this.expiresAt, {this.current = false});
  final String id;
  final String uid;
  final String email;
  final DateTime createdAt;
  final DateTime expiresAt;
  final bool current;
  DateTime? revokedAt;
  String? revokeReason;

  bool get active => revokedAt == null && DateTime.now().isBefore(expiresAt);

  AdminSessionInfo info() => AdminSessionInfo(
        id: id,
        uid: uid,
        email: email,
        createdAt: createdAt,
        lastSeenAt: current ? DateTime.now() : createdAt,
        expiresAt: expiresAt,
        revokedAt: revokedAt,
        revokeReason: revokeReason ?? (active ? null : 'expired'),
        ip: '127.0.0.1',
        userAgent: 'LearnLite Admin (demo)',
        active: active,
        current: current,
      );
}
