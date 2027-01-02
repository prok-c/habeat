import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habeat/account/account.dart';
import 'package:habeat/app.dart';
import 'package:habeat/core/dates.dart';
import 'package:habeat/core/today.dart';
import 'package:habeat/data/doc_store.dart';
import 'package:habeat/export/export_panel.dart';
import 'package:habeat/export/import_panel.dart';
import 'package:habeat/focus/focus_alerts.dart';
import 'package:habeat/focus/focus_models.dart';
import 'package:habeat/focus/focus_repository.dart';
import 'package:habeat/guide/guide_seen.dart';
import 'package:habeat/profile/about_panel.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_alerts.dart';
import 'fake_cloud.dart';

class _CountingStore extends MemoryDocStore {
  _CountingStore(super.docs);

  var saves = 0;
  var full = false;

  @override
  Future<void> save() async {
    if (full) throw const FileSystemException('No space left');
    saves++;
  }
}

/// Opens the details of the camp, scrolled down to the visitors.
Future<void> openCampDetails(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Camp details'));
  await tester.pumpAndSettle();
  await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
  await tester.pumpAndSettle();
}

void main() {
  // A Monday.
  final today = DateTime(2027, 1, 4);
  late FakeAlerts alerts;
  Map<String, String>? shared;
  String? picked;
  Uri? openedPage;

  Future<_CountingStore> open(
    WidgetTester tester, [
    Map<String, Fields>? docs,
    Cloud? cloud,
    GuideSeen? guide,
    List<FocusTap> taps = const [],
  ]) async {
    tester.view
      ..physicalSize = const Size(393, 852)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // A copy, because signing in empties the store.
    final store = _CountingStore({...?docs});
    openedPage = null;
    // Nine in the morning, moving on as the test pumps.
    final opened = tester.binding.clock.now();
    DateTime now() => today
        .add(const Duration(hours: 9))
        .add(tester.binding.clock.now().difference(opened));
    alerts = FakeAlerts(now)..taps = [...taps];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          cloudProvider.overrideWithValue(cloud),
          guideSeenProvider.overrideWithValue(guide ?? GuideSeen.already()),
          openPageProvider.overrideWithValue((page) async {
            openedPage = page;
            return true;
          }),
          todayProvider.overrideWithValue(today),
          focusAlertsProvider.overrideWithValue(alerts),
          nowProvider.overrideWithValue(now),
          pickFileProvider.overrideWithValue(() async => picked),
          shareFilesProvider.overrideWithValue((files) async => shared = files),
        ],
        child: const HabeatApp(),
      ),
    );
    await tester.pumpAndSettle();
    return store;
  }

  final study = <String, Fields>{
    'logs/a': {'title': 'Study', 'year': 2027, 'position': 1},
  };

  testWidgets('a routine can be set up and ticked off', (tester) async {
    final store = await open(tester);
    await tester.ensureVisible(find.text('Set up your weekly routine'));
    await tester.tap(find.text('Set up your weekly routine'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Add to Monday'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Gym');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    // The second time, Gym is offered and reused.
    await tester.tap(find.byTooltip('Add to Wednesday'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ActionChip, 'Gym'));
    await tester.pumpAndSettle();
    expect(store.docs.keys.where((k) => k.startsWith('activities/')).length, 1);
    expect(find.widgetWithText(InputChip, 'Gym'), findsNWidgets(2));

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('0 of 1'), findsOneWidget);
    await tester.tap(find.text('Gym'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 1'), findsOneWidget);
  });

  testWidgets('the camper is dressed under Me, and quests bring more', (
    tester,
  ) async {
    final store = await open(tester, {
      'activities/gym': {'name': 'Gym'},
      'routines/2027-01-04': {
        'days': {
          '1': ['gym'],
        },
      },
    });
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Object? looks() => store.docs['profile/me']?['looks'];

    await tap(find.text('Me'));
    await tap(find.text('Scarf'));
    expect(find.text('Your first quest brings a scarf.'), findsNWidgets(2));
    expect(find.text('On'), findsNothing);

    await tap(find.text('Hat'));
    expect(find.text('Knitted'), findsNothing);
    await tap(find.text('Turban'));
    await tester.enterText(find.byType(TextField), '#12ab34');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(looks(), {'hat': 'turban', 'hatColor': '12AB34'});

    await tap(find.text('Suit'));
    expect(find.text('Enter hex'), findsNothing);
    await tap(find.text('Frog'));
    expect(find.text('Enter hex'), findsOneWidget);
    await tap(find.text('Off'));
    expect(looks(), containsPair('suit', 'none'));

    await tap(find.text('Routine'));
    await tap(find.text('Gym'));
    expect(
      find.text('You earned a scarf! Pick its color under Me.'),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tap(find.text('Me'));
    await tap(find.text('Scarf'));
    await tap(find.text('Off'));
    expect(looks(), containsPair('scarf', 'off'));
  });

  group('the guide', () {
    late File file;

    setUp(() {
      final folder = Directory.systemTemp.createTempSync();
      addTearDown(() => folder.deleteSync(recursive: true));
      file = File('${folder.path}/guide-seen');
    });

    Future<GuideSeen> openSeen(WidgetTester tester) async =>
        (await tester.runAsync(() => GuideSeen.open(file)))!;

    testWidgets('opens once, and ends at the weekly routine', (tester) async {
      final seen = await openSeen(tester);
      expect(seen.value, isFalse);
      final store = await open(tester, null, null, seen);
      expect(find.text('Welcome to camp'), findsOneWidget);
      expect(find.text('Have a camp? Sign in'), findsNothing);
      await tester.tap(find.text('Start a new camp'));
      await tester.pumpAndSettle();
      expect(find.text('This is you'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('color-83502F')));
      await tester.pumpAndSettle();
      expect(store.docs['profile/me'], {
        'looks': {'skinColor': '83502F'},
      });
      await tester.tap(find.text("That's me"));
      await tester.pumpAndSettle();
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Plan my week'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Add to Monday'), findsOneWidget);
      expect(find.byTooltip('Back'), findsNothing);
      await tester.tap(find.text('Go to camp'));
      await tester.pumpAndSettle();
      expect(find.text('Today'), findsOneWidget);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      expect((await openSeen(tester)).value, isTrue);
    });

    testWidgets('leaves people with records alone', (tester) async {
      await open(tester, study, null, await openSeen(tester));
      expect(find.text('Welcome to camp'), findsNothing);
    });

    testWidgets('fits a small phone with large text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester, null, FakeCloud(), await openSeen(tester));
      tester.view.physicalSize = const Size(320, 568);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start a new camp'));
      await tester.pumpAndSettle();
      await tester.tap(find.text("That's me"));
      for (var i = 0; i < 3; i++) {
        await tester.pumpAndSettle();
        await tester.tap(find.text('Next'));
      }
      await tester.pumpAndSettle();
      await tester.tap(find.text('Plan my week'));
      await tester.pumpAndSettle();
      expect(find.text('Go to camp'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('brings back the camp of who signs in', (tester) async {
      final cloud = FakeCloud()..confirms = false;
      await cloud.storeOf(FakeCloud.me).upload(study);
      await open(tester, null, cloud, await openSeen(tester));
      await tester.tap(find.text('Have a camp? Sign in'));
      await tester.pumpAndSettle();
      expect(find.textContaining("Couldn't sign in"), findsOneWidget);
      expect(find.text('Welcome to camp'), findsOneWidget);

      cloud.confirms = true;
      // The message lies over the button for a moment.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Have a camp? Sign in'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome back!'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Study'), findsOneWidget);
    });

    testWidgets('asks on iPhone which account to sign in with', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final cloud = FakeCloud()
        ..ways = const [SignInWay.apple, SignInWay.google];
      await cloud.storeOf(FakeCloud.me).upload(study);
      await open(tester, null, cloud, await openSeen(tester));
      tester.view.physicalSize = const Size(320, 568);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Have a camp? Sign in'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('Welcome to camp'), findsOneWidget);

      await tester.tap(find.text('Have a camp? Sign in'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign in with Apple'));
      await tester.pumpAndSettle();
      expect(cloud.account, FakeCloud.meAtApple);
      expect(find.text('Welcome back!'), findsOneWidget);
    });

    testWidgets('goes on when the account has no camp', (tester) async {
      await open(tester, null, FakeCloud(), await openSeen(tester));
      await tester.tap(find.text('Have a camp? Sign in'));
      await tester.pumpAndSettle();
      expect(find.textContaining('has no camp yet'), findsOneWidget);
      expect(find.text('This is you'), findsOneWidget);
    });
  });

  testWidgets('the profile page links to the privacy policy', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Profile and settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Privacy policy'), 200);
    await tester.ensureVisible(find.text('Privacy policy'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Privacy policy'));
    expect(openedPage, privacyPolicy);
  });

  testWidgets('a phone that may ring late offers to fix it', (tester) async {
    await open(tester);
    alerts.onTime = false;
    await tester.tap(find.text('Pomodoro'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(alerts.upcoming, hasLength(2));
    alerts.upcoming = [];
    await tester.tap(find.text('Allow'));
    await tester.pumpAndSettle();
    expect(alerts.onTime, isTrue);
    expect(alerts.upcoming, hasLength(2));
  });

  testWidgets('a quest is added from today, on any weekdays', (tester) async {
    final store = await open(tester);
    await tester.ensureVisible(find.byTooltip('Add a quest'));
    await tester.tap(find.byTooltip('Add a quest'));
    await tester.pumpAndSettle();
    // Today, a Monday, is already picked.
    await tester.tap(find.byTooltip('Thursday'));
    await tester.enterText(find.byType(TextField), 'Gym');
    await tester.pump();
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('0 of 1'), findsOneWidget);
    final days = store.docs['routines/2027-01-04']!['days']! as Map;
    expect(days['4'], days['1']);
    expect(days['1'], hasLength(1));
    expect(days['2'], isEmpty);

    await tester.tap(find.byTooltip('Previous day'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Add a quest'), findsNothing);
  });

  testWidgets('a task is added, changed, done and opened again', (
    tester,
  ) async {
    final store = await open(tester);
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Fields task() => store.docs.entries
        .singleWhere((doc) => doc.key.startsWith('tasks/'))
        .value;

    await tap(find.byTooltip('Add a quest'));
    await tester.enterText(find.byType(TextField), ' Renew passport ');
    // Switching keeps what was typed.
    await tap(find.text('Just once'));
    await tap(find.text('Add'));
    expect(find.text('0 of 1'), findsOne);
    expect(task(), containsPair('name', 'Renew passport'));
    expect(task(), containsPair('level', 'medium'));
    expect(task(), containsPair('day', '2027-01-04'));
    expect(find.textContaining('! +'), findsNothing);

    await tap(find.byTooltip('Edit or delete Renew passport'));
    await tap(find.text('Edit'));
    await tap(find.text('Hard'));
    await tap(find.text('Save'));
    expect(find.text('+20'), findsOne);

    await tap(find.text('Renew passport'));
    expect(task()['doneOn'], '2027-01-04');
    expect(find.text('20/100 XP'), findsOne);

    // A done one can be deleted too, and comes back with its XP.
    await tap(find.byTooltip('Edit or delete Renew passport'));
    expect(find.text('Takes back its 20 XP'), findsOne);
    final before = {...task()};
    await tap(find.text('Delete'));
    expect(find.text('0/100 XP'), findsOne);
    await tap(find.text('Undo'));
    expect(task(), before);
    expect(find.text('20/100 XP'), findsOne);

    // It belongs to the day on which it was done.
    await tap(find.byTooltip('Previous day'));
    expect(find.text('Renew passport'), findsNothing);
    await tap(find.byTooltip('Next day'));

    await tap(find.text('Renew passport'));
    expect(task()['doneOn'], isNull);
    expect(find.text('0/100 XP'), findsOne);

    await tap(find.byTooltip('Edit or delete Renew passport'));
    await tap(find.text('Edit'));
    await tap(find.text('Delete quest'));
    expect(store.docs.keys.where((path) => path.startsWith('tasks/')), isEmpty);
    expect(find.text('Renew passport'), findsNothing);
  });

  testWidgets('an open task stays, a done one stays on its day', (
    tester,
  ) async {
    await open(tester, {
      'tasks/a': {
        'name': 'Taxes',
        'level': 'hard',
        'day': '2027-01-02',
        'position': 1,
      },
      'tasks/b': {
        'name': 'Gift',
        'level': 'easy',
        'position': 2,
        'doneOn': '2027-01-03',
      },
    });
    expect(find.text('Taxes'), findsOne);
    expect(find.text('! +2 days'), findsOne);
    expect(find.text('Gift'), findsNothing);
    await tester.ensureVisible(find.byTooltip('Previous day'));
    await tester.tap(find.byTooltip('Previous day'));
    await tester.pumpAndSettle();
    expect(find.text('Taxes'), findsNothing);
    expect(find.text('Gift'), findsOne);
    expect(find.text('1 of 1'), findsOne);
  });

  testWidgets('the task window fits large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, {
      'tasks/a': {'name': 'Taxes', 'level': 'hard', 'position': 1},
    });
    await tester.ensureVisible(find.byTooltip('Edit or delete Taxes'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit or delete Taxes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Add a quest'));
    await tester.tap(find.byTooltip('Add a quest'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Just once'));
    await tester.pumpAndSettle();
    expect(find.text('Hard'), findsOne);
  });

  group('a weekly quest', () {
    final plan = <String, Fields>{
      'activities/gym': {'name': 'Gym'},
      'activities/frm': {'name': 'FRM'},
      'routines/2027-01-01': {
        'days': {
          '1': ['gym', 'frm'],
          '3': ['gym'],
        },
      },
      'routineDays/2027-01-04': {
        'done': {'gym': true},
      },
    };

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Map<dynamic, dynamic> days(_CountingStore store) =>
        store.docs['routines/2027-01-04']!['days']! as Map;

    testWidgets('can be renamed and moved to other days', (tester) async {
      final store = await open(tester, plan);
      await tap(tester, find.byTooltip('Edit or delete Gym'));
      await tap(tester, find.text('Edit'));
      await tester.enterText(find.byType(TextField), 'frm');
      await tap(tester, find.text('Save'));
      expect(find.text('You already have this quest'), findsOne);

      await tester.enterText(find.byType(TextField), ' Climbing ');
      await tap(tester, find.text('Save'));
      expect(store.docs['activities/gym'], {'name': 'Climbing'});
      expect(find.text('Climbing'), findsOne);
      // The days are the same, so there is no new plan.
      expect(store.docs, isNot(contains('routines/2027-01-04')));

      await tap(tester, find.byTooltip('Edit or delete Climbing'));
      await tap(tester, find.text('Edit'));
      await tap(tester, find.text('Mon'));
      await tap(tester, find.text('Wed'));
      expect(find.text('Pick at least one day'), findsOne);
      await tap(tester, find.text('Thu'));
      await tap(tester, find.text('Save'));
      expect(find.text('Climbing is next on Thursday'), findsOne);
      expect(find.text('Climbing'), findsNothing);
      expect(days(store)['1'], ['frm']);
      expect(days(store)['3'], isEmpty);
      expect(days(store)['4'], ['gym']);
    });

    testWidgets('can be deleted, keeps its XP and comes back', (tester) async {
      final store = await open(tester, plan);
      await tap(tester, find.byTooltip('Edit or delete Gym'));
      await tap(tester, find.text('Delete'));
      expect(find.text('Gym'), findsNothing);
      expect(find.text('Gym deleted'), findsOne);
      expect(find.text('10/100 XP'), findsOne);
      expect(days(store)['1'], ['frm']);
      expect(days(store)['3'], isEmpty);
      // The days before today keep it.
      expect(store.docs['routines/2027-01-01'], plan['routines/2027-01-01']);

      // Undo still works from another tab.
      await tester.tap(find.text('Logs').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(days(store)['1'], ['gym', 'frm']);
      expect(days(store)['3'], ['gym']);
    });

    testWidgets('goes on with its streak when it is added back', (
      tester,
    ) async {
      final store = await open(tester, {
        ...plan,
        'routines/2026-12-01': {
          'days': {
            '1': ['gym'],
          },
        },
        'routines/2027-01-01': {
          // Away for a while.
          'days': {'1': <String>[]},
        },
        'routineDays/2026-12-21': {
          'done': {'gym': true},
        },
        'routineDays/2026-12-28': {
          'done': {'gym': true},
        },
      });
      expect(find.text('Gym'), findsNothing);
      await tap(tester, find.byTooltip('Add a quest'));
      await tester.enterText(find.byType(TextField), 'gym');
      await tap(tester, find.text('Add'));
      expect(days(store)['1'], ['gym']);
      expect(find.text('3 in a row'), findsOne);
    });

    testWidgets('can become a task, and go back', (tester) async {
      final store = await open(tester, plan);
      Iterable<Fields> tasks() => [
        for (final MapEntry(:key, :value) in store.docs.entries)
          if (key.startsWith('tasks/')) value,
      ];
      await tap(tester, find.byTooltip('Edit or delete Gym'));
      await tap(tester, find.text('Edit'));
      await tap(tester, find.text('Just once'));
      await tap(tester, find.text('Save'));
      expect(find.text('Gym is now just once'), findsOne);
      expect(days(store)['1'], ['frm']);
      expect(days(store)['3'], isEmpty);
      // It was ticked and stays so, without counting twice.
      expect(tasks().single, containsPair('name', 'Gym'));
      expect(tasks().single, containsPair('doneOn', '2027-01-04'));
      expect(find.text('10/100 XP'), findsOne);

      await tap(tester, find.text('Undo'));
      expect(tasks(), isEmpty);
      expect(days(store)['1'], ['gym', 'frm']);
      expect(days(store)['3'], ['gym']);
      expect(find.text('1 of 2'), findsOne);
      expect(find.text('10/100 XP'), findsOne);
    });

    testWidgets('can be made from a task', (tester) async {
      const task = {
        'name': 'Read',
        'level': 'hard',
        'day': '2027-01-04',
        'remindAt': null,
        'position': 1,
        'doneOn': '2027-01-04',
      };
      final store = await open(tester, {...plan, 'tasks/a': task});
      expect(find.text('30/100 XP'), findsOne);
      await tap(tester, find.byTooltip('Edit or delete Read'));
      await tap(tester, find.text('Edit'));
      await tester.enterText(find.byType(TextField), 'Gym');
      await tap(tester, find.text('Every week'));
      // The name is kept, and taken.
      await tap(tester, find.text('Save'));
      expect(find.text('You already have this quest'), findsOne);
      await tester.enterText(find.byType(TextField), 'Read');
      await tap(tester, find.text('Thu'));
      await tap(tester, find.text('Save'));

      expect(find.text('Read is now every week'), findsOne);
      expect(store.docs, isNot(contains('tasks/a')));
      expect(days(store)['1'], hasLength(3));
      expect(days(store)['4'], hasLength(1));
      // Still ticked, for what a weekly quest earns.
      expect(find.text('2 of 3'), findsOne);
      expect(find.text('20/100 XP'), findsOne);

      await tap(tester, find.text('Undo'));
      expect(store.docs['tasks/a'], task);
      expect(days(store)['1'], ['gym', 'frm']);
      expect(days(store)['4'], isEmpty);
      expect(find.text('30/100 XP'), findsOne);
    });

    testWidgets('fits a small phone with large text', (tester) async {
      await open(tester, plan);
      tester.view.physicalSize = const Size(320, 568);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byTooltip('Edit or delete Gym'),
        100,
      );
      await tap(tester, find.byTooltip('Edit or delete Gym'));
      await tap(tester, find.text('Edit'));
      await tap(tester, find.text('Just once'));
      await tap(tester, find.text('Delete quest'));
      expect(find.text('Gym deleted'), findsOne);
    });
  });

  testWidgets('a log with only a score counts as filled in', (tester) async {
    await open(tester, {
      ...study,
      'logs/a/days/2027-01-04': {'score': 8},
    });
    // Mood is still empty.
    expect(find.bySemanticsLabel(RegExp('^Filled in')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Not filled in')), findsOneWidget);
  });

  testWidgets('starting fresh clears the records and keeps the account', (
    tester,
  ) async {
    final cloud = FakeCloud()..account = FakeCloud.me;
    await cloud.storeOf(FakeCloud.me).upload(study);
    await open(tester, null, cloud);
    shared = null;
    await tester.tap(find.byTooltip('Profile and settings'));
    await tester.pumpAndSettle();
    Future<void> tap(String text) async {
      await tester.ensureVisible(find.text(text));
      await tester.pumpAndSettle();
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await tap('Start fresh');
    await tap('Export a copy first');
    expect(shared!['habeat-everything.json'], contains('Study'));
    await tap('Cancel');
    expect(await cloud.storeOf(FakeCloud.me).readAll(), study);

    await tap('Start fresh');
    await tap('Delete it all and start fresh');
    expect(await cloud.storeOf(FakeCloud.me).readAll(), isEmpty);
    expect(find.text('Saving to me@example.com'), findsOneWidget);
    expect(find.textContaining('All clear'), findsOneWidget);
  });

  testWidgets('without an account, starting fresh clears the phone', (
    tester,
  ) async {
    final store = await open(tester, study);
    await tester.tap(find.byTooltip('Profile and settings'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Start fresh'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start fresh'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete it all and start fresh'));
    await tester.pumpAndSettle();
    expect(store.docs, isEmpty);
    // The spare copy is replaced by a save.
    expect(store.saves, 1);
  });

  testWidgets('today can be colored in two taps', (tester) async {
    final store = await open(tester, {...study});
    await tester.ensureVisible(find.text('Study'));
    await tester.tap(find.text('Study'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('color-5EAD42')));
    await tester.pumpAndSettle();
    expect(store.docs['logs/a/days/2027-01-04']?['color'], '5EAD42');
  });

  testWidgets('a day can be scored, and the score taken away', (tester) async {
    final store = await open(tester, study);
    await tester.ensureVisible(find.text('Study'));
    await tester.tap(find.text('Study'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-8')));
    await tester.pumpAndSettle();
    expect(store.docs['logs/a/days/2027-01-04']!['score'], 8);
    expect(find.text('+5 XP'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('8/10'), findsOneWidget);

    await tester.tap(find.text('Study'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('score-8')));
    await tester.pumpAndSettle();
    expect(store.docs['logs/a/days/2027-01-04']!['score'], isNull);
    expect(find.text('+5 XP'), findsNothing);
  });

  testWidgets('an unsaved note is kept on close and on changing day', (
    tester,
  ) async {
    final store = await open(tester, {...study});
    await tester.ensureVisible(find.text('Study'));
    await tester.tap(find.text('Study'));
    await tester.pumpAndSettle();
    final note = find.widgetWithText(TextField, 'Notes');
    await tester.enterText(note, 'Monday note');
    await tester.tap(find.byTooltip('Previous day').last);
    await tester.pumpAndSettle();
    expect(find.text('Monday note'), findsNothing);
    await tester.enterText(find.byType(TextField).at(1), 'Sunday note');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(store.docs['logs/a/days/2027-01-04']?['note'], 'Monday note');
    expect(store.docs['logs/a/days/2027-01-03']?['note'], 'Sunday note');
  });

  testWidgets('a log is created, opened, and deleted after a warning', (
    tester,
  ) async {
    final store = await open(tester);
    await tester.tap(find.text('Logs').last);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('New log'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a title'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Reading');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Reading'));
    await tester.pumpAndSettle();
    // Days that haven't come can't be edited, and 29 February isn't there.
    expect(find.byKey(const ValueKey('day-2027-02-29')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('day-2027-01-05')));
    await tester.pump();
    expect(find.text("This day hasn't come yet."), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('day-2027-01-02')));
    await tester.pumpAndSettle();
    expect(find.text('Saturday, 2 January 2027'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Everybody keeps the Mood log.
    expect(find.text('Mood'), findsOneWidget);
    expect(find.byTooltip('Delete Mood'), findsNothing);
    await tester.tap(find.byTooltip('Delete Reading'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep'));
    await tester.pumpAndSettle();
    expect(store.docs.keys.any((k) => k.startsWith('logs/')), isTrue);
    await tester.tap(find.byTooltip('Delete Reading'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    // Reading a stream's first value finishes outside the test's fake clock.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(store.docs.keys, ['profile/score']);
  });

  testWidgets('the logs tab shows one year at a time', (tester) async {
    await open(tester, {
      ...study,
      'logs/old': {'title': 'Chess', 'year': 2025, 'position': 1},
      'logs/old2': {'title': 'Piano', 'year': 2025, 'position': 2},
    });
    await tester.tap(find.text('Logs').last);
    await tester.pumpAndSettle();
    expect(find.text('Study'), findsOneWidget);
    expect(find.text('Chess'), findsNothing);

    await tester.tap(find.byTooltip('Choose a year'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2025'));
    await tester.pumpAndSettle();
    expect(find.text('Study'), findsNothing);
    expect(find.text('Piano'), findsOneWidget);

    // Swiping stays within the year.
    await tester.tap(find.text('Chess'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1/2'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // A new log's year is shown once it is created.
    await tester.tap(find.bySemanticsLabel('New log'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Reading');
    await tester.enterText(find.byType(TextFormField).last, '2024');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('2024'), findsOneWidget);
    expect(find.text('Reading'), findsOneWidget);
    expect(find.text('Chess'), findsNothing);
  });

  testWidgets('it saves every minute and on tapping Save, and says so', (
    tester,
  ) async {
    final store = await open(tester, study);
    await tester.pump(const Duration(seconds: 58));
    expect(store.saves, 0);
    expect(find.text('Saving...'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    expect(store.saves, 1);
    await tester.pump();
    expect(find.text('Saving...'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Saved!'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Saved!'), findsNothing);

    await tester.tap(find.text('Camp'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Saving...'), findsOneWidget);
    expect(store.saves, 2);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 2));

    // A failure stays up until a save works.
    store.full = true;
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Not saved'), findsOneWidget);
    store.full = false;
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Saved!'), findsOneWidget);
  });

  testWidgets('it saves when the app is left, then waits until it is back', (
    tester,
  ) async {
    final store = await open(tester, study);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump(const Duration(minutes: 5));
    expect(store.saves, 1);
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump(const Duration(minutes: 1));
    expect(store.saves, 2);
  });

  testWidgets('signing in keeps what is on the phone, and out clears it', (
    tester,
  ) async {
    final cloud = FakeCloud();
    final store = await open(tester, study, cloud);
    await tester.tap(find.byTooltip('Profile and settings'));
    await tester.pumpAndSettle();

    cloud.confirms = false;
    await tester.tap(find.text('Sign in with Google'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Account reauth failed'), findsOneWidget);
    expect(find.text('Sign in with Google'), findsOneWidget);
    expect(store.docs, isNotEmpty);

    cloud
      ..confirms = true
      ..offline = true;
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign in with Google'));
    await tester.pumpAndSettle();
    expect(find.textContaining("Couldn't sign in"), findsOneWidget);
    expect(store.docs, isNotEmpty);

    cloud
      ..offline = false
      ..silent = true;
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign in with Google'));
    await tester.pump();
    expect(find.text('One moment...'), findsOneWidget);
    await tester.pump(signInWait);
    await tester.pumpAndSettle();
    expect(find.textContaining('no answer from the cloud'), findsOneWidget);
    expect(find.text('Sign in with Google'), findsOneWidget);
    expect(store.docs, isNotEmpty);

    cloud.silent = false;
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign in with Google'));
    await tester.pumpAndSettle();
    expect(find.text('Saving to me@example.com'), findsOneWidget);
    expect(store.docs, isEmpty);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Logs').last);
    await tester.pumpAndSettle();
    expect(find.text('Study'), findsOneWidget);

    await tester.tap(find.byTooltip('Profile and settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Sign out').last);
    await tester.pumpAndSettle();
    expect(find.text('Sign in with Google'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Logs').last);
    await tester.pumpAndSettle();
    expect(find.text('Study'), findsNothing);
  });

  testWidgets('on iPhone people sign in with Apple or Google', (tester) async {
    final cloud = FakeCloud()..ways = const [SignInWay.apple, SignInWay.google];
    await open(tester, study, cloud);
    await tester.tap(find.byTooltip('Profile and settings'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in with Google'), findsOneWidget);
    await tester.tap(find.text('Sign in with Apple'));
    await tester.pumpAndSettle();
    expect(find.text('Saving to your Apple account'), findsOneWidget);
    await tester.ensureVisible(find.text('Delete account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Apple will ask you'), findsOneWidget);
  });

  testWidgets('records can be exported and the account deleted', (
    tester,
  ) async {
    final cloud = FakeCloud()..account = FakeCloud.me;
    await cloud.storeOf(FakeCloud.me).upload(study);
    await open(tester, null, cloud);
    await tester.tap(find.byTooltip('Profile and settings'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Export'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Export'));
    await tester.pumpAndSettle();
    expect(shared!['habeat-everything.json'], contains('Study'));

    Future<void> delete(String answer) async {
      await tester.ensureVisible(find.text('Delete account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(answer));
      await tester.pumpAndSettle();
    }

    await delete('Cancel');
    expect(await cloud.storeOf(FakeCloud.me).readAll(), study);
    await delete('Delete forever');
    expect(find.text('Sign in with Google'), findsOneWidget);
    expect(find.text('Delete account'), findsNothing);
    expect(await cloud.storeOf(FakeCloud.me).readAll(), isEmpty);
  });

  Future<void> import(WidgetTester tester, String file) async {
    picked = file;
    await tester.tap(find.byTooltip('Profile and settings'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Import'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();
  }

  Future<void> answer(WidgetTester tester, String text) async {
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text(text)),
    );
    await tester.pumpAndSettle();
  }

  final backup = jsonEncode({
    'logs/b': {'title': 'Sleep', 'year': 2027, 'position': 2},
    'logs/b/days/2027-01-03': {'score': 7},
  });

  testWidgets('imported records are added, or replace the others', (
    tester,
  ) async {
    final store = await open(tester, study);
    await import(tester, backup);
    expect(find.textContaining('2 records, from 3 January 2027'), findsOne);
    await answer(tester, 'Cancel');
    expect(store.docs, study);

    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();
    await answer(tester, 'Add');
    expect(store.docs.keys, ['logs/a', 'logs/b', 'logs/b/days/2027-01-03']);

    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();
    await answer(tester, 'Replace');
    expect(store.docs, contains('logs/a'));
    await answer(tester, 'Replace everything');
    expect(store.docs.keys, ['logs/b', 'logs/b/days/2027-01-03']);

    picked = 'not records';
    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();
    expect(find.textContaining("doesn't have Habeat records"), findsOne);
  });

  testWidgets('signed in, an import goes to the cloud', (tester) async {
    final cloud = FakeCloud()..account = FakeCloud.me;
    await cloud.storeOf(FakeCloud.me).upload(study);
    final store = await open(tester, null, cloud);
    await import(tester, backup);
    await answer(tester, 'Replace');
    await answer(tester, 'Replace everything');
    expect(await cloud.storeOf(FakeCloud.me).readAll(), jsonDecode(backup));
    expect(store.docs, isEmpty);
  });

  testWidgets('test data stays apart from the real records', (tester) async {
    final cloud = FakeCloud()..account = FakeCloud.me;
    await cloud.storeOf(FakeCloud.me).upload(study);
    final store = await open(tester, null, cloud);
    await import(
      tester,
      File('test_data/streak-99-tick-today-for-100.json').readAsStringSync(),
    );
    await answer(tester, 'Try it');
    expect(find.text('Test data'), findsOne);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('0 of 2'), findsOne);
    // The test person's own quest, and not the real log of the same name.
    expect(find.text('Study'), findsOne);

    // The hundredth day brings the stag.
    await tester.ensureVisible(find.text('Gym'));
    await tester.tap(find.text('Gym'));
    await tester.pumpAndSettle();
    expect(find.text('The stag came to your camp!'), findsOne);

    await tester.ensureVisible(find.byTooltip('Profile and settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Profile and settings'));
    await tester.pumpAndSettle();
    expect(find.text('Cloud save'), findsNothing);
    picked = backup;
    await tester.ensureVisible(find.text('Import'));
    await tester.ensureVisible(find.text('Import'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Go back to your own records'), findsOne);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Back to mine'));
    await tester.pumpAndSettle();
    expect(find.text('Test data'), findsNothing);
    expect(await cloud.storeOf(FakeCloud.me).readAll(), study);
    expect(store.docs, isEmpty);
  });

  testWidgets('a visitor can be sent away and called back', (tester) async {
    final store = await open(tester, {
      'activities/gym': {'name': 'Gym'},
      'routines/2026-12-01': {
        'days': {
          for (var day = 1; day <= 7; day++) '$day': ['gym'],
        },
      },
      for (var ago = 0; ago < 8; ago++)
        'routineDays/${dateKey(addDays(today, -ago))}': {
          'done': {'gym': true},
        },
    });
    await tester.tap(find.text('Camp'));
    await tester.pumpAndSettle();
    final inScene = find.byKey(const ValueKey('visitor-fox'));
    expect(inScene, findsOneWidget);
    await openCampDetails(tester);
    expect(find.text('30 days'), findsOneWidget);

    await tester.longPress(find.text('Fox'));
    await tester.pumpAndSettle();
    expect(find.text('Away'), findsOneWidget);
    expect(store.docs['profile/camp'], {
      'away': ['fox'],
    });
    // One that hasn't arrived can't be called, and only tells about itself.
    await tester.longPress(find.text('Owl'));
    await tester.pumpAndSettle();
    // The rabbit is still there.
    expect(find.text('1 of 2 at camp'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    await tester.longPress(find.text('Fox'));
    await tester.pumpAndSettle();
    expect(find.text('At camp'), findsNWidgets(2));
    expect(store.docs['profile/camp'], {'away': <String>[]});
  });

  testWidgets('tapping a visitor opens a window about it', (tester) async {
    final store = await open(tester, {
      for (var ago = 0; ago < 4; ago++)
        'routineDays/${dateKey(addDays(today, -ago))}': {
          'done': {for (var i = 0; i < 5; i++) 'q$i': true},
        },
    });
    await tester.tap(find.text('Camp'));
    await tester.pumpAndSettle();
    await openCampDetails(tester);

    await tester.tap(find.text('Cat'));
    await tester.pumpAndSettle();
    expect(find.textContaining('takes a nap'), findsOneWidget);
    await tester.tap(find.text('Send away'));
    await tester.pumpAndSettle();
    expect(store.docs['profile/camp'], {
      'away': ['cat'],
    });
    await tester.tap(find.text('Bring to camp'));
    await tester.pumpAndSettle();
    expect(store.docs['profile/camp'], {'away': <String>[]});
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Squirrel'));
    await tester.pumpAndSettle();
    expect(find.textContaining('You have done 20 so far'), findsOneWidget);
    expect(find.text('Bring to camp'), findsNothing);
  });

  testWidgets('a session started from a quest counts and earns XP', (
    tester,
  ) async {
    final store = await open(tester, {
      'activities/gym': {'name': 'Gym'},
      'routines/2027-01-01': {
        'days': {
          '1': ['gym'],
        },
      },
    });
    await tester.ensureVisible(find.byTooltip('Focus on Gym'));
    await tester.tap(find.byTooltip('Focus on Gym'));
    await tester.pumpAndSettle();
    expect(find.text('25:00'), findsOneWidget);
    expect(find.text('+2 XP a session'), findsOneWidget);

    // Make it 50 + 6.
    await tester.tap(find.text('25 min'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '181');
    await tester.tap(find.text('Set'));
    await tester.pumpAndSettle();
    expect(find.text('Enter 1 to 180'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '50');
    await tester.tap(find.text('Set'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Longer break'));
    await tester.pumpAndSettle();
    expect(find.text('+4 XP a session'), findsOneWidget);

    await tester.ensureVisible(find.text('Start'));
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(alerts.quest, 'Gym');
    expect(alerts.upcoming.map((alert) => alert.title), [
      'Focus done',
      'Break over',
    ]);

    // Paused time doesn't count, and nothing rings meanwhile.
    await tester.pump(const Duration(minutes: 20));
    await tester.tap(find.text('Pause'));
    await tester.pumpAndSettle();
    expect(alerts.upcoming, isEmpty);
    await tester.pump(const Duration(hours: 2));
    expect(find.text('Paused'), findsOneWidget);
    await tester.tap(find.text('Resume'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(minutes: 29));
    expect(find.text('0 sessions'), findsNWidgets(2));

    // It counts from another screen too.
    await tester.tap(find.text('Routine'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(minutes: 2));
    await tester.pumpAndSettle();
    expect(find.text('4/100 XP'), findsOneWidget);
    await tester.tap(find.text('Pomodoro').last);
    await tester.pumpAndSettle();
    expect(find.text('Break. You earned 4 XP'), findsOneWidget);
    await tester.ensureVisible(
      find.text('1 session', skipOffstage: false).last,
    );
    await tester.pumpAndSettle();
    expect(find.text('1 session'), findsNWidgets(2));

    await tester.pump(const Duration(minutes: 7));
    await tester.pumpAndSettle();
    expect(find.text('Start'), findsOneWidget);
    await tester.ensureVisible(
      find.text('1 session', skipOffstage: false).last,
    );
    await tester.pumpAndSettle();
    expect(find.text('1 session'), findsNWidgets(2));
    expect(store.docs.keys, isNot(contains('timer/current')));
  });

  testWidgets('giving up a session earns nothing', (tester) async {
    final store = await open(tester);
    await tester.tap(find.text('Pomodoro').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(minutes: 24));
    await tester.tap(find.text('Give up'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Give up'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(hours: 1));
    expect(store.docs.keys.where((k) => k.startsWith('focusDays/')), isEmpty);
    expect(find.text('0 sessions'), findsNWidgets(2));
  });

  testWidgets('a session that ended while the app was closed counts once', (
    tester,
  ) async {
    final store = await open(tester, {
      'timer/current': {
        'startedAt': today.add(const Duration(hours: 7)).millisecondsSinceEpoch,
        'focus': 25,
        'rest': 5,
        'activityId': null,
        'pausedAt': null,
        'paused': 0,
      },
    });
    await tester.pumpAndSettle();
    expect(find.text('2/100 XP'), findsOneWidget);
    expect(store.docs.keys, isNot(contains('timer/current')));
    expect(alerts.upcoming, isEmpty);
  });

  group('buttons on the notifications', () {
    final seven = today.add(const Duration(hours: 7));
    final nine = today.add(const Duration(hours: 9));
    FocusRun run(DateTime start) =>
        FocusRun(startedAt: start, lengths: const FocusLengths());
    FocusTap tap(String action, DateTime at, FocusRun run) =>
        FocusTap(action: action, at: at, run: run);

    testWidgets('work while the app is open', (tester) async {
      final store = await open(tester);
      await tester.tap(find.text('Pomodoro'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      FocusRun current() => FocusRun.fromFields(store.docs['timer/current']!);
      final startedAt = current().startedAt;

      await tester.pump(const Duration(minutes: 5));
      alerts.tap(
        tap('pause', startedAt.add(const Duration(minutes: 5)), current()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Paused'), findsOneWidget);
      expect(find.text('20:00'), findsOneWidget);
      expect(alerts.upcoming, isEmpty);

      // One for a timer that is gone does nothing.
      alerts.tap(tap('resume', nine, run(seven)));
      await tester.pumpAndSettle();
      expect(find.text('Paused'), findsOneWidget);

      await tester.pump(const Duration(minutes: 5));
      alerts.tap(
        tap('resume', startedAt.add(const Duration(minutes: 10)), current()),
      );
      await tester.pumpAndSettle();
      expect(alerts.upcoming, hasLength(2));
      await tester.pump(const Duration(minutes: 21));
      await tester.pumpAndSettle();
      expect(find.text('Break. You earned 2 XP'), findsOneWidget);
    });

    testWidgets('are filed when the app was closed', (tester) async {
      final old = run(seven);
      // A session at 7:00 with the break skipped, and one paused after 10
      // minutes.
      final next = run(seven.add(const Duration(minutes: 40)));
      final store = await open(
        tester,
        {'timer/current': old.toFields()},
        null,
        null,
        [
          tap('skipBreak', seven.add(const Duration(minutes: 26)), old),
          tap('start', next.startedAt, next),
          tap('pause', next.startedAt.add(const Duration(minutes: 10)), next),
        ],
      );
      final sessions = store.docs['focusDays/2027-01-04']!['sessions']! as Map;
      expect(sessions.keys, ['${seven.millisecondsSinceEpoch}']);
      final filed = FocusRun.fromFields(store.docs['timer/current']!);
      expect(filed.startedAt, next.startedAt);
      expect(filed.left(nine), const Duration(minutes: 15));
    });

    testWidgets("can't undo a timer started since", (tester) async {
      final running = run(nine.subtract(const Duration(minutes: 5)));
      final store = await open(
        tester,
        {'timer/current': running.toFields()},
        null,
        null,
        [tap('start', nine, run(nine))],
      );
      expect(
        FocusRun.fromFields(store.docs['timer/current']!).startedAt,
        running.startedAt,
      );
      expect(alerts.upcoming, hasLength(2));
    });
  });

  testWidgets('Routine and Logs end with a way to the analytics', (
    tester,
  ) async {
    await open(tester, study);
    for (final tab in ['Routine', 'Logs']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('View full analytics'), 100);
      await tester.pumpAndSettle();
      await tester.tap(find.text('View full analytics'));
      await tester.pumpAndSettle();
      expect(find.text('Analytics'), findsOneWidget, reason: tab);
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('every screen fits a small phone with large text', (
    tester,
  ) async {
    await open(tester, {
      ...study,
      'activities/x': {'name': 'Wildlife photography / rest at home'},
      'routines/2027-01-01': {
        'days': {
          '1': ['x'],
        },
      },
    }, FakeCloud());
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final tab in ['Camp', 'Pomodoro', 'Logs', 'Routine']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
      await tester.tap(find.byTooltip('Profile and settings'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Sign in with Google'),
        100,
        scrollable: find.byType(Scrollable).last,
      );
      expect(tester.takeException(), isNull, reason: 'Profile');
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
    await tester.scrollUntilVisible(find.text('Weekly routine'), 100);
    await tester.ensureVisible(find.text('Weekly routine'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Weekly routine'));
    await tester.pumpAndSettle();
    expect(find.text('Monday'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Study'), 100);
    await tester.ensureVisible(find.text('Study'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Study'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
