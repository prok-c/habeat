# Habeat

A personal log for habits, resolutions and a weekly routine. Built with Flutter
for Android first, and iPhone later.

- **Today:** tick off today's routine and give each log its color.
- **Logs:** a year of colored days, each with a note and tags.
- **Routine:** activities for each weekday. Changes apply from today, so past
  weeks keep the routine they had.

Everything is stored on the phone. Cloud sync isn't built yet.

## Run it

Install [Flutter](https://docs.flutter.dev/get-started/install) 3.50.4, then:

```
flutter pub get
flutter test
flutter run
```

Each pull request also builds an Android preview, attached to its CI run as
`habeat-preview-apk`. Previews are signed with a new key every time, so a new
one can't update an installed one. Uninstalling deletes its data.

## Where things are

| Folder | Holds |
| --- | --- |
| `lib/today`, `lib/logs`, `lib/routine` | One feature each: screens, models, and a repository that reads and writes its records |
| `lib/data` | `DocStore`, the only boundary to storage. Sync will be another implementation of it |
| `lib/core` | Dates, colors and theme |
