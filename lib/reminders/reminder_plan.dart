import '../core/dates.dart';
import '../core/pixel_art.dart';
import '../routine/routine_models.dart';
import '../tasks/task_models.dart';
import 'reminder_settings.dart';

/// The patterned backgrounds a card can have. Android draws them.
enum CardColor { teal, purple, yellow, pink, red }

/// A button on a card, besides Later.
sealed class CardButton {
  const CardButton(this.label);

  final String label;
}

/// Opens the app at [place], which `lib/app.dart` knows.
class OpenButton extends CardButton {
  const OpenButton(super.label, this.place);

  final String place;
}

/// Ticks off a quest or a task without opening the app.
class DoneButton extends CardButton {
  const DoneButton(super.label, this.activityId) : taskId = null;
  const DoneButton.task(super.label, this.taskId) : activityId = null;

  final String? activityId;
  final String? taskId;
}

/// One notification to come, as a colourful card.
class ReminderCard {
  const ReminderCard({
    required this.kind,
    required this.day,
    required this.minute,
    required this.color,
    required this.title,
    required this.line,
    this.detail,
    this.sprite,
    this.art,
    this.button,
    this.canWait = false,
    this.place = 'today',
  });

  /// Null for what has a time of its own.
  final ReminderKind? kind;

  /// The date, and minutes after midnight, wherever the phone is by then.
  final DateTime day;
  final int minute;

  final CardColor color;
  final String title;
  final String line;

  DateTime get at =>
      DateTime(day.year, day.month, day.day, minute ~/ 60, minute % 60);

  /// More text, only on the opened card.
  final String? detail;

  /// Either a picture from `assets/sprites` or a drawing.
  final String? sprite;
  final PixelArt? art;

  final CardButton? button;

  /// Whether it has a Later button.
  final bool canWait;

  /// Where a tap on the card leads.
  final String place;
}

/// An animal that has just come to camp.
typedef Newcomer = ({String name, PixelArt art});

/// Days without opening the app after which reminders make room for a welcome.
const _welcomeBack = {3, 7, 14};

/// Days the usual reminders keep coming without the app being opened.
const _keepReminding = 7;

/// The same for quests with a time of their own, as those were asked for one
/// by one.
const _keepTimes = 28;

/// The cards to come, as things stand [today]. Opening the app or changing
/// anything in it makes a new plan. It has today's earlier cards too, because
/// one may still be on the screen, or its alarm may be late.
List<ReminderCard> planReminders({
  required DateTime today,
  required ReminderSettings settings,
  required List<Routine> routines,
  required Map<String, Activity> activities,
  required Set<String> doneToday,
  required bool isTodayScored,
  Newcomer? newcomer,
  List<Task> tasks = const [],
  Map<String, int> streaks = const {},
}) {
  final timed = _timedCards(
    today: today,
    routines: routines,
    activities: activities,
    doneToday: doneToday,
    tasks: tasks,
    streaks: streaks,
  );
  final on = [
    for (final kind in ReminderKind.values)
      if (settings[kind]!.isOn) kind,
  ]..sort((a, b) => settings[a]!.minute.compareTo(settings[b]!.minute));
  if (on.isEmpty) return timed;

  ReminderCard? card(ReminderKind kind, int daysAhead) {
    final day = addDays(today, daysAhead);
    final minute = settings[kind]!.minute;
    final quests = [
      for (final id in routineOn(routines, day).on(day.weekday))
        if (daysAhead > 0 || !doneToday.contains(id)) ?activities[id],
    ];
    final names = _list([for (final quest in quests) quest.name]);
    switch (kind) {
      case ReminderKind.morning when daysAhead == 1 && newcomer != null:
        return ReminderCard(
          kind: kind,
          day: day,
          minute: minute,
          color: CardColor.yellow,
          title: 'New at camp!',
          line: '${_a(newcomer.name)} came to stay',
          art: newcomer.art,
          button: OpenButton('Meet the ${newcomer.name}', 'camp'),
          place: 'camp',
        );
      case ReminderKind.morning when quests.isNotEmpty:
        return ReminderCard(
          kind: kind,
          day: day,
          minute: minute,
          color: CardColor.teal,
          title: minute < 12 * 60 ? 'Good morning!' : 'Hello!',
          line: '${_quests(quests.length)} today',
          detail: names,
          sprite: 'fox',
          button: const OpenButton('See quests', 'today'),
          canWait: true,
        );
      case ReminderKind.evening when quests.isNotEmpty:
        return ReminderCard(
          kind: kind,
          day: day,
          minute: minute,
          color: CardColor.purple,
          title: '${_quests(quests.length)} to go',
          line: quests.length == 1 ? 'Just $names left' : names,
          sprite: 'owl',
          button: quests.length == 1
              ? DoneButton('Mark done', quests.single.id)
              : const OpenButton('See quests', 'today'),
          canWait: true,
        );
      case ReminderKind.score when daysAhead > 0 || !isTodayScored:
        return ReminderCard(
          kind: kind,
          day: day,
          minute: minute,
          color: CardColor.pink,
          title: 'How was today?',
          line: 'Score it out of ten',
          sprite: 'star',
          button: const OpenButton('Score today', 'score'),
          canWait: true,
          place: 'score',
        );
      case _:
        return null;
    }
  }

  final cards = <ReminderCard>[];
  for (var daysAhead = 0; daysAhead <= 14; daysAhead++) {
    if (_welcomeBack.contains(daysAhead)) {
      cards.add(
        ReminderCard(
          kind: on.first,
          day: addDays(today, daysAhead),
          minute: settings[on.first]!.minute,
          color: CardColor.red,
          title: 'Camp is still here',
          line: 'Come light a new fire',
          sprite: 'fire',
        ),
      );
    } else if (daysAhead < _keepReminding) {
      cards.addAll([for (final kind in on) ?card(kind, daysAhead)]);
    }
  }
  return [...cards, ...timed]..sort((a, b) => a.at.compareTo(b.at));
}

