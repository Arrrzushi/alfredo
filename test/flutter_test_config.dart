import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The real fonts, so layout tests measure what people see.
Future<void> testExecutable(FutureOr<void> Function() run) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final (family, file) in const [
    ('Anek', 'AnekLatin'),
    ('Anek Devanagari', 'AnekDevanagari'),
  ]) {
    final bytes = File('assets/fonts/$file.ttf').readAsBytesSync();
    await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  }
  await run();
}
