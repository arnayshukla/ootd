// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'clothing_item.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class ClothingItemAdapter extends TypeAdapter<ClothingItem> {
  @override
  final int typeId = 1;

  @override
  ClothingItem read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ClothingItem(
      id: fields[0] as String?,
      imagePath: fields[1] as String,
      categoryIndex: fields[2] as int,
      dominantColor: fields[3] as String?,
      colors: (fields[4] as List?)?.cast<String>(),
      materialIndex: fields[5] as int?,
      fitIndex: fields[6] as int?,
      styleIndex: fields[7] as int?,
      brand: fields[8] as String?,
      notes: fields[9] as String?,
      wearCount: fields[10] as int,
      laundryThreshold: fields[11] as int,
      inLaundry: fields[12] as bool,
      createdAt: fields[13] as DateTime?,
      lastWornAt: fields[14] as DateTime?,
      accessoryTypeIndex: fields[15] as int?,
      sizeIndex: fields[16] as int?,
      numericSizeIndex: fields[17] as int?,
      footwearSizeIndex: fields[18] as int?,
      customMaterialName: fields[19] as String?,
      occasion: fields[20] as String?,
      drapingStyle: fields[21] as String?,
      patternIndex: fields[22] as int?,
      seasonIndices: (fields[23] as List?)?.cast<int>(),
      footwearStyleIndex: fields[24] as int?,
      customFitName: fields[25] as String?,
      customStyleName: fields[26] as String?,
      customPatternName: fields[27] as String?,
      isFavorite: fields[28] as bool,
      wearDates: (fields[29] as List?)?.cast<DateTime>(),
    );
  }

  @override
  void write(BinaryWriter writer, ClothingItem obj) {
    writer
      ..writeByte(30)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.imagePath)
      ..writeByte(2)
      ..write(obj.categoryIndex)
      ..writeByte(3)
      ..write(obj.dominantColor)
      ..writeByte(4)
      ..write(obj.colors)
      ..writeByte(5)
      ..write(obj.materialIndex)
      ..writeByte(6)
      ..write(obj.fitIndex)
      ..writeByte(7)
      ..write(obj.styleIndex)
      ..writeByte(8)
      ..write(obj.brand)
      ..writeByte(9)
      ..write(obj.notes)
      ..writeByte(10)
      ..write(obj.wearCount)
      ..writeByte(11)
      ..write(obj.laundryThreshold)
      ..writeByte(12)
      ..write(obj.inLaundry)
      ..writeByte(13)
      ..write(obj.createdAt)
      ..writeByte(14)
      ..write(obj.lastWornAt)
      ..writeByte(15)
      ..write(obj.accessoryTypeIndex)
      ..writeByte(16)
      ..write(obj.sizeIndex)
      ..writeByte(17)
      ..write(obj.numericSizeIndex)
      ..writeByte(18)
      ..write(obj.footwearSizeIndex)
      ..writeByte(19)
      ..write(obj.customMaterialName)
      ..writeByte(20)
      ..write(obj.occasion)
      ..writeByte(21)
      ..write(obj.drapingStyle)
      ..writeByte(22)
      ..write(obj.patternIndex)
      ..writeByte(23)
      ..write(obj.seasonIndices)
      ..writeByte(24)
      ..write(obj.footwearStyleIndex)
      ..writeByte(25)
      ..write(obj.customFitName)
      ..writeByte(26)
      ..write(obj.customStyleName)
      ..writeByte(27)
      ..write(obj.customPatternName)
      ..writeByte(28)
      ..write(obj.isFavorite)
      ..writeByte(29)
      ..write(obj.wearDates);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ClothingItemAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
