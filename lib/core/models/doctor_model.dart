import 'package:flutter/material.dart';

/// Represents a medical specialist at ILAR Clinic.
class Doctor {
  final String id;
  final String name;
  final String specialty;
  final String specialtySubtitle;
  final String initials;
  final String credentials;
  final String shortBio;
  final String photoAsset;
  final List<DoctorSession> schedule;

  const Doctor({
    required this.id,
    required this.name,
    required this.specialty,
    required this.specialtySubtitle,
    required this.initials,
    required this.credentials,
    required this.shortBio,
    required this.photoAsset,
    required this.schedule,
  });
}

/// A clinic location session with schedule and availability.
class DoctorSession {
  final String id;
  final String locationName;
  final String address;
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
