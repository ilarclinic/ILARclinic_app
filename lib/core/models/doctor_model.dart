import 'package:flutter/material.dart';

/// Represents a medical specialist at ILAR Clinic.
class Doctor {
  final String id;
  final String name;
  final String roleTag; // e.g. 'Junior Doctor', 'Senior Consultant'
  final String specialty;
  final String specialtySubtitle;
  final String initials;
  final String credentials;
  final String shortBio;
  final String photoAsset;
  final String phone;
  final bool isActive;
  final bool isCore;
  final List<DoctorSession> schedule;

  const Doctor({
    required this.id,
    required this.name,
    this.roleTag = '',
    required this.specialty,
    required this.specialtySubtitle,
    required this.initials,
    required this.credentials,
    required this.shortBio,
    required this.photoAsset,
    this.phone = '',
    this.isActive = true,
    this.isCore = false,
    required this.schedule,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'roleTag': roleTag,
        'specialty': specialty,
        'specialtySubtitle': specialtySubtitle,
        'initials': initials,
        'credentials': credentials,
        'shortBio': shortBio,
        'photoAsset': photoAsset,
        'phone': phone,
        'isActive': isActive,
        'isCore': isCore,
      };

  factory Doctor.fromJson(Map<String, dynamic> json) {
    final name = (json['name'] as String? ?? '').trim();
    final rawInitials = (json['initials'] as String? ?? '').trim();
    final computedInitials = rawInitials.isNotEmpty
        ? rawInitials
        : _deriveInitials(name);
    final specialty = (json['specialty'] as String? ?? 'General Medicine').trim();
    return Doctor(
      id: (json['id'] as String? ?? '').trim(),
      name: name,
      roleTag: (json['roleTag'] as String? ?? '').trim(),
      specialty: specialty,
      specialtySubtitle:
          (json['specialtySubtitle'] as String? ?? specialty).trim(),
      initials: computedInitials,
      credentials: (json['credentials'] as String? ?? '').trim(),
      shortBio: (json['shortBio'] as String? ?? '').trim(),
      photoAsset: (json['photoAsset'] as String? ?? '').trim(),
      phone: (json['phone'] as String? ?? '').trim(),
      isActive: json['isActive'] as bool? ?? true,
      isCore: json['isCore'] as bool? ?? false,
      schedule: const [],
    );
  }

  static String _deriveInitials(String name) {
    final parts = name
        .replaceAll(RegExp(r'^Dr\.?\s*', caseSensitive: false), '')
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'DR';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}

/// A clinic location session with schedule and availability.
class DoctorSession {
  final String id;
  final String locationName;
  final String address;
  final String mapUrl;
  final List<int> weekdays; // 1 = Monday, 7 = Sunday per DateTime.weekday
  final String daysLabel;
  final TimeOfDay start;
  final TimeOfDay end;
  final String timeLabel;
  final List<TimeSlotGroup> slotGroups;
  final bool temporarilyUnavailable;

  const DoctorSession({
    required this.id,
    required this.locationName,
    required this.address,
    this.mapUrl = '',
    required this.weekdays,
    required this.daysLabel,
    required this.start,
    required this.end,
    required this.timeLabel,
    this.slotGroups = const [],
    this.temporarilyUnavailable = false,
  });
}

/// A group of bookable time slots (e.g. Morning vs Afternoon).
class TimeSlotGroup {
  final String title;
  final String timeRange;
  final bool isMorning;
  final List<String> slots;

  const TimeSlotGroup({
    required this.title,
    required this.timeRange,
    required this.isMorning,
    required this.slots,
  });
}
