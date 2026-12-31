# Development

Habeat is a Flutter app for Android and iPhone.

## Run it

Install [Flutter](https://docs.flutter.dev/get-started/install) 3.50.4, then:

```
flutter pub get
flutter test
flutter run --flavor uat
```

## Where things are

| Folder | Holds |
| --- | --- |
| `lib/today`, `lib/focus`, `lib/logs`, `lib/routine`, `lib/tasks`, `lib/camp`, `lib/saves` | One feature each: screens, and where needed models and a repository |
| `lib/game` | The rules for score and streaks |
| `lib/me` | The camper, the little person who stands for the one using the app: its clothes, its drawings and the Me tab |
| `lib/analytics` | The graphs, opened from the profile page and the end of the Routine and Logs tabs. `analytics.dart` holds the sums, `charts.dart` the drawing |
| `lib/data` | `DocStore`, the only boundary to storage. One implementation is a file on the phone, the other Firestore |
| `lib/profile` | The profile page, with the account and settings. Analytics opens from here |
| `lib/account` | Signing in, and the Firebase project's public identifiers |
| `lib/home_screen` | What the widget on the home screen shows |
| `lib/reminders` | What to remind of and when, and its settings |
| `lib/sound` | Sound effects, background sounds and their volumes |
| `lib/guide` | The guide that opens the first time |
| `lib/export` | Turning the records into files to share, and reading them back |
| `lib/core` | Dates, theme and the pixel-art widgets |
| `android/app/src/main/kotlin` | What Android shows while the app is closed. `timer` is the pomodoro notification, `reminder` the reminders, `widget` the streak flame for the home screen, `draw` the pictures in all of them. `PhoneBridge.kt` talks to `lib/core/phone.dart` |
| `firebase` | The database rules and their tests |
| `assets` | Sprites, sounds, music, and the Jersey 10 font with its license |
| `test_data` | Made-up people to try the app as |
| `tool/sounds` | The script that makes every sound and song |

The campsite in `lib/camp` is made of parts. `scene` has the layers, such as the sky
and the fire, each drawing itself from the time of day and a step counter. `visitors` has
one file for each animal, with its drawings and the spots it likes. To add one, write
its file, list it in `all_visitors.dart` and give it a milestone in
`lib/game/progress.dart`. It also needs a sound and a move for when it is tapped:
`tap_move.dart` has one for leaving the camp and one for staying in its spot.

`camp_look.dart` decides how the camp looks: the terrain, the home, and the look of each
visitor. `scene/terrain.dart` has the pictures, the moving layers and the perches of a
place, and the tent is drawn over it by `scene/home.dart`, so others can take their place. `runHabeat` in `lib/main.dart` takes overrides, such as one for `campLookProvider`.

The Camp tab fills the screen with the `TallScene` of the terrain, such as the clearing in
`scene/tall_scene.dart`. In it every visitor has a place of its own, so a new visitor needs one in
`places`. `tall_camp.dart` puts the details on a sheet below it. The Routine tab
shows the wide scene, with the latest three visitors. A terrain without a tall scene has the
wide one on the Camp tab too. To see the camp on several phones, run
`flutter test test/tall_camp_test.dart --dart-define=PICTURES=/tmp/camp`.

The camper is drawn from layers of text in `me/camper_rows.dart`, put together by
`me/camper_art.dart`. Only one color is stored for each part, and its shade is worked out, so any
color works. To add a suit, draw its ears there, name it in `Suit` and list it in `_suits`. Hair
and hats work the same way. What the first quests bring is in `Gift`, and is worked out from the
records like the visitors are.

`camp/camper_walk.dart` decides where it goes, one step at a time. The places and the paths
between them belong to the scene (`ways` in `TallScene`, `wideWays` for the wide one), so a new
tall scene should name its own. Without them the camper stays at its door. A home with a light
inside while it sleeps draws that in `paintLight`.

A milestone is an amount of a `Feat`: the best streak, or a total such as quests done.
For a new kind of total, add it to `Feat` and give `computeProgress` the days on which it
grew. That is all, because records from before the change count too.

A task (`lib/tasks`) is something to do once, so it isn't part of the routine and never touches
the fire. It earns XP by its `TaskLevel` and counts as a quest for the animals.

The score is worked out from the records each time (`lib/game/progress.dart`),
never stored.

`camp/postcard` is the picture behind "Share my camp": the live camp with a badge for
each visitor that has arrived, so a new visitor gets one by itself. `tall_postcard.dart` shows a
whole tall scene and `postcard.dart` a wide one, for terrains without a tall scene. `share/share_picture.dart` turns
any widget into a PNG and shares it; the monthly recap uses it too.

## Storage

Without an account, records live in one file on the phone. Every change is written
at once. Each save also refreshes a spare copy, which the app opens if the main
file is ever damaged.

Signing in moves the records to Firestore, under that person's own user ID.
Firestore keeps its own copy on the phone, so the app still works offline.

What is on the phone is always added to what is in the account (`lib/account/combine.dart`).
Only the camper isn't combined: the account's keeps its clothes.
The same quest or log made in both places becomes one, by its name. From that day on each
weekday has the quests of both. A new kind of record that names a quest by its id has to be
handled there too. Habeat UAT has no accounts, so only the tests and the real app show this.

**Start fresh** deletes every record and keeps the account.

Deleting an account first deletes the records, collection by collection, and then the
account. A new collection has to be added to the list in `firestore_doc_store.dart`, or
it is left out of deleting and exporting.

Import only lets through records the app could have written itself. A new field or kind
of record has to be added to `lib/export/import_files.dart` as well as to the database
rules, or an import leaves it out. A test compares the two.

`firebase/firestore.rules` is what keeps people out of each other's records.
Publish it in the Firebase console after changing it. To test it, with Node and
Java 25, run `npm ci` and `npm test` in `firebase`.

## Timer notification

The burning log is written in Kotlin, because it has to burn down, ring and answer its
buttons while the app is closed. The app hands it every change of the timer
(`lib/focus/focus_alerts.dart`), and it keeps a copy. An alarm each minute draws it
again. A button works at once and waits in `TimerStore.kt` until the app files it in
the records, so the rules in `FocusTimer.kt` have to match those in `focus_models.dart`.

Android shows no custom fonts in notifications, so the text is drawn into a picture. If
someone hasn't allowed exact alarms, Android's own countdown takes the place of the
minutes.

Its tests are in `android/app/src/test`. Run them with
`./gradlew :app:testUatDebugUnitTest` in `android`, after a first Flutter build.

## Reminders

`lib/reminders/reminder_plan.dart` decides everything: from the records and the settings
it makes the cards for the coming days. The phone only keeps that plan and shows each
card at its time (`ReminderNotice.kt`), so a new kind of card needs no Kotlin unless it
wants a new color. Every change in the app makes a new plan, and so does opening it.
The plan keeps today's earlier cards, so that one whose alarm is late isn't lost.

A quest or task with a time of its own (`remindAt`, and `remindOn` for single weekdays) gets a
card of the kind `at540`, after the minute of the day, so that each time has its own notification.
They are kept with the records and so are synced, and come for four weeks without opening the app.

If the app isn't opened, the daily reminders go quiet after a week, with a last welcome
after two. The settings of the daily ones stay on the phone and aren't synced.

## Streak widget

Android redraws the streak flame at midnight without starting the app, so the app sends
it the fire for the coming days too, as it will be if nothing more gets done (`fireAhead`
in `lib/game/progress.dart`). The widget is one picture, drawn for its size in
`StreakPicture.kt`.

## iPhone

The same app, with these differences:

- Reminders and the timer are plain notifications (`lib/core/iphone_notices.dart`), because an
  iPhone draws them itself and starts no code of the app for them. **Mark done** opens the
  app. It keeps at most 64 at once, so the plan is cut off after 60 cards.
- `just_audio` plays the effects too (`iphone_sound_player.dart`).
- People can also sign in with Apple, which its rules ask of any app that offers Google. That
  camp opens only on iPhones, as Android has no Apple button.
- There is no streak widget.
- There is no UAT app. TestFlight takes that place, but it is the real app, with real records.

Cloud saving stays off until the iPhone app is registered in Firebase and `_iphone` in
`lib/account/firebase_config.dart` is filled in.

No Mac is needed. Each pull request builds the app on GitHub's Macs and opens it on a simulated
iPhone; the picture is attached to its CI run as `habeat-iphone-picture`. To send what is on
`main` to TestFlight, run the
[TestFlight](https://github.com/prok-c/habeat/actions/workflows/testflight.yml) workflow. It
needs an App Store Connect API key of the role Admin, in these repository secrets:

| Secret | Holds |
| --- | --- |
| `APPLE_KEY` | The whole text of the `.p8` file |
| `APPLE_KEY_ID` | The key's ID |
| `APPLE_ISSUER_ID` | The issuer ID above the list of keys |
| `APPLE_TEAM_ID` | The team ID, under Membership details |

Its build numbers are its own and have nothing to do with Android's.

## Test people

`test_data` has people at different stages, such as a streak of 7 or 400 days. Get a file
onto your phone and open it with **Import** on the profile page. The test runs apart from
your own records, only in memory, until you tap **Back to mine** or close the app.

The files hold records, never streaks or visitors, so a new visitor shows up for everyone
who has been around long enough. They are written for one `testDay`, and the app moves
all dates so that this day is today.

For another stage, add a line to `testPeople` in `tool/make_test_people.dart` and run
`dart run tool/make_test_people.dart`.

## Sounds

`tool/sounds/make_sounds.py` makes every sound, song and timer alert. All but the
campfire is worked out from plain waves and noise, so it falls under this repository's
own license. The campfire is a CC0 recording: its source and license are in
`tool/sounds/recordings/README.md`. After changing it, run it again and commit the files it writes.

To add an effect, write it there and name it in `lib/sound/sound_effects.dart`.

Background sounds (`lib/sound/background_keeper.dart`) are music, a campfire or one of
three brown noises. They play while the app is open. During a focus session they also
play with the screen off, for which Android requires a foreground service of the type
media playback (`TimerService.kt`), which shares the timer's notification. Breaks are quiet. `just_audio` plays them,
because it repeats a file without a gap. Effects go through `audioplayers`, which starts
short sounds faster. To add a background sound, write it so that its end runs into its
start, then name it in `Track` and `Background`.

Sound settings stay on the phone and aren't synced. The timer's alerts are played by
Android, from `android/app/src/main/res/raw`. iPhone has
its own copies in `ios/Runner`. Android keeps the first sound it gets for
an alert, so a new one needs a new channel id in `TimerNotice.kt`.

## UAT and production

There are two apps, built from the same code as Flutter flavors:

| | UAT | Production |
| --- | --- | --- |
| Flavor | `uat` | `prod` |
| Name on the phone | Habeat UAT, with a teal icon | Habeat |
| App ID | `io.github.prokc.habeat.uat` | `io.github.prokc.habeat` |
| Changes | On every merge to `main` | When someone releases it |
| Cloud saving | None yet | Firebase project `habeat-mobile` |
| Download | [habeat-uat.apk](https://github.com/prok-c/habeat/releases/download/uat/habeat-uat.apk) | [habeat.apk](https://github.com/prok-c/habeat/releases/latest/download/habeat.apk) |

They install side by side and share no records. To test with a copy of real records,
use **Export** in Habeat and **Import** in Habeat UAT.

To release what is in UAT, open
[Release to production](https://github.com/prok-c/habeat/actions/workflows/production.yml)
and choose **Run workflow**. It publishes the production app from the newest UAT build,
without building again. To release an older one, fill in its number. Android's app info
shows the number of an installed UAT app, like `1.0.0-uat.43`. If the change needs new
database rules, publish those first.

UAT has no sign-in because it must not reach people's real records. To add it, create a
second Firebase project, register the UAT app ID there, publish the database rules,
and fill in `_uat` in `lib/account/firebase_config.dart`. Until then, sign-in and sync
can only be tried in production.

## Builds

Every change to `main` makes a pre-release named after its build number. It holds
`habeat-uat.apk`, `habeat.apk` and `habeat-play-store.aab`, the same production app in the
format the Play Store takes. The build number goes up by itself, as Google Play requires.
Google Play signs the app again with a key of its own, so the copy from the store and the
APK can't update each other.

Google sign-in works only when Firebase knows the key that signed the app. Add the SHA-1
and SHA-256 of **every** key under "App signing key" in Play Console (a new app can have
three) to the Android app in Firebase. When one is missing, Google shows its account
picker and then reports the sign-in as canceled.

Each pull request also builds both, attached to its CI run as `habeat-uat` and
`habeat-prod`. Try the UAT one. They are signed with the key in the repository secret
`ANDROID_SIGNING_KEY` (a base64 PKCS #12 file), so a new build updates an installed
one. Without that secret each build gets a throwaway key, and has to replace the
installed app, which deletes its data.

## Web pages

The privacy policy and the account deletion page are the HTML files in `docs`, which
GitHub Pages serves at `https://prok-c.github.io/habeat/`. Google Play and the app link
to both, so keep their names. When the app starts to store something new, change the
policy and the data safety answers in the Play Console too.
