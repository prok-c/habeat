import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habeat/account/account.dart';
import 'package:habeat/app.dart';
import 'package:habeat/camp/visitors/all_visitors.dart';
import 'package:habeat/core/dates.dart';
import 'package:habeat/core/phone.dart';
import 'package:habeat/core/today.dart';
import 'package:habeat/data/doc_store.dart';
import 'package:habeat/data/trial.dart';
import 'package:habeat/focus/focus_alerts.dart';
import 'package:habeat/focus/focus_repository.dart';
import 'package:habeat/reminders/reminder_phone.dart';
import 'package:habeat/reminders/reminder_plan.dart';
import 'package:habeat/reminders/reminder_settings.dart';
import 'package:habeat/routine/routine_models.dart';
import 'package:habeat/tasks/task_models.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_alerts.dart';

class _FakePhone implements ReminderPhone {
  List<ReminderCard> cards = [];
  List<QuestTap> taps = [];
  final _tapped = StreamController<void>.broadcast();

  void tick(QuestTap tap) {
    taps.add(tap);
    _tapped.add(null);
  }

  @override
  Future<void> follow(List<ReminderCard> cards) async => this.cards = cards;

  @override
  Future<List<QuestTap>> takeTaps() async {
    final taken = taps;
    taps = [];
    return taken;
  }

  @override
  Stream<void> get tapped => _tapped.stream;
}

