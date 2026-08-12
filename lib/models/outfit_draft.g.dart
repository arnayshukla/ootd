// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'outfit_draft.dart';

class OutfitDraftAdapter extends TypeAdapter<OutfitDraft> {
  @override
  final int typeId = 3;

  @override
  OutfitDraft read(BinaryReader reader) {
    final fieldCount = reader.readByte();
    final fields = <int, dynamic>{
      for (var i = 0; i < fieldCount; i++) reader.readByte(): reader.read(),
    };
    return OutfitDraft(
      id: fields[0] as String?,
      itemIdsBySlot:
          (fields[1] as Map?)?.cast<String, String>() ?? <String, String>{},
      pinnedSlots: (fields[2] as List?)?.cast<String>() ?? <String>[],
      anchorItemId: fields[3] as String?,
      occasionIndex: fields[4] as int? ?? 0,
      timeOfDayIndex: fields[5] as int? ?? 0,
      lastInstruction: fields[6] as String?,
      createdAt: fields[7] as DateTime?,
      updatedAt: fields[8] as DateTime?,
      creationMode: fields[9] as String? ?? 'manual',
      aiInteractionCount: fields[10] as int? ?? 0,
      acceptedSuggestionCount: fields[11] as int? ?? 0,
    );
  }

  @override
  void write(BinaryWriter writer, OutfitDraft obj) {
    writer
      ..writeByte(12)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.itemIdsBySlot)
      ..writeByte(2)
      ..write(obj.pinnedSlots)
      ..writeByte(3)
      ..write(obj.anchorItemId)
      ..writeByte(4)
      ..write(obj.occasionIndex)
      ..writeByte(5)
      ..write(obj.timeOfDayIndex)
      ..writeByte(6)
      ..write(obj.lastInstruction)
      ..writeByte(7)
      ..write(obj.createdAt)
      ..writeByte(8)
      ..write(obj.updatedAt)
      ..writeByte(9)
      ..write(obj.creationMode)
      ..writeByte(10)
      ..write(obj.aiInteractionCount)
      ..writeByte(11)
      ..write(obj.acceptedSuggestionCount);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OutfitDraftAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
