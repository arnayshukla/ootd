import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ootd/store_media/store_media_app.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('capture deterministic store scenes', (tester) async {
    for (final scene in storeMediaSceneIds) {
      await tester.pumpWidget(StoreMediaApp(sceneId: scene));
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      try {
        await binding.convertFlutterSurfaceToImage();
        await tester.pumpAndSettle();
      } catch (_) {
        // iOS and some newer embedders can capture without surface conversion.
      }
      await binding.takeScreenshot(scene);
    }
  });
}
