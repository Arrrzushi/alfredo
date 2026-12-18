import 'dart:io';

import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';
import 'package:image_picker/image_picker.dart';

import 'spotter.dart';

Spotter deviceSpotter() => const MlKitSpotter();

class MlKitSpotter implements Spotter {
  const MlKitSpotter();

  @override
  bool get available => Platform.isAndroid || Platform.isIOS;

  @override
  Future<List<String>> labels(XFile photo) async {
    final labeler = ImageLabeler(options: ImageLabelerOptions(confidenceThreshold: .55));
    try {
      final found = await labeler.processImage(InputImage.fromFilePath(photo.path));
      found.sort((a, b) => b.confidence.compareTo(a.confidence));
      return [for (final l in found) l.label];
    } finally {
      await labeler.close();
    }
  }
}
