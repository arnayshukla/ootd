import 'package:hive/hive.dart';
import 'package:uuid/uuid.dart';

part 'wardrobe_import_draft.g.dart';

enum WardrobeImportStatus {
  queued,
  analyzing,
  ready,
  needsCategory,
  failed,
  saved,
}

@HiveType(typeId: 5)
class WardrobeImportItemDraft {
  @HiveField(0)
  final String id;
  @HiveField(1)
  final String sourcePath;
  @HiveField(2)
  final String? editedPath;
  @HiveField(3)
  final int statusIndex;
  @HiveField(4)
  final int? suggestedCategoryIndex;
  @HiveField(5)
  final int? chosenCategoryIndex;
  @HiveField(6)
  final double? confidence;
  @HiveField(7)
  final String? dominantColor;
  @HiveField(8)
  final List<String> colors;
  @HiveField(9)
  final String? errorCode;
  @HiveField(10)
  final bool selected;
  @HiveField(11)
  final DateTime createdAt;
  @HiveField(12)
  final DateTime updatedAt;
  @HiveField(13)
  final int? materialIndex;
  @HiveField(14)
  final int? fitIndex;
  @HiveField(15)
  final int? styleIndex;
  @HiveField(16)
  final int? patternIndex;
  @HiveField(17)
  final List<int> seasonIndices;
  @HiveField(18)
  final String? brand;
  @HiveField(19)
  final String? notes;

  WardrobeImportItemDraft({
    String? id,
    required this.sourcePath,
    this.editedPath,
    this.statusIndex = 0,
    this.suggestedCategoryIndex,
    this.chosenCategoryIndex,
    this.confidence,
    this.dominantColor,
    this.colors = const [],
    this.errorCode,
    this.selected = true,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.materialIndex,
    this.fitIndex,
    this.styleIndex,
    this.patternIndex,
    this.seasonIndices = const [],
    this.brand,
    this.notes,
  }) : id = id ?? const Uuid().v4(),
       createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();

  WardrobeImportStatus get status =>
      WardrobeImportStatus.values.elementAtOrNull(statusIndex) ??
      WardrobeImportStatus.failed;
  String get imagePath => editedPath ?? sourcePath;
  int? get categoryIndex => chosenCategoryIndex ?? suggestedCategoryIndex;
  bool get canSave =>
      selected &&
      categoryIndex != null &&
      status != WardrobeImportStatus.failed &&
      status != WardrobeImportStatus.analyzing &&
      status != WardrobeImportStatus.queued &&
      status != WardrobeImportStatus.saved;

  WardrobeImportItemDraft copyWith({
    String? editedPath,
    int? statusIndex,
    int? suggestedCategoryIndex,
    int? chosenCategoryIndex,
    bool clearChosenCategory = false,
    double? confidence,
    String? dominantColor,
    List<String>? colors,
    String? errorCode,
    bool clearError = false,
    bool? selected,
    int? materialIndex,
    int? fitIndex,
    int? styleIndex,
    int? patternIndex,
    List<int>? seasonIndices,
    String? brand,
    String? notes,
  }) {
    return WardrobeImportItemDraft(
      id: id,
      sourcePath: sourcePath,
      editedPath: editedPath ?? this.editedPath,
      statusIndex: statusIndex ?? this.statusIndex,
      suggestedCategoryIndex:
          suggestedCategoryIndex ?? this.suggestedCategoryIndex,
      chosenCategoryIndex: clearChosenCategory
          ? null
          : chosenCategoryIndex ?? this.chosenCategoryIndex,
      confidence: confidence ?? this.confidence,
      dominantColor: dominantColor ?? this.dominantColor,
      colors: colors ?? this.colors,
      errorCode: clearError ? null : errorCode ?? this.errorCode,
      selected: selected ?? this.selected,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
      materialIndex: materialIndex ?? this.materialIndex,
      fitIndex: fitIndex ?? this.fitIndex,
      styleIndex: styleIndex ?? this.styleIndex,
      patternIndex: patternIndex ?? this.patternIndex,
      seasonIndices: seasonIndices ?? this.seasonIndices,
      brand: brand ?? this.brand,
      notes: notes ?? this.notes,
    );
  }
}

@HiveType(typeId: 4)
class WardrobeImportDraft extends HiveObject {
  @HiveField(0)
  final String id;
  @HiveField(1)
  final String source;
  @HiveField(2)
  final List<WardrobeImportItemDraft> items;
  @HiveField(3)
  final DateTime createdAt;
  @HiveField(4)
  final DateTime updatedAt;
  @HiveField(5)
  final String entryPoint;
  @HiveField(6)
  final bool firstRun;

  WardrobeImportDraft({
    String? id,
    this.source = 'unknown',
    this.items = const [],
    DateTime? createdAt,
    DateTime? updatedAt,
    this.entryPoint = 'wardrobe',
    this.firstRun = false,
  }) : id = id ?? const Uuid().v4(),
       createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();

  WardrobeImportDraft copyWith({
    String? source,
    List<WardrobeImportItemDraft>? items,
    String? entryPoint,
    bool? firstRun,
  }) {
    return WardrobeImportDraft(
      id: id,
      source: source ?? this.source,
      items: items ?? this.items,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
      entryPoint: entryPoint ?? this.entryPoint,
      firstRun: firstRun ?? this.firstRun,
    );
  }
}
