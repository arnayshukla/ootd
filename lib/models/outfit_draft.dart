import 'package:hive/hive.dart';
import 'package:uuid/uuid.dart';

part 'outfit_draft.g.dart';

@HiveType(typeId: 3)
class OutfitDraft extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final Map<String, String> itemIdsBySlot;

  @HiveField(2)
  final List<String> pinnedSlots;

  @HiveField(3)
  final String? anchorItemId;

  @HiveField(4)
  final int occasionIndex;

  @HiveField(5)
  final int timeOfDayIndex;

  @HiveField(6)
  final String? lastInstruction;

  @HiveField(7)
  final DateTime createdAt;

  @HiveField(8)
  final DateTime updatedAt;

  @HiveField(9)
  final String creationMode;

  @HiveField(10)
  final int aiInteractionCount;

  @HiveField(11)
  final int acceptedSuggestionCount;

  OutfitDraft({
    String? id,
    required this.itemIdsBySlot,
    this.pinnedSlots = const [],
    this.anchorItemId,
    this.occasionIndex = 0,
    this.timeOfDayIndex = 0,
    this.lastInstruction,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.creationMode = 'manual',
    this.aiInteractionCount = 0,
    this.acceptedSuggestionCount = 0,
  }) : id = id ?? const Uuid().v4(),
       createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();
}
