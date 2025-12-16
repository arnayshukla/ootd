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
    );
  }

  @override
  void write(BinaryWriter writer, Outfit obj) {
    writer
      ..writeByte(12)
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
      ..write(obj.aiReasoning);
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
