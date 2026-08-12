import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ootd/core/theme/app_theme.dart';
import 'package:ootd/features/onboarding/screens/welcome_screen.dart';
import 'package:ootd/features/studio/screens/studio_screen.dart';
import 'package:ootd/models/wardrobe_import_draft.dart';

void main() {
  test('selected chips use legible selected foreground colours', () {
    final chipTheme = AppTheme.lightTheme.chipTheme;
    expect(chipTheme.selectedColor, AppColors.moss);
    expect(chipTheme.checkmarkColor, Colors.white);
    expect(chipTheme.secondaryLabelStyle?.color, Colors.white);
  });

  test('import items require a resolved category before save', () {
    final unresolved = WardrobeImportItemDraft(
      sourcePath: '/tmp/top.jpg',
      statusIndex: WardrobeImportStatus.needsCategory.index,
    );
    expect(unresolved.canSave, isFalse);

    final resolved = unresolved.copyWith(
      chosenCategoryIndex: 0,
      statusIndex: WardrobeImportStatus.ready.index,
    );
    expect(resolved.canSave, isTrue);
  });

  testWidgets('welcome leads with creation and keeps exploration optional', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.lightTheme, home: const WelcomeScreen()),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Your wardrobe,\nready to play.'), findsOneWidget);
    expect(find.text('Add my first pieces'), findsOneWidget);
    expect(find.text('Explore first'), findsOneWidget);
    expect(find.textContaining('measurements'), findsNothing);
  });

  for (final width in [320.0, 375.0, 390.0, 430.0]) {
    testWidgets(
      'empty Studio targets do not overlap copy at ${width.toInt()}px',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 760);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const StudioScreen(),
            ),
          ),
        );
        await tester.pump();

        final top = tester.getRect(
          find.byKey(const ValueKey('studio-empty-upperBody')),
        );
        final bottom = tester.getRect(
          find.byKey(const ValueKey('studio-empty-lowerBody')),
        );
        final copy = tester.getRect(find.text('Your canvas is open.'));
        expect(top.width, closeTo(64, .01));
        expect(top.height, closeTo(64, .01));
        expect(bottom.width, closeTo(64, .01));
        expect(bottom.height, closeTo(64, .01));
        expect(copy.top - top.bottom, greaterThanOrEqualTo(24));
        expect(bottom.top - copy.bottom, greaterThanOrEqualTo(24));
      },
    );
  }
}
