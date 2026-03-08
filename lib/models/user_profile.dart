import 'package:hive/hive.dart';

part 'user_profile.g.dart';

/// User gender options
enum Gender {
  male,
  female,
  nonBinary,
  preferNotToSay;

  String get label {
    switch (this) {
      case Gender.male:
        return 'Male';
      case Gender.female:
        return 'Female';
      case Gender.nonBinary:
        return 'Non-Binary';
      case Gender.preferNotToSay:
        return 'Prefer Not to Say';
    }
  }
}

/// Height unit options
enum HeightUnit {
  cm,
  feetInches;

  String get label {
    switch (this) {
      case HeightUnit.cm:
        return 'cm';
      case HeightUnit.feetInches:
        return 'ft/in';
    }
  }
}

@HiveType(typeId: 0)
class UserProfile extends HiveObject {
  @HiveField(0)
  String name;

  @HiveField(1)
  int age;

  @HiveField(2)
  double height; // in cm

  @HiveField(3)
  double weight; // in kg

  @HiveField(4)
  bool onboardingComplete;

  @HiveField(5)
  DateTime createdAt;

  @HiveField(6)
  int defaultLaundryThreshold;

  @HiveField(7)
  int defaultOutfitRepeatCount;

  @HiveField(8)
  int? genderIndex; // Gender enum index

  @HiveField(9)
  int? heightUnitIndex; // HeightUnit enum index (default: cm)

  UserProfile({
    required this.name,
    required this.age,
    required this.height,
    required this.weight,
    this.onboardingComplete = false,
    DateTime? createdAt,
    this.defaultLaundryThreshold = 5,
    this.defaultOutfitRepeatCount = 3,
    this.genderIndex,
    this.heightUnitIndex,
  }) : createdAt = createdAt ?? DateTime.now();

  // Height in feet and inches
  String get heightFormatted {
    final feet = (height / 30.48).floor();
    final inches = ((height % 30.48) / 2.54).round();
    return "$feet'$inches\"";
  }

  // Weight in lbs (optional)
  double get weightInLbs => weight * 2.20462;

  // BMI calculation — returns null if height/weight not set to avoid NaN in JSON
  double? get bmi {
    if (height <= 0 || weight <= 0) return null;
    final h = height / 100;
    return weight / (h * h);
  }

  // Gender getter
  Gender? get gender =>
      genderIndex != null ? Gender.values[genderIndex!] : null;

  // Height unit getter
  HeightUnit get heightUnit => heightUnitIndex != null
      ? HeightUnit.values[heightUnitIndex!]
      : HeightUnit.cm;

  UserProfile copyWith({
    String? name,
    int? age,
    double? height,
    double? weight,
    bool? onboardingComplete,
    int? defaultLaundryThreshold,
    int? defaultOutfitRepeatCount,
    int? genderIndex,
    int? heightUnitIndex,
  }) {
    return UserProfile(
      name: name ?? this.name,
      age: age ?? this.age,
      height: height ?? this.height,
      weight: weight ?? this.weight,
      onboardingComplete: onboardingComplete ?? this.onboardingComplete,
      createdAt: createdAt,
      defaultLaundryThreshold:
          defaultLaundryThreshold ?? this.defaultLaundryThreshold,
      defaultOutfitRepeatCount:
          defaultOutfitRepeatCount ?? this.defaultOutfitRepeatCount,
      genderIndex: genderIndex ?? this.genderIndex,
      heightUnitIndex: heightUnitIndex ?? this.heightUnitIndex,
    );
  }
}
