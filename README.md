# Habeat

A personal log for habits, resolutions and a weekly routine. Built with Flutter
for Android first, and iPhone later.

- **Today:** tick off today's quests and give each log its color.
- **Focus:** a pomodoro timer with your own focus and break lengths. It keeps
  counting and alerts you with the app closed.
- **Logs:** a year of colored days, each with a note and tags.
- **Routine:** activities for each weekday. Changes apply from today, so past
  weeks keep the routine they had.
- **Camp:** your level, streaks, and the animals that have joined you.

## Game rules

- A routine activity earns 10 XP and a logged day 5. Going from level n to the
  next takes n × 100 XP. Deleting a log keeps its XP.
- A finished focus session earns 2 XP for every 25 minutes, rounded down. It
  counts when the focus time is up, so skipping the break is fine.
- The fire counts days in a row with at least half of the routine done. Days
  with nothing planned are skipped.
- Every 7 days the fire burns earns a spare log, which covers one missed day.
- A habit's streak counts only the days it was planned.
- A fox, an owl and a stag arrive when the best fire reaches 7, 30 and 100 days.

The score is worked out from the records each time (`lib/game/progress.dart`),
never stored.

## Saving

Every change is written to the phone at once. Every minute, and when the app is
left, it also refreshes a spare copy and shows "Saving..." and "Saved!" in the
top right corner. The Save button in Camp does the same on demand. If the main
file is ever damaged, the app opens the spare copy instead.

Without an account everything stays on the phone. Signing in with Google, at the
bottom of Camp, moves the records to Firestore under that person's own user ID,
where they sync between phones. Firestore keeps its own copy on the phone, so the
app still works offline. Signing out clears that copy.

`firebase/firestore.rules` is what keeps people out of each other's records.
Publish it in the Firebase console after changing it. To test it, with Node and
Java 25, run `npm ci` and `npm test` in `firebase`.

## Run it

Install [Flutter](https://docs.flutter.dev/get-started/install) 3.50.4, then:

```
flutter pub get
flutter test
flutter run
```

The newest version is at
https://github.com/prok-c/habeat/releases/latest/download/habeat.apk. Every change to
`main` publishes one.

Each pull request also builds an Android preview, attached to its CI run as
`habeat-preview-apk`. It is signed with the key in the repository secret
`ANDROID_SIGNING_KEY` (a base64 PKCS #12 file), so a new build updates an installed
one. Without that secret each build gets a throwaway key, and has to replace the
installed app, which deletes its data.

## Where things are

| Folder | Holds |
| --- | --- |
| `lib/today`, `lib/focus`, `lib/logs`, `lib/routine`, `lib/camp`, `lib/saves` | One feature each: screens, and where needed models and a repository |
| `lib/game` | The rules for score and streaks |
| `lib/data` | `DocStore`, the only boundary to storage. One implementation is a file on the phone, the other Firestore |
| `lib/account` | Signing in, and the Firebase project's public identifiers |
| `lib/core` | Dates, theme and the pixel-art widgets |
| `firebase` | The database rules and their tests |
| `assets` | Sprites, and the Jersey 10 font with its license |
