import 'package:hive/hive.dart';

part 'user_profile.g.dart';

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

  UserProfile({
    required this.name,
    required this.age,
    required this.height,
    required this.weight,
    this.onboardingComplete = false,
    DateTime? createdAt,
    this.defaultLaundryThreshold = 5,
    this.defaultOutfitRepeatCount = 3,
  }) : createdAt = createdAt ?? DateTime.now();

  // Height in feet and inches
  String get heightFormatted {
    final feet = (height / 30.48).floor();
    final inches = ((height % 30.48) / 2.54).round();
    return "$feet'$inches\"";
  }

  // Weight in lbs (optional)
  double get weightInLbs => weight * 2.20462;

  // BMI calculation
  double get bmi => weight / ((height / 100) * (height / 100));

  UserProfile copyWith({
    String? name,
    int? age,
    double? height,
    double? weight,
    bool? onboardingComplete,
    int? defaultLaundryThreshold,
    int? defaultOutfitRepeatCount,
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
    );
  }
}
