// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user_profile.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class UserProfileAdapter extends TypeAdapter<UserProfile> {
  @override
  final int typeId = 0;

  @override
  UserProfile read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return UserProfile(
      name: fields[0] as String,
      age: fields[1] as int,
      height: fields[2] as double,
      weight: fields[3] as double,
      onboardingComplete: fields[4] as bool,
      createdAt: fields[5] as DateTime?,
      defaultLaundryThreshold: fields[6] as int,
      defaultOutfitRepeatCount: fields[7] as int,
      genderIndex: fields[8] as int?,
      heightUnitIndex: fields[9] as int?,
    );
  }

  @override
  void write(BinaryWriter writer, UserProfile obj) {
    writer
      ..writeByte(10)
      ..writeByte(0)
      ..write(obj.name)
      ..writeByte(1)
      ..write(obj.age)
      ..writeByte(2)
      ..write(obj.height)
      ..writeByte(3)
      ..write(obj.weight)
      ..writeByte(4)
      ..write(obj.onboardingComplete)
      ..writeByte(5)
      ..write(obj.createdAt)
      ..writeByte(6)
      ..write(obj.defaultLaundryThreshold)
      ..writeByte(7)
      ..write(obj.defaultOutfitRepeatCount)
      ..writeByte(8)
      ..write(obj.genderIndex)
      ..writeByte(9)
      ..write(obj.heightUnitIndex);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserProfileAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
