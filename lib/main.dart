import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'services/account.dart';
import 'services/assistant.dart';
import 'services/firebase_sync.dart';
import 'services/kitchen_store.dart';
import 'services/spotter.dart';
import 'services/voice.dart';
import 'state/kitchen.dart';
import 'ui/app.dart';
import 'ui/table/art.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const ['Anek'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });

  final synced = (await Future.wait([startFirebase(), TableArt.load().then((_) => true)])).first;
  final Account account = synced ? FirebaseAccount() : const NoAccount();
  final local = LocalKitchenStore();
  final kitchen = Kitchen(synced ? SyncedKitchenStore(local, account) : local);
  final assistant = KitchenAssistant();
  await Future.wait([kitchen.load(), assistant.load()]);

  runApp(
    AlfredoApp(
      kitchen: kitchen,
      services: Services(
        account: account,
        assistant: assistant,
        spotter: deviceSpotter(),
        speaker: DeviceSpeaker(),
        microphone: DeviceMicrophone(),
      ),
    ),
  );
}
