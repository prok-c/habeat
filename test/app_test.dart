import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habeat/app.dart';
import 'package:habeat/core/today.dart';
import 'package:habeat/data/doc_store.dart';
import 'package:habeat/data/providers.dart';
import 'package:habeat/saves/save_repository.dart';
import 'package:habeat/saves/save_storage.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  // A Monday.
  final today = DateTime(2027, 1, 4);
  late MemorySaveStorage saves;

  Future<MemoryDocStore> open(
    WidgetTester tester, [
    Map<String, Fields>? docs,
  ]) async {
    tester.view
      ..physicalSize = const Size(393, 852)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = MemoryDocStore(docs);
    saves = MemorySaveStorage();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          docStoreProvider.overrideWithValue(store),
          todayProvider.overrideWithValue(today),
          saveStorageProvider.overrideWithValue(saves),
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

    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    expect(find.text('0 of 1'), findsOneWidget);
    await tester.tap(find.text('Gym'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 1'), findsOneWidget);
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
    await tester.enterText(find.byType(TextFormField).first, 'Mood');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Mood | 2027'));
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

    await tester.tap(find.byTooltip('Delete Mood'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep'));
    await tester.pumpAndSettle();
    expect(store.docs.keys.any((k) => k.startsWith('logs/')), isTrue);
    await tester.tap(find.byTooltip('Delete Mood'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    // Reading a stream's first value finishes outside the test's fake clock.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(store.docs.keys, ['profile/score']);
  });

  testWidgets('a manual save brings back what was deleted', (tester) async {
    final store = await open(tester, {
      ...study,
      'logs/a/days/2027-01-03': {'color': '5EAD42'},
    });
    // Opening the app with something in it autosaves.
    expect(saves.saves.keys, ['auto-2027-01-04']);

    await tester.tap(find.text('Camp'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save now'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Before');
    await tester.tap(find.widgetWithText(FilledButton, 'Save').last);
    await tester.pumpAndSettle();
    expect(find.text('Before'), findsOneWidget);

    await store.delete('logs/a');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Load').first);
    await tester.pumpAndSettle();
    expect(store.docs, isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, 'Load').last);
    await tester.pumpAndSettle();
    expect(store.docs.keys, ['logs/a', 'logs/a/days/2027-01-03']);
    expect(saves.saves.keys, contains(beforeLoadId));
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
    });
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final tab in ['Logs', 'Routine', 'Camp', 'Today']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
    }
    await tester.scrollUntilVisible(find.text('Study'), 100);
    await tester.tap(find.text('Study'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