/// One card for each time at which there is something to do.
List<ReminderCard> _timedCards({
  required DateTime today,
  required List<Routine> routines,
  required Map<String, Activity> activities,
  required Set<String> doneToday,
  required List<Task> tasks,
  required Map<String, int> streaks,
}) {
  final due = <(DateTime, int), List<_Due>>{};
  void add(DateTime day, int minute, _Due what) =>
      due.putIfAbsent((day, minute), () => []).add(what);

  for (var daysAhead = 0; daysAhead < _keepTimes; daysAhead++) {
    final day = addDays(today, daysAhead);
    for (final id in {...routineOn(routines, day).on(day.weekday)}) {
      final activity = activities[id];
      final minute = activity?.remindMinuteOn(day.weekday);
      if (minute == null || daysAhead == 0 && doneToday.contains(id)) continue;
      // Whether it goes on until a later day isn't known yet.
      final streak = daysAhead == 0 ? streaks[id] ?? 0 : 0;
      add(day, minute, (
        name: activity!.name,
        line: streak > 1 ? '$streak in a row so far' : 'Your quest for now',
        button: DoneButton('Mark done', id),
        isTask: false,
      ));
    }
  }
  for (final task in tasks) {
    final day = DateTime.tryParse(task.day);
    if (task.remindMinute case final minute?
        when !task.isDone && day != null && !day.isBefore(today)) {
      add(day, minute, (
        name: task.name,
        line: 'Worth ${task.level.xp} XP',
        button: DoneButton.task('Mark done', task.id),
        isTask: true,
      ));
    }
  }
  return [
    for (final MapEntry(key: (day, minute), value: all) in due.entries)
      ReminderCard(
        kind: null,
        day: day,
        minute: minute,
        color: all.every((one) => one.isTask)
            ? CardColor.yellow
            : CardColor.teal,
        title: all.length == 1 ? all.single.name : '${_quests(all.length)} now',
        line: all.length == 1
            ? all.single.line
            : _list([for (final one in all) one.name]),
        sprite: all.every((one) => one.isTask) ? 'star' : 'fox',
        button: all.length == 1
            ? all.single.button
            : const OpenButton('See quests', 'today'),
        canWait: true,
      ),
  ]..sort((a, b) => a.at.compareTo(b.at));
}

typedef _Due = ({String name, String line, DoneButton button, bool isTask});

const _numbers = [
  'No', 'One', 'Two', 'Three', 'Four', 'Five', //
  'Six', 'Seven', 'Eight', 'Nine', 'Ten',
];

String _quests(int count) =>
    '${count < _numbers.length ? _numbers[count] : count} '
    '${count == 1 ? 'quest' : 'quests'}';

String _list(List<String> names) => names.length < 2
    ? names.join()
    : '${names.take(names.length - 1).join(', ')} and ${names.last}';

String _a(String name) => '${'aeiou'.contains(name[0]) ? 'An' : 'A'} $name';
