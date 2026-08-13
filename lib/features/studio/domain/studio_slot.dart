import '../../../core/constants/app_constants.dart';

enum StudioSlot {
  upperBody('Top'),
  lowerBody('Bottom'),
  onePiece('One piece'),
  outerwear('Layer'),
  footwear('Shoes'),
  accessory('Accessory');

  final String label;
  const StudioSlot(this.label);

  static StudioSlot? forCategory(ClothingCategory category) {
    if (category.isTop || category == ClothingCategory.kurta) {
      return StudioSlot.upperBody;
    }
    if (category.isBottom || category == ClothingCategory.dhoti) {
      return StudioSlot.lowerBody;
    }
    if (category.isFullBody ||
        {
          ClothingCategory.saree,
          ClothingCategory.lehenga,
          ClothingCategory.salwarKameez,
          ClothingCategory.sherwani,
        }.contains(category)) {
      return StudioSlot.onePiece;
    }
    if (category.isOuterwear) return StudioSlot.outerwear;
    if (category.isFootwear) return StudioSlot.footwear;
    if (category.isAccessory || category == ClothingCategory.dupatta) {
      return StudioSlot.accessory;
    }
    return null;
  }

  bool accepts(ClothingCategory category) => forCategory(category) == this;
}

bool isCompleteStudioLook(Map<StudioSlot, String> items) {
  return items.containsKey(StudioSlot.onePiece) ||
      (items.containsKey(StudioSlot.upperBody) &&
          items.containsKey(StudioSlot.lowerBody));
}

Set<StudioSlot> conflictsFor(StudioSlot slot) {
  return switch (slot) {
    StudioSlot.onePiece => {StudioSlot.upperBody, StudioSlot.lowerBody},
    StudioSlot.upperBody || StudioSlot.lowerBody => {StudioSlot.onePiece},
    _ => const {},
  };
}
