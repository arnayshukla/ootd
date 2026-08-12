// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'wardrobe_import_draft.dart';

class WardrobeImportItemDraftAdapter
    extends TypeAdapter<WardrobeImportItemDraft> {
  @override
  final int typeId = 5;

  @override
  WardrobeImportItemDraft read(BinaryReader reader) {
    final fieldCount = reader.readByte();
    final fields = <int, dynamic>{
      for (var i = 0; i < fieldCount; i++) reader.readByte(): reader.read(),
    };
    return WardrobeImportItemDraft(
      id: fields[0] as String?,
      sourcePath: fields[1] as String? ?? '',
      editedPath: fields[2] as String?,
      statusIndex: fields[3] as int? ?? 0,
      suggestedCategoryIndex: fields[4] as int?,
      chosenCategoryIndex: fields[5] as int?,
      confidence: (fields[6] as num?)?.toDouble(),
      dominantColor: fields[7] as String?,
      colors: (fields[8] as List?)?.cast<String>() ?? const [],
      errorCode: fields[9] as String?,
      selected: fields[10] as bool? ?? true,
      createdAt: fields[11] as DateTime?,
      updatedAt: fields[12] as DateTime?,
      materialIndex: fields[13] as int?,
      fitIndex: fields[14] as int?,
      styleIndex: fields[15] as int?,
      patternIndex: fields[16] as int?,
      seasonIndices: (fields[17] as List?)?.cast<int>() ?? const [],
      brand: fields[18] as String?,
      notes: fields[19] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, WardrobeImportItemDraft obj) {
    writer
      ..writeByte(20)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.sourcePath)
      ..writeByte(2)
      ..write(obj.editedPath)
      ..writeByte(3)
      ..write(obj.statusIndex)
      ..writeByte(4)
      ..write(obj.suggestedCategoryIndex)
      ..writeByte(5)
      ..write(obj.chosenCategoryIndex)
      ..writeByte(6)
      ..write(obj.confidence)
      ..writeByte(7)
      ..write(obj.dominantColor)
      ..writeByte(8)
      ..write(obj.colors)
      ..writeByte(9)
      ..write(obj.errorCode)
      ..writeByte(10)
      ..write(obj.selected)
      ..writeByte(11)
      ..write(obj.createdAt)
      ..writeByte(12)
      ..write(obj.updatedAt)
      ..writeByte(13)
      ..write(obj.materialIndex)
      ..writeByte(14)
      ..write(obj.fitIndex)
      ..writeByte(15)
      ..write(obj.styleIndex)
      ..writeByte(16)
      ..write(obj.patternIndex)
      ..writeByte(17)
      ..write(obj.seasonIndices)
      ..writeByte(18)
      ..write(obj.brand)
      ..writeByte(19)
      ..write(obj.notes);
  }
}

class WardrobeImportDraftAdapter extends TypeAdapter<WardrobeImportDraft> {
  @override
  final int typeId = 4;

  @override
  WardrobeImportDraft read(BinaryReader reader) {
    final fieldCount = reader.readByte();
    final fields = <int, dynamic>{
      for (var i = 0; i < fieldCount; i++) reader.readByte(): reader.read(),
    };
    return WardrobeImportDraft(
      id: fields[0] as String?,
      source: fields[1] as String? ?? 'unknown',
      items: (fields[2] as List?)?.cast<WardrobeImportItemDraft>() ?? const [],
      createdAt: fields[3] as DateTime?,
      updatedAt: fields[4] as DateTime?,
      entryPoint: fields[5] as String? ?? 'wardrobe',
      firstRun: fields[6] as bool? ?? false,
    );
  }

  @override
  void write(BinaryWriter writer, WardrobeImportDraft obj) {
    writer
      ..writeByte(7)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.source)
      ..writeByte(2)
      ..write(obj.items)
      ..writeByte(3)
      ..write(obj.createdAt)
      ..writeByte(4)
      ..write(obj.updatedAt)
      ..writeByte(5)
      ..write(obj.entryPoint)
      ..writeByte(6)
      ..write(obj.firstRun);
  }
}
