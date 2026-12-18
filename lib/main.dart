import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'services/account.dart';
import 'services/assistant.dart';
import 'services/config.dart';
import 'services/firebase_sync.dart';
import 'services/kitchen_store.dart';
import 'services/spotter.dart';
import 'services/voice.dart';
import 'state/kitchen.dart';
import 'ui/app.dart';
import 'ui/thali/thali_art.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const ['Anek'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });

  final synced = (await Future.wait([startFirebase(), ThaliArt.load().then((_) => true)])).first;
  final Account account = synced ? FirebaseAccount() : const NoAccount();
  final local = LocalKitchenStore();
  final kitchen = Kitchen(synced ? SyncedKitchenStore(local, account) : local);
  await kitchen.load();

  runApp(
    AlfredoApp(
      kitchen: kitchen,
      services: Services(
        account: account,
        assistant: Config.hasGemini ? GeminiAssistant() : const NoAssistant(),
        spotter: deviceSpotter(),
        speaker: DeviceSpeaker(),
        microphone: DeviceMicrophone(),
      ),
    ),
  );
}
