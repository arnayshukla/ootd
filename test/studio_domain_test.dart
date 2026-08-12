import 'package:flutter_test/flutter_test.dart';
import 'package:ootd/core/constants/app_constants.dart';
import 'package:ootd/features/studio/application/studio_controller.dart';
import 'package:ootd/features/studio/domain/studio_slot.dart';
import 'package:ootd/models/clothing_item.dart';

ClothingItem item(ClothingCategory category) => ClothingItem(
  imagePath: '/tmp/test-garment.png',
  categoryIndex: category.index,
);

void main() {
  group('Studio slot mapping', () {
    test('maps western and Indian categories into compatible slots', () {
      expect(
        StudioSlot.forCategory(ClothingCategory.tshirt),
        StudioSlot.upperBody,
      );
      expect(
        StudioSlot.forCategory(ClothingCategory.kurta),
        StudioSlot.upperBody,
      );
      expect(
        StudioSlot.forCategory(ClothingCategory.dhoti),
        StudioSlot.lowerBody,
      );
      expect(
        StudioSlot.forCategory(ClothingCategory.saree),
        StudioSlot.onePiece,
      );
      expect(
        StudioSlot.forCategory(ClothingCategory.dupatta),
        StudioSlot.accessory,
      );
    });

    test('completeness accepts one piece or a top and bottom', () {
      expect(isCompleteStudioLook({StudioSlot.onePiece: 'dress'}), isTrue);
      expect(
        isCompleteStudioLook({
          StudioSlot.upperBody: 'top',
          StudioSlot.lowerBody: 'bottom',
        }),
        isTrue,
      );
      expect(isCompleteStudioLook({StudioSlot.footwear: 'shoes'}), isFalse);
    });

    test('one piece conflicts only with the base separates', () {
      expect(conflictsFor(StudioSlot.onePiece), {
        StudioSlot.upperBody,
        StudioSlot.lowerBody,
      });
      expect(conflictsFor(StudioSlot.footwear), isEmpty);
    });
  });

  group('Studio controller mutations', () {
    test('protects a pinned base from a conflicting one piece', () {
      final controller = StudioController();
      final top = item(ClothingCategory.shirt);
      final dress = item(ClothingCategory.dress);

      expect(controller.placeItem(top), isTrue);
      controller.togglePin(StudioSlot.upperBody);
      expect(controller.placeItem(dress, replaceConflicts: true), isFalse);
      expect(controller.state.items[StudioSlot.upperBody], top.id);
    });

    test('undo and redo restore a canvas mutation', () {
      final controller = StudioController();
      final top = item(ClothingCategory.shirt);
      final bottom = item(ClothingCategory.trousers);
      controller.placeItem(top);
      controller.placeItem(bottom);

      expect(controller.state.canSave, isTrue);
      controller.undo();
      expect(controller.state.items.containsKey(StudioSlot.lowerBody), isFalse);
      controller.redo();
      expect(controller.state.items[StudioSlot.lowerBody], bottom.id);
    });

    test('AI preview is reversible and Apply is one undoable mutation', () {
      final controller = StudioController();
      final top = item(ClothingCategory.shirt);
      final bottom = item(ClothingCategory.trousers);
      controller.placeItem(top);

      controller.previewAiChanges({StudioSlot.lowerBody: bottom.id});
      expect(controller.state.items.containsKey(StudioSlot.lowerBody), isFalse);
      expect(controller.state.visibleItems[StudioSlot.lowerBody], bottom.id);
      controller.clearAiPreview();
      expect(
        controller.state.visibleItems.containsKey(StudioSlot.lowerBody),
        isFalse,
      );

      controller.applyAiChanges({StudioSlot.lowerBody: bottom.id});
      expect(controller.state.items[StudioSlot.lowerBody], bottom.id);
      controller.undo();
      expect(controller.state.items.containsKey(StudioSlot.lowerBody), isFalse);
    });
  });
}
