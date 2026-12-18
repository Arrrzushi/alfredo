import 'package:image_picker/image_picker.dart';

import 'spotter_stub.dart' if (dart.library.io) 'spotter_mlkit.dart' as platform;

/// Finds ingredients in a photo on the device, without a network.
abstract interface class Spotter {
  bool get available;

  /// Plain words for what is in the photo, most certain first.
  Future<List<String>> labels(XFile photo);
}

/// ML Kit on Android and iOS, nothing on web and desktop.
Spotter deviceSpotter() => platform.deviceSpotter();
