// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'outfit.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class OutfitAdapter extends TypeAdapter<Outfit> {
  @override
  final int typeId = 2;

  @override
  Outfit read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return Outfit(
      id: fields[0] as String?,
      itemIds: (fields[1] as List).cast<String>(),
      occasionIndex: fields[2] as int,
      timeOfDayIndex: fields[3] as int,
      name: fields[4] as String?,
      wearCount: fields[5] as int,
      repeatAfterCount: fields[6] as int,
      createdAt: fields[7] as DateTime?,
      lastWornAt: fields[8] as DateTime?,
      isFavorite: fields[9] as bool,
      aiGenerated: fields[10] as bool?,
      aiReasoning: fields[11] as String?,
      aiFormula: fields[12] as String?,
      aiOccasionFit: fields[13] as String?,
      aiSilhouetteLogic: fields[14] as String?,
      aiColorLogic: fields[15] as String?,
      aiComfortPracticality: fields[16] as String?,
      aiRank: fields[17] as int?,
      creationMode: fields[18] as String?,
      anchorItemId: fields[19] as String?,
      aiInteractionCount: fields[20] as int?,
      acceptedSuggestionCount: fields[21] as int?,
    );
  }

  @override
  void write(BinaryWriter writer, Outfit obj) {
    writer
      ..writeByte(22)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.itemIds)
      ..writeByte(2)
      ..write(obj.occasionIndex)
      ..writeByte(3)
      ..write(obj.timeOfDayIndex)
      ..writeByte(4)
      ..write(obj.name)
      ..writeByte(5)
      ..write(obj.wearCount)
      ..writeByte(6)
      ..write(obj.repeatAfterCount)
      ..writeByte(7)
      ..write(obj.createdAt)
      ..writeByte(8)
      ..write(obj.lastWornAt)
      ..writeByte(9)
      ..write(obj.isFavorite)
      ..writeByte(10)
      ..write(obj.aiGenerated)
      ..writeByte(11)
      ..write(obj.aiReasoning)
      ..writeByte(12)
      ..write(obj.aiFormula)
      ..writeByte(13)
      ..write(obj.aiOccasionFit)
      ..writeByte(14)
      ..write(obj.aiSilhouetteLogic)
      ..writeByte(15)
      ..write(obj.aiColorLogic)
      ..writeByte(16)
      ..write(obj.aiComfortPracticality)
      ..writeByte(17)
      ..write(obj.aiRank)
      ..writeByte(18)
      ..write(obj.creationMode)
      ..writeByte(19)
      ..write(obj.anchorItemId)
      ..writeByte(20)
      ..write(obj.aiInteractionCount)
      ..writeByte(21)
      ..write(obj.acceptedSuggestionCount);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OutfitAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
