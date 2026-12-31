import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'account/account.dart';
import 'account/firebase_cloud.dart';
import 'account/firebase_config.dart';
import 'app.dart';
import 'core/iphone_notices.dart';
import 'core/phone.dart';
import 'data/file_doc_store.dart';
import 'data/json_file.dart';
import 'focus/focus_alerts.dart';
import 'focus/iphone_alerts.dart';
import 'guide/guide_seen.dart';
import 'reminders/iphone_reminders.dart';
import 'reminders/reminder_phone.dart';
import 'reminders/reminder_settings.dart';
import 'sound/iphone_sound_player.dart';
import 'sound/playing_notice.dart';
import 'sound/sound_player.dart';
import 'sound/sound_settings.dart';

Future<void> main() => runHabeat();

/// Starts the app, with [overrides] in place of some of its parts.
Future<void> runHabeat([List<Override> overrides = const []]) async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Jersey 10',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  final folder = await getApplicationSupportDirectory();
  final store = await FileDocStore.open(File('${folder.path}/habeat.json'));
  final sound = await JsonFile.open(File('${folder.path}/sound.json'));
  final reminders = await JsonFile.open(File('${folder.path}/reminders.json'));
  final guide = await GuideSeen.open(File('${folder.path}/guide-seen'));
  final project = firebaseProject;
  final cloud = project == null ? null : await FirebaseCloud.start(project);
  final phone = Platform.isAndroid ? Phone() : null;
  final notices = IphoneNotices();
  runApp(
    ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        cloudProvider.overrideWithValue(cloud),
        guideSeenProvider.overrideWithValue(guide),
        soundFileProvider.overrideWithValue(sound),
        phoneProvider.overrideWithValue(phone),
        reminderFileProvider.overrideWithValue(reminders),
        if (phone != null) ...[
          focusAlertsProvider.overrideWithValue(AndroidAlerts(phone)),
          soundPlayerProvider.overrideWithValue(PhoneSoundPlayer()),
          playingNoticeProvider.overrideWithValue(AndroidPlayingNotice(phone)),
          reminderPhoneProvider.overrideWithValue(AndroidReminders(phone)),
        ] else ...[
          placesProvider.overrideWithValue(notices),
          focusAlertsProvider.overrideWithValue(IphoneAlerts(notices)),
          soundPlayerProvider.overrideWithValue(IphoneSoundPlayer()),
          reminderPhoneProvider.overrideWithValue(IphoneReminders(notices)),
        ],
        ...overrides,
      ],
      child: const HabeatApp(),
    ),
  );
}
