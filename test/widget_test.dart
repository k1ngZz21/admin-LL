import 'package:admin/data/admin_store.dart';
import 'package:admin/learnlite/models.dart';
import 'package:admin/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

AdminStore _store() => AdminStore(latency: Duration.zero);

Future<void> _launch(WidgetTester tester, AdminStore store) async {
  await tester.pumpWidget(AdminApp(store: store));
  await tester.pumpAndSettle();
}

Future<void> _signIn(WidgetTester tester) async {
  await tester.enterText(find.byType(TextFormField).at(0), 'admin@learnlite.test');
  await tester.enterText(find.byType(TextFormField).at(1), 'anything');
  await tester.tap(find.text('Sign in'));
  await tester.pumpAndSettle();
}

void _bigScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('starts on the login screen', (tester) async {
    _bigScreen(tester);
    await _launch(tester, _store());
    expect(find.text('LearnLite Admin'), findsOneWidget);
    expect(find.textContaining('UI demo'), findsOneWidget);
    expect(find.text('Verified words'), findsNothing);
  });

  testWidgets('login form validates the fields', (tester) async {
    _bigScreen(tester);
    await _launch(tester, _store());
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
  });

  testWidgets('any email and password signs in to the dashboard', (tester) async {
    _bigScreen(tester);
    await _launch(tester, _store());
    await _signIn(tester);
    expect(find.text('Verified words'), findsOneWidget);
    expect(find.text('Signed in as administrator: admin@learnlite.test'), findsOneWidget);
  });

  testWidgets('every page fits on a phone screen', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await _launch(tester, _store());
    await _signIn(tester);
    for (final page in ['Modules', 'Dictionary', 'Security', 'Settings']) {
      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(page).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: page);
    }
  });

  testWidgets('every page opens on a big screen', (tester) async {
    _bigScreen(tester);
    await _launch(tester, _store());
    await _signIn(tester);
    for (final page in ['Modules', 'Dictionary', 'Security', 'Settings', 'Dashboard']) {
      await tester.tap(find.text(page).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: page);
    }
  });

  testWidgets('dictionary and module editors open without errors', (tester) async {
    _bigScreen(tester);
    await _launch(tester, _store());
    await _signIn(tester);

    await tester.tap(find.text('Dictionary').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add entry'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Example sentence'), findsOneWidget);
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Modules').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Lesson 1'), findsWidgets);
  });

  testWidgets('sign out from the sidebar returns to login', (tester) async {
    _bigScreen(tester);
    final store = _store();
    await _launch(tester, store);
    await _signIn(tester);
    expect(store.signedIn, isTrue);
    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();
    expect(store.signedIn, isFalse);
    expect(find.text('LearnLite Admin'), findsOneWidget);
  });

  testWidgets('ending the current session from the security center signs out', (tester) async {
    _bigScreen(tester);
    await _launch(tester, _store());
    await _signIn(tester);
    await tester.tap(find.text('Security').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sessions'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('End this session'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('End session'));
    await tester.pumpAndSettle();
    expect(find.text('You ended this session from the Security Center.'), findsOneWidget);
  });

  test('store edits the sample data in memory', () async {
    final store = _store();
    await store.signIn('admin@learnlite.test', 'x');
    expect(store.signedIn, isTrue);
    expect(store.can('modules.delete'), isTrue);

    await store.loadModules();
    final count = store.modules.data!.length;
    await store.saveModule(title: 'New', description: 'D', lessons: [LessonDraft(title: 'L', content: 'C')]);
    expect(store.modules.data!.length, count + 1);
    expect(store.modules.data!.first.title, 'New');
    expect(store.modules.data!.first.isPublished, isFalse);
    await store.setPublished(store.modules.data!.first, true);
    expect(store.modules.data!.first.isPublished, isTrue);
    await store.deleteModule(store.modules.data!.first);
    expect(store.modules.data!.length, count);

    await store.loadDictionary();
    final entry = await store.createEntry({
      'subanen_word': 'word',
      'english_translation': 'meaning',
      'source': null,
      'is_verified': true,
      'is_active': true,
    });
    expect(entry.isVerified, isFalse, reason: 'no source means pending review');
    final verified = await store.updateEntry(entry, {'is_verified': true});
    expect(verified.isVerified, isTrue);
    expect(verified.subanenWord, 'word');
    await store.loadDictionary('word');
    expect(store.dictionary.data!.map((e) => e.id), contains(entry.id));
  });

  test('audit log pages through older records', () async {
    final store = _store();
    await store.signIn('admin@learnlite.test', 'x');
    await store.loadAudit();
    final first = store.audit.data!;
    expect(first.items, isNotEmpty);
    expect(first.nextBeforeSeq, isNotNull);
    await store.loadAudit(more: true);
    expect(store.audit.data!.items.length, greaterThan(first.items.length));
  });

  test('saving a lesson keeps its quiz and drops read-only fields', () {
    final lesson = LessonDraft.fromJson({
      'index': 0,
      'completed': true,
      'title': 'Hello',
      'content': 'Body',
      'phrase': null,
      'quiz': [
        {'question': 'Q?', 'choices': ['a', 'b'], 'correct_answer_index': 0},
      ],
    })
      ..title = '  New title ';
    expect(lesson.toInput(), {
      'quiz': [
        {'question': 'Q?', 'choices': ['a', 'b'], 'correct_answer_index': 0},
      ],
      'title': 'New title',
      'content': 'Body',
    });
  });
}
