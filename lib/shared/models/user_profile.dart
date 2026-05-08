import 'package:flutter/material.dart' show TimeOfDay;

enum Gender {
  male('남'),
  female('여');

  final String label;
  const Gender(this.label);
}

class UserProfile {
  final DateTime birthDate;
  final Gender gender;
  final TimeOfDay? birthTime;

  const UserProfile({
    required this.birthDate,
    required this.gender,
    this.birthTime,
  });

  Map<String, dynamic> toJson() => {
        'birthDate': birthDate.toIso8601String(),
        'gender': gender.name,
        if (birthTime != null)
          'birthTime': '${birthTime!.hour}:${birthTime!.minute}',
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final timeStr = json['birthTime'] as String?;
    TimeOfDay? time;
    if (timeStr != null) {
      final parts = timeStr.split(':');
      time = TimeOfDay(
        hour: int.parse(parts[0]),
        minute: int.parse(parts[1]),
      );
    }
    return UserProfile(
      birthDate: DateTime.parse(json['birthDate'] as String),
      gender: Gender.values.byName(json['gender'] as String),
      birthTime: time,
    );
  }
}
