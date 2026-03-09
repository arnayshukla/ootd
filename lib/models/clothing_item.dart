import 'package:hive/hive.dart';
import 'package:uuid/uuid.dart';
import '../../core/constants/app_constants.dart';

part 'clothing_item.g.dart';

@HiveType(typeId: 1)
class ClothingItem extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  String imagePath;

  @HiveField(2)
  int categoryIndex; // ClothingCategory enum index

  @HiveField(3)
  String? dominantColor; // Hex color string

  @HiveField(4)
  List<String>? colors; // Additional colors detected

  @HiveField(5)
  int? materialIndex; // MaterialType enum index

  @HiveField(6)
  int? fitIndex; // FitType enum index

  @HiveField(7)
  int? styleIndex; // StyleType enum index

  @HiveField(8)
  String? brand;

  @HiveField(9)
  String? notes;

  @HiveField(10)
  int wearCount;

  @HiveField(11)
  int laundryThreshold;

  @HiveField(12)
  bool inLaundry;

  @HiveField(13)
  DateTime createdAt;

  @HiveField(14)
  DateTime? lastWornAt;

  @HiveField(15)
  int? accessoryTypeIndex; // AccessoryType enum index (for accessories only)

  @HiveField(16)
  int? sizeIndex; // ClothingSize enum index (letter sizes)

  @HiveField(17)
  int? numericSizeIndex; // NumericSize enum index (for pants etc.)

  @HiveField(18)
  int? footwearSizeIndex; // FootwearSize enum index (for footwear only)

  @HiveField(19)
  String? customMaterialName; // Custom material name when 'other' is selected

  @HiveField(20)
  String? occasion; // For ethnic wear: wedding, festival, daily, casual

  @HiveField(21)
  String? drapingStyle; // For sarees: Nivi, Bengali, Gujarati, etc.

  @HiveField(22)
  int? patternIndex; // Pattern enum index (solid, striped, checked, etc.)

  @HiveField(23)
  List<int>? seasonIndices; // List of Season enum indices (can have multiple)

  @HiveField(24)
  int? footwearStyleIndex; // FootwearStyle enum index (for footwear only)

  @HiveField(25)
  String? customFitName; // Custom fit name when 'other' is selected

  @HiveField(26)
  String? customStyleName; // Custom style name when 'other' is selected

  @HiveField(27)
  String? customPatternName; // Custom pattern name when 'other' is selected

  @HiveField(28)
  bool isFavorite; // Whether this item is marked as favorite

  @HiveField(29)
  List<DateTime>? wearDates; // List of all dates the item was worn

  ClothingItem({
    String? id,
    required this.imagePath,
    required this.categoryIndex,
    this.dominantColor,
    this.colors,
    this.materialIndex,
    this.fitIndex,
    this.styleIndex,
    this.brand,
    this.notes,
    this.wearCount = 0,
    this.laundryThreshold = AppConstants.defaultLaundryThreshold,
    this.inLaundry = false,
    DateTime? createdAt,
    this.lastWornAt,
    this.accessoryTypeIndex,
    this.sizeIndex,
    this.numericSizeIndex,
    this.footwearSizeIndex,
    this.customMaterialName,
    this.occasion,
    this.drapingStyle,
    this.patternIndex,
    this.seasonIndices,
    this.footwearStyleIndex,
    this.customFitName,
    this.customStyleName,
    this.customPatternName,
    this.isFavorite = false,
    this.wearDates,
  }) : id = id ?? const Uuid().v4(),
       createdAt = createdAt ?? DateTime.now();

  // Getters for enum values
  ClothingCategory get category => ClothingCategory.values[categoryIndex];
  ClothingMaterial? get material =>
      materialIndex != null ? ClothingMaterial.values[materialIndex!] : null;
  FitType? get fit => fitIndex != null ? FitType.values[fitIndex!] : null;
  StyleType? get style =>
      styleIndex != null ? StyleType.values[styleIndex!] : null;
  AccessoryType? get accessoryType => accessoryTypeIndex != null
      ? AccessoryType.values[accessoryTypeIndex!]
      : null;
  ClothingSize? get size =>
      sizeIndex != null ? ClothingSize.values[sizeIndex!] : null;

  /// Get numeric size (for bottoms)
  NumericSize? get numericSize =>
      numericSizeIndex != null ? NumericSize.values[numericSizeIndex!] : null;

  /// Get footwear size
  FootwearSize? get footwearSize => footwearSizeIndex != null
      ? FootwearSize.values[footwearSizeIndex!]
      : null;

  /// Get footwear style
  FootwearStyle? get footwearStyle => footwearStyleIndex != null
      ? FootwearStyle.values[footwearStyleIndex!]
      : null;

  /// Get pattern
  Pattern? get pattern =>
      patternIndex != null ? Pattern.values[patternIndex!] : null;

  /// Get seasons
  List<Season> get seasons =>
      seasonIndices?.map((idx) => Season.values[idx]).toList() ?? [];

  // Check if item should go to laundry
  bool get needsLaundry => wearCount >= laundryThreshold && !inLaundry;

  // Check if item is available for outfit suggestions
  bool get isAvailable => !inLaundry && !needsLaundry;

  // Get all wear dates (fallback to lastWornAt for legacy data)
  List<DateTime> get allWearDates {
    if (wearDates != null && wearDates!.isNotEmpty) return wearDates!;
    if (lastWornAt != null) return [lastWornAt!];
    return [];
  }

  // Increment wear count
  void incrementWearCount() {
    // Backward compatibility: migrate legacy lastWornAt to wearDates if it's currently empty
    if (wearDates == null) {
      wearDates = [];
      if (lastWornAt != null) {
        wearDates!.add(lastWornAt!);
      }
    }

    wearCount++;
    final now = DateTime.now();
    lastWornAt = now;
    wearDates!.add(now);

    if (needsLaundry) {
      inLaundry = true;
    }
    save();
  }

  // Undo wear (decrement wear count)
  void undoWear() {
    if (wearCount > 0) {
      wearCount--;

      if (wearDates != null && wearDates!.isNotEmpty) {
        wearDates!.removeLast();
        lastWornAt = wearDates!.isNotEmpty ? wearDates!.last : null;
      } else {
        lastWornAt = null;
      }

      if (!needsLaundry) {
        inLaundry = false;
      }
      save();
    }
  }

  // Reset for laundry
  void resetFromLaundry() {
    wearCount = 0;
    inLaundry = false;
    save();
  }

  // Copy with method for updates
  ClothingItem copyWith({
    String? imagePath,
    int? categoryIndex,
    String? dominantColor,
    List<String>? colors,
    int? materialIndex,
    int? fitIndex,
    int? styleIndex,
    String? brand,
    String? notes,
    int? wearCount,
    int? laundryThreshold,
    bool? inLaundry,
    int? accessoryTypeIndex,
    int? sizeIndex,
    int? numericSizeIndex,
    int? footwearSizeIndex,
    int? footwearStyleIndex,
    int? patternIndex,
    List<int>? seasonIndices,
    String? customMaterialName,
    String? occasion,
    String? drapingStyle,
    String? customFitName,
    String? customStyleName,
    String? customPatternName,
    bool? isFavorite,
    List<DateTime>? wearDates,
  }) {
    return ClothingItem(
      id: id,
      imagePath: imagePath ?? this.imagePath,
      categoryIndex: categoryIndex ?? this.categoryIndex,
      dominantColor: dominantColor ?? this.dominantColor,
      colors: colors ?? this.colors,
      materialIndex: materialIndex ?? this.materialIndex,
      fitIndex: fitIndex ?? this.fitIndex,
      styleIndex: styleIndex ?? this.styleIndex,
      brand: brand ?? this.brand,
      notes: notes ?? this.notes,
      wearCount: wearCount ?? this.wearCount,
      laundryThreshold: laundryThreshold ?? this.laundryThreshold,
      inLaundry: inLaundry ?? this.inLaundry,
      createdAt: createdAt,
      lastWornAt: lastWornAt,
      accessoryTypeIndex: accessoryTypeIndex ?? this.accessoryTypeIndex,
      sizeIndex: sizeIndex ?? this.sizeIndex,
      numericSizeIndex: numericSizeIndex ?? this.numericSizeIndex,
      footwearSizeIndex: footwearSizeIndex ?? this.footwearSizeIndex,
      footwearStyleIndex: footwearStyleIndex ?? this.footwearStyleIndex,
      customMaterialName: customMaterialName ?? this.customMaterialName,
      occasion: occasion ?? this.occasion,
      drapingStyle: drapingStyle ?? this.drapingStyle,
      patternIndex: patternIndex ?? this.patternIndex,
      seasonIndices: seasonIndices ?? this.seasonIndices,
      customFitName: customFitName ?? this.customFitName,
      customStyleName: customStyleName ?? this.customStyleName,
      customPatternName: customPatternName ?? this.customPatternName,
      isFavorite: isFavorite ?? this.isFavorite,
      wearDates: wearDates ?? this.wearDates,
    );
  }
}
