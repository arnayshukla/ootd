import 'dart:io';
import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() async {
  final outputDirectory = Platform.environment['STORE_MEDIA_OUTPUT_DIR'];
  if (outputDirectory == null || outputDirectory.isEmpty) {
    throw StateError('STORE_MEDIA_OUTPUT_DIR is required');
  }
  await integrationDriver(
    onScreenshot: (name, bytes, [args]) async {
      final file = File('$outputDirectory/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes, flush: true);
      return true;
    },
  );
}
