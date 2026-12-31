import 'package:flutter_test/flutter_test.dart';
import 'package:habeat/account/combine.dart';
import 'package:habeat/data/doc_store.dart';

void main() {
  final today = DateTime(2027, 1, 4);

  Fields plan(Map<int, List<String>> days) => {
    'days': {for (var day = 1; day <= 7; day++) '$day': days[day] ?? const []},
  };

  /// Everything the account holds afterwards.
  Map<String, Fields> after(
    Map<String, Fields> cloud,
    Map<String, Fields> phone,
  ) {
    final added = combineRecords(cloud: cloud, phone: phone, today: today);
    return {
      ...cloud,
      for (final MapEntry(:key, :value) in added.entries)
        key: mergeFields(cloud[key] ?? const {}, value),
    };
  }

  final cloud = <String, Fields>{
    'activities/gym': {'name': 'Gym'},
    'activities/frm': {'name': 'FRM'},
    'activities/tennis': {'name': 'Tennis'},
    'routines/2026-01-01': plan({
      1: ['gym', 'frm'],
      2: ['tennis'],
      5: ['gym'],
    }),
    'routineDays/2027-01-04': {
      'done': {'gym': true},
    },
    'profile/score': {'deletedDays': 5},
  };
  final phone = <String, Fields>{
    'activities/g2': {'name': ' gym '},
    'activities/read': {'name': 'Reading'},
    'routines/2027-01-04': plan({
      1: ['g2', 'read'],
      5: ['read'],
    }),
    'routineDays/2027-01-04': {
      'done': {'g2': false, 'read': true},
    },
    'focusDays/2027-01-04': {
      'sessions': {
        '1': {'minutes': 25, 'activityId': 'g2'},
      },
    },
    'timer/current': {'startedAt': 1, 'activityId': 'g2'},
    'profile/score': {'deletedDays': 2},
  };

  test('a reminder from the phone fills in for none in the account', () {
    final timed = {
      ...phone,
      'activities/g2': {'name': 'gym', 'remindAt': '09:00'},
    };
    expect(after(cloud, timed)['activities/gym'], {
      'name': 'Gym',
      'remindAt': '09:00',
    });
    final both = {
      ...cloud,
      'activities/gym': {'name': 'Gym', 'remindAt': '07:00'},
    };
    expect(after(both, timed)['activities/gym'], both['activities/gym']);
  });

  test('an empty account takes the records as they are', () {
    expect(combineRecords(cloud: {}, phone: phone, today: today), phone);
  });

  test('each weekday has the quests of both, and none twice', () {
    final all = after(cloud, phone);
    expect(
      all['routines/2027-01-04'],
      plan({
        1: ['gym', 'frm', 'read'],
        2: ['tennis'],
        5: ['gym', 'read'],
      }),
    );
    expect(all['routines/2026-01-01'], cloud['routines/2026-01-01']);
    expect(all.keys.where((path) => path.startsWith('activities/')), [
      'activities/gym',
      'activities/frm',
      'activities/tennis',
      'activities/read',
    ]);
  });

  test('ticks, sessions and the timer follow the quest', () {
    final all = after(cloud, phone);
    expect(all['routineDays/2027-01-04'], {
      'done': {'gym': true, 'read': true},
    });
    final sessions = all['focusDays/2027-01-04']!['sessions']! as Map;
    expect((sessions['1'] as Map)['activityId'], 'gym');
    expect(all['timer/current']!['activityId'], 'gym');
    expect(all['profile/score'], {'deletedDays': 5});
  });

  test('doing it again changes nothing', () {
    final once = after(cloud, phone);
    expect(after(once, phone), once);
  });

  test("a phone without a plan leaves the account's alone", () {
    final all = after(cloud, {'routines/2027-01-04': plan({})});
    expect(all['routines/2027-01-04']!['days'], {
      ...cloud['routines/2026-01-01']!['days']! as Map,
    });
  });

  group('earlier days', () {
    final older = <String, Fields>{
      'activities/read': {'name': 'Reading'},
      'routines/2026-12-20': plan({
        1: ['read'],
      }),
    };

    test("keep the account's plan when it was used", () {
      expect(after(cloud, older), isNot(contains('routines/2026-12-20')));
    });

    test("take the phone's plan when only the phone was used", () {
      final unused = {...cloud}..remove('routineDays/2027-01-04');
      final all = after(unused, older);
      expect(all['routines/2026-12-20'], older['routines/2026-12-20']);
      expect((all['routines/2027-01-04']!['days']! as Map)['1'], [
        'gym',
        'frm',
        'read',
      ]);
    });
  });

  test('logs with the same name and year become one', () {
    final all = after(
      {
        'logs/a': {'title': 'Sleep', 'year': 2027, 'position': 1},
        'logs/a/days/2027-01-03': {'score': 7, 'note': 'Slept well'},
      },
      {
        'logs/b': {'title': 'sleep', 'year': 2027, 'position': 2},
        'logs/b/days/2027-01-03': {
          'color': '5EAD42',
          'score': null,
          'note': '',
        },
        'logs/b/days/2027-01-04': {'score': 4},
        'logs/c': {'title': 'Sleep', 'year': 2026, 'position': 3},
      },
    );
    expect(all.keys, [
      'logs/a',
      'logs/a/days/2027-01-03',
      'logs/a/days/2027-01-04',
      'logs/c',
    ]);
    expect(all['logs/a']!['title'], 'Sleep');
    expect(all['logs/a/days/2027-01-03'], {
      'color': '5EAD42',
      'score': 7,
      'note': 'Slept well',
    });
  });
}
