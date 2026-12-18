import 'package:image_picker/image_picker.dart';

import 'spotter.dart';

Spotter deviceSpotter() => const NoSpotter();

class NoSpotter implements Spotter {
  const NoSpotter();
  @override
  bool get available => false;
  @override
  Future<List<String>> labels(XFile photo) async => const [];
}
