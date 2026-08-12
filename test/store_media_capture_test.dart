import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ootd/store_media/store_media_app.dart';

const _requestedTarget = String.fromEnvironment('STORE_MEDIA_TARGET');
const _requestedScene = String.fromEnvironment('STORE_MEDIA_SCENE');
const _storeMediaMode = bool.fromEnvironment('STORE_MEDIA_MODE');

const _profiles = <String, ({Size logicalSize, int scenes})>{
  'app_store_iphone_69': (
    logicalSize: Size(440, 956),
    scenes: 6,
  ),
  'app_store_ipad_13': (
    logicalSize: Size(800, 1067),
    scenes: 6,
  ),
  'play_phone': (logicalSize: Size(360, 640), scenes: 6),
  'play_tablet': (logicalSize: Size(800, 450), scenes: 4),
};

void main() {
  if (!_storeMediaMode) {
    test(
      'store media capture is generation-only',
      () {},
      skip: 'Run through tool/store_media with STORE_MEDIA_MODE enabled.',
    );
    return;
  }

  setUpAll(() async {
    final sans = FontLoader('OOTDSans')
      ..addFont(rootBundle.load('assets/fonts/DMSans.ttf'));
    final serif = FontLoader('OOTDSerif')
      ..addFont(rootBundle.load('assets/fonts/CormorantGaramond.ttf'));
    await Future.wait([sans.load(), serif.load()]);
  });

  final profiles = _requestedTarget.isEmpty
      ? _profiles.entries
      : _profiles.entries.where((entry) => entry.key == _requestedTarget);
  assert(profiles.isNotEmpty, 'STORE_MEDIA_TARGET is not recognised');

  for (final profile in profiles) {
    final scenes = _requestedScene.isEmpty
        ? storeMediaSceneIds.take(profile.value.scenes)
        : storeMediaSceneIds.where((scene) => scene == _requestedScene);
    for (final scene in scenes) {
      testWidgets('render ${profile.key}/$scene', (tester) async {
        tester.view.physicalSize = profile.value.logicalSize;
        tester.view.devicePixelRatio = 1;
        debugPrint('Rendering ${profile.key}/$scene');
        await tester.pumpWidget(StoreMediaApp(sceneId: scene));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await expectLater(
          find.byType(StoreMediaScene),
          matchesGoldenFile(
            '../build/store_media/raw/${profile.key}/$scene.png',
          ),
        );
        debugPrint('Saved ${profile.key}/$scene');
      });
    }
  }
}