void main() {
  // A Monday.
  final today = DateTime(2027, 1, 4);
  final allOn = {
    for (final kind in ReminderKind.values)
      kind: ReminderTime(isOn: true, minute: kind.usualMinute),
  };

  group('the plan', () {
    List<ReminderCard> plan({
      ReminderSettings? settings,
      Set<String> done = const {},
      bool isTodayScored = false,
      Newcomer? newcomer,
    }) => planReminders(
      today: today,
      settings: settings ?? allOn,
      routines: const [
        Routine(
          start: '2027-01-01',
          days: {
            1: ['gym', 'frm', 'russian'],
            2: ['frm'],
          },
        ),
      ],
      activities: const {
        'gym': Activity(id: 'gym', name: 'Gym'),
        'frm': Activity(id: 'frm', name: 'FRM'),
        'russian': Activity(id: 'russian', name: 'Russian'),
      },
      doneToday: done,
      isTodayScored: isTodayScored,
      newcomer: newcomer,
    );

    List<(String, String)> on(List<ReminderCard> cards, int daysAhead) => [
      for (final card in cards)
        if (card.day == addDays(today, daysAhead)) (card.title, card.line),
    ];

    test('follows the routine of each day', () {
      final cards = plan();
      expect(on(cards, 0), [
        ('Good morning!', 'Three quests today'),
        ('Three quests to go', 'Gym, FRM and Russian'),
        ('How was today?', 'Score it out of ten'),
      ]);
      expect(on(cards, 1), [
        ('Good morning!', 'One quest today'),
        ('One quest to go', 'Just FRM left'),
        ('How was today?', 'Score it out of ten'),
      ]);
      // Nothing is planned on Wednesdays.
      expect(on(cards, 2), [('How was today?', 'Score it out of ten')]);
      expect(cards.first.detail, 'Gym, FRM and Russian');
    });

    test('leaves out what is done', () {
      final cards = plan(done: {'gym', 'russian'});
      expect(on(cards, 0)[1], ('One quest to go', 'Just FRM left'));
      expect((cards[1].button! as DoneButton).activityId, 'frm');
      expect(
        on(plan(done: {'gym', 'frm', 'russian'}, isTodayScored: true), 0),
        isEmpty,
      );
    });

    test('goes quiet when the person stays away', () {
      final cards = plan();
      const welcome = ('Camp is still here', 'Come light a new fire');
      for (final daysAhead in [3, 7, 14]) {
        expect(on(cards, daysAhead), [welcome]);
      }
      expect(on(cards, 6), hasLength(1));
      expect(on(cards, 8), isEmpty);
      expect(cards.last.day, addDays(today, 14));
    });

    test('introduces a new visitor the next morning', () {
      final cards = plan(
        newcomer: (
          name: 'owl',
          art: allVisitors.first.resting(0, isDark: true),
        ),
      );
      expect(on(cards, 1).first, ('New at camp!', 'An owl came to stay'));
      expect(on(cards, 0).first.$1, 'Good morning!');
    });

    test('has only the reminders that are on', () {
      expect(plan(settings: reminderSettingsFrom(null)), isEmpty);
      final cards = plan(
        settings: reminderSettingsFrom({
          'score': {'on': true, 'minute': 1300},
          'evening': {'on': true, 'minute': 'late'},
        }),
      );
      expect(
        [for (final card in cards.take(2)) (card.kind, card.minute)],
        [(ReminderKind.evening, 20 * 60), (ReminderKind.score, 1300)],
      );
    });
  });

  test('quests and tasks with a time get a card of their own', () {
    // Off, as these don't need the daily ones.
    final cards = planReminders(
      today: today,
      settings: reminderSettingsFrom(null),
      routines: const [
        Routine(
          start: '2027-01-01',
          days: {
            1: ['read', 'gym', 'done', 'never'],
            2: ['read'],
          },
        ),
      ],
      activities: const {
        'read': Activity(
          id: 'read',
          name: 'Read',
          remindMinute: 540,
          remindOn: {2: 600},
        ),
        'gym': Activity(id: 'gym', name: 'Gym', remindMinute: 540),
        'done': Activity(id: 'done', name: 'Done', remindMinute: 540),
        'never': Activity(id: 'never', name: 'Never'),
      },
      doneToday: {'done'},
      isTodayScored: false,
      streaks: const {'read': 4},
      tasks: const [
        Task(id: 'a', name: 'Call', day: '2027-01-04', remindMinute: 1110),
        Task(id: 'far', name: 'Far', day: '2027-06-01', remindMinute: 60),
        Task(id: 'late', name: 'Late', day: '2027-01-03', remindMinute: 60),
        Task(
          id: 'ok',
          name: 'Ok',
          day: '2027-01-04',
          remindMinute: 60,
          doneOn: '2027-01-04',
        ),
      ],
    );
    expect(
      [
        for (final card in cards.take(3))
          (dateKey(card.day), card.minute, card.title, card.line),
      ],
      [
        ('2027-01-04', 540, 'Two quests now', 'Read and Gym'),
        ('2027-01-04', 1110, 'Call', 'Worth 10 XP'),
        ('2027-01-05', 600, 'Read', 'Your quest for now'),
      ],
    );
    expect((cards[1].button! as DoneButton).taskId, 'a');
    expect(cards.last.title, 'Far');
    // Two weekdays for four weeks, and two tasks.
    expect(cards, hasLength(10));
  });

  test('Android gets every card in the words it knows', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const channel = MethodChannel('habeat/phone');
    MethodCall? sent;
    messenger.setMockMethodCallHandler(channel, (call) async {
      sent = call;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await AndroidReminders(Phone()).follow([
      ReminderCard(
        kind: ReminderKind.evening,
        day: today,
        minute: 1200,
        color: CardColor.purple,
        title: 'One quest to go',
        line: 'Just Gym left',
        sprite: 'owl',
        button: const DoneButton('Mark done', 'gym'),
        canWait: true,
      ),
      ReminderCard(
        kind: null,
        day: today,
        minute: 540,
        color: CardColor.yellow,
        title: 'Call',
        line: 'Worth 10 XP',
        sprite: 'star',
        button: const DoneButton.task('Mark done', 'a'),
      ),
    ]);
    expect(sent!.method, 'followReminders');
    // As in ReminderNoticeTest.kt.
    expect(jsonDecode(sent!.arguments as String), [
      {
        'kind': 'evening',
        'day': '2027-01-04',
        'minute': 1200,
        'color': 'purple',
        'title': 'One quest to go',
        'line': 'Just Gym left',
        'sprite': 'owl',
        'button': 'Mark done',
        'ticks': 'gym',
        'canWait': true,
        'place': 'today',
      },
      {
        'kind': 'at540',
        'day': '2027-01-04',
        'minute': 540,
        'color': 'yellow',
        'title': 'Call',
        'line': 'Worth 10 XP',
        'sprite': 'star',
        'button': 'Mark done',
        'ticks': 'tasks/a',
        'canWait': false,
        'place': 'today',
      },
    ]);
  });

  group('in the app', () {
    late _FakePhone phone;
    late FakeAlerts alerts;
    DateTime now() => today.add(const Duration(hours: 9));

    Future<MemoryDocStore> open(
      WidgetTester tester, {
      List<QuestTap> taps = const [],
      List<int> gymDays = const [1, 2, 3, 4, 5, 6, 7],
    }) async {
      tester.view
        ..physicalSize = const Size(393, 852)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final store = MemoryDocStore({
        'activities/gym': {'name': 'Gym'},
        'routines/2027-01-01': {
          'days': {
            for (final day in gymDays) '$day': ['gym'],
          },
        },
      });
      alerts = FakeAlerts(now);
      phone = _FakePhone()..taps = [...taps];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localStoreProvider.overrideWithValue(store),
            todayProvider.overrideWithValue(today),
            nowProvider.overrideWithValue(now),
            focusAlertsProvider.overrideWithValue(alerts),
            reminderPhoneProvider.overrideWithValue(phone),
          ],
          child: const HabeatApp(),
        ),
      );
      await tester.pumpAndSettle();
      return store;
    }

    testWidgets('they are off until turned on, at a chosen time', (
      tester,
    ) async {
      await open(tester);
      expect(phone.cards, isEmpty);
      await tester.tap(find.byTooltip('Profile and settings'));
      await tester.pumpAndSettle();
      expect(find.text('8:00 PM'), findsNothing);

      await tester.tap(find.byType(Switch).at(1));
      await tester.pumpAndSettle();
      expect(phone.cards.first.title, 'One quest to go');
      expect(phone.cards.first.minute, 20 * 60);
      expect(
        find.text('Next: today at 8:00 PM, "One quest to go"'),
        findsOneWidget,
      );

      await tester.tap(find.text('8:00 PM'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('AM'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(phone.cards.first.minute, 8 * 60);
      // It is nine already.
      expect(find.textContaining('Next: tomorrow at 8:00 AM'), findsOneWidget);

      await tester.tap(find.byType(Switch).at(1));
      await tester.pumpAndSettle();
      expect(phone.cards, isEmpty);
    });

    testWidgets('a phone that blocks notifications is explained', (
      tester,
    ) async {
      await open(tester);
      alerts.isAllowed = false;
      await tester.tap(find.byTooltip('Profile and settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(find.textContaining('blocks'), findsOneWidget);
      expect(phone.cards, isEmpty);
    });

    testWidgets('a phone that may be late offers to fix it', (tester) async {
      await open(tester);
      alerts.onTime = false;
      await tester.tap(find.byTooltip('Profile and settings'));
      await tester.pumpAndSettle();
      expect(find.text('Allow alarms'), findsNothing);
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Allow alarms'));
      await tester.pumpAndSettle();
      expect(alerts.onTime, isTrue);
      expect(find.text('Allow alarms'), findsNothing);
      expect(phone.cards, isNotEmpty);
    });

    testWidgets('a reminder with nothing to send today says why', (
      tester,
    ) async {
      // Only on Thursdays, and it is Monday.
      await open(tester, gymDays: [4]);
      await tester.tap(find.byTooltip('Profile and settings'));
      await tester.pumpAndSettle();
      expect(find.text('No quests planned for today'), findsNothing);
      await tester.tap(find.byType(Switch).at(1));
      await tester.pumpAndSettle();
      expect(find.text('No quests planned for today'), findsOneWidget);
      expect(
        find.text('Nothing to remind you of today or tomorrow.'),
        findsOneWidget,
      );
    });

    testWidgets('done quests and test data are explained too', (tester) async {
      await open(tester);
      phone.tick((day: today, activityId: 'gym', taskId: null));
      await tester.tap(find.byTooltip('Profile and settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Switch).at(1));
      await tester.pumpAndSettle();
      expect(find.text("Today's quests are all done"), findsOneWidget);
      expect(find.textContaining('Next: tomorrow'), findsOneWidget);

      final context = tester.element(find.text("Today's quests are all done"));
      ProviderScope.containerOf(context)
          .read(trialProvider.notifier)
          .start(const {});
      await tester.pumpAndSettle();
      expect(find.textContaining("Test data doesn't send"), findsOneWidget);
    });

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    testWidgets('a new quest and a task can have a time', (tester) async {
      final store = await open(tester);
      await tap(tester, find.byTooltip('Add a quest'));
      await tester.enterText(find.byType(TextField), 'Read');
      await tap(tester, find.byType(Switch));
      await tap(tester, find.text('Add'));
      expect(
        store.docs.values,
        contains(equals({'name': 'Read', 'remindAt': '09:00'})),
      );
      expect(phone.cards.first.title, 'Read');
      expect(find.text('9:00 AM'), findsOne);

      await tap(tester, find.byTooltip('Add a quest'));
      await tester.enterText(find.byType(TextField), 'Call');
      await tap(tester, find.text('Just once'));
      await tap(tester, find.byType(Switch));
      // It is nine already.
      expect(find.text('Tomorrow'), findsOne);
      await tap(tester, find.text('Add'));
      expect(find.text('Once, medium, tomorrow, 9:00 AM'), findsOne);
      final card = phone.cards.firstWhere((card) => card.title == 'Call');
      expect(card.day, addDays(today, 1));

      final id = (card.button! as DoneButton).taskId;
      phone.tick((day: today, activityId: null, taskId: id));
      phone.tick((day: today, activityId: null, taskId: 'deleted'));
      await tester.pumpAndSettle();
      expect(store.docs['tasks/$id']!['doneOn'], '2027-01-04');
      expect(store.docs, isNot(contains('tasks/deleted')));
      expect(phone.cards.where((card) => card.title == 'Call'), isEmpty);
    });

    testWidgets('one weekday can have another time', (tester) async {
      final store = await open(tester);
      await tap(tester, find.text('Weekly routine'));
      final chips = find.text('Gym', findRichText: true);
      await tap(tester, chips.first);
      await tap(tester, find.byType(Switch));
      await tap(tester, find.text('Save'));
      expect(store.docs['activities/gym'], {
        'name': 'Gym',
        'remindAt': '09:00',
      });

      final chip = find.text('Gym  9:00 AM', findRichText: true);
      expect(chip, findsWidgets);
      await tap(tester, chip.at(1));
      await tap(tester, find.byType(Switch));
      await tap(tester, find.text('Only Tuesday'));
      await tap(tester, find.text('Save'));
      expect(store.docs['activities/gym'], {
        'name': 'Gym',
        'remindAt': '09:00',
        'remindOn': {'2': null},
      });
      expect(phone.cards.where((card) => card.day.weekday == 2), isEmpty);
    });

    testWidgets('editing a quest keeps the times of its other days', (
      tester,
    ) async {
      final store = await open(tester);
      Future<void> edit() async {
        await tap(tester, find.byTooltip('Edit or delete Gym'));
        await tap(tester, find.text('Edit'));
      }

      await edit();
      await tap(tester, find.byType(Switch));
      expect(find.text('All its days'), findsNothing);
      await tap(tester, find.text('Save'));
      expect(store.docs['activities/gym']!['remindAt'], '09:00');

      await store.merge('activities/gym', {
        'remindOn': {'2': '18:00'},
      });
      await edit();
      await tap(tester, find.byType(Switch));
      expect(find.text('All its days'), findsOne);
      await tap(tester, find.text('Save'));
      expect(store.docs['activities/gym'], {
        'name': 'Gym',
        'remindAt': '09:00',
        'remindOn': {'1': null, '2': '18:00'},
      });
    });

    testWidgets('a quest ticked off on a card counts', (tester) async {
      final yesterday = addDays(today, -1);
      final store = await open(
        tester,
        taps: [(day: yesterday, activityId: 'gym', taskId: null)],
      );
      expect(store.docs['routineDays/2027-01-03'], {
        'done': {'gym': true},
      });
      phone.tick((day: today, activityId: 'gym', taskId: null));
      await tester.pumpAndSettle();
      expect(store.docs['routineDays/2027-01-04'], {
        'done': {'gym': true},
      });
    });
  });
}
