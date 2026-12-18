import 'package:flutter/material.dart';

import '../../../core/models/doctor_model.dart';

/// Represents a single consultation time window for a clinic (e.g., 10:00 AM – 1:00 PM).
class ClinicTimeRangeRx {
  final int startHour; // 0..23
  final int startMinute; // 0..59
  final int endHour; // 0..23
  final int endMinute; // 0..59

  const ClinicTimeRangeRx({
    required this.startHour,
    required this.startMinute,
    required this.endHour,
    required this.endMinute,
  });

  int get startTotalMinutes => startHour * 60 + startMinute;
  int get endTotalMinutes => endHour * 60 + endMinute;

  bool get isValid => endTotalMinutes > startTotalMinutes;

  TimeOfDay get startTime => TimeOfDay(hour: startHour, minute: startMinute);
  TimeOfDay get endTime => TimeOfDay(hour: endHour, minute: endMinute);

  bool get isMorning => startHour < 12;

  String get periodTitle {
    if (startHour < 12) return 'Morning';
    if (startHour < 17) return 'Afternoon';
    return 'Evening';
  }

  String get formattedRange =>
      '${_formatTime(startHour, startMinute)} – ${_formatTime(endHour, endMinute)}';

  String get shortRange =>
      '${_formatTime(startHour, startMinute, compact: true)} – ${_formatTime(endHour, endMinute, compact: true)}';

  bool overlapsWith(ClinicTimeRangeRx other) {
    return startTotalMinutes < other.endTotalMinutes &&
        other.startTotalMinutes < endTotalMinutes;
  }

  /// Generates bookable 30-minute (or custom interval) slots strictly before endTotalMinutes.
  List<String> generateSlots({int intervalMinutes = 30}) {
    if (!isValid || intervalMinutes <= 0) return const [];
    final slots = <String>[];
    var current = startTotalMinutes;
    while (current < endTotalMinutes) {
      final h = current ~/ 60;
      final m = current % 60;
      slots.add(_formatTime(h, m));
      current += intervalMinutes;
    }
    return slots;
  }

  TimeSlotGroup toTimeSlotGroup({int intervalMinutes = 30}) {
    return TimeSlotGroup(
      title: periodTitle,
      timeRange: shortRange,
      isMorning: isMorning,
      slots: generateSlots(intervalMinutes: intervalMinutes),
    );
  }

  static String _formatTime(int hour, int minute, {bool compact = false}) {
    final period = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour % 12 == 0 ? 12 : hour % 12;
    if (compact && minute == 0) {
      return '$displayHour $period';
    }
    final minStr = minute.toString().padLeft(2, '0');
    return '$displayHour:$minStr $period';
  }

  Map<String, dynamic> toJson() => {
    'startHour': startHour,
    'startMinute': startMinute,
    'endHour': endHour,
    'endMinute': endMinute,
  };

  factory ClinicTimeRangeRx.fromJson(Map<String, dynamic> json) {
    return ClinicTimeRangeRx(
      startHour: (json['startHour'] as num?)?.toInt() ?? 10,
      startMinute: (json['startMinute'] as num?)?.toInt() ?? 0,
      endHour: (json['endHour'] as num?)?.toInt() ?? 13,
      endMinute: (json['endMinute'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Represents a doctor's configured clinic, available weekdays, Sunday leave status, and up to 3 time slots.
class DoctorClinicRx {
  final String id;
  final String doctorId;
  final String clinicName;
  final String address;
  final String mapUrl;
  final List<int>
  weekdays; // 1 = Mon .. 6 = Sat, 7 = Sun (only when isSundayLeave == false)
  final bool isSundayLeave;
  final List<ClinicTimeRangeRx> timeRanges; // 1..3 slots
  final bool isActive;
  final DateTime updatedAt;

  const DoctorClinicRx({
    required this.id,
    required this.doctorId,
    required this.clinicName,
    this.address = '',
    this.mapUrl = '',
    required this.weekdays,
    this.isSundayLeave = true,
    required this.timeRanges,
    this.isActive = true,
    required this.updatedAt,
  });

  /// Effective weekdays respecting the Sunday leave flag.
  List<int> get effectiveWeekdays {
    final set = weekdays.where((d) => d >= 1 && d <= 7).toSet();
    if (isSundayLeave) {
      set.remove(7);
    } else {
      set.add(7);
    }
    final sorted = set.toList()..sort();
    return sorted;
  }

  String get daysLabel {
    final days = effectiveWeekdays;
    if (days.isEmpty) return 'No days selected';
    const names = {
      1: 'Mon',
      2: 'Tue',
      3: 'Wed',
      4: 'Thu',
      5: 'Fri',
      6: 'Sat',
      7: 'Sun',
    };

    String base;
    if (days.length == 6 && days[0] == 1 && days[5] == 6 && !days.contains(7)) {
      base = 'Mon – Sat';
    } else if (days.length == 7) {
      base = 'Mon – Sun';
    } else {
      base = days
          .map((d) => names[d] ?? '')
          .where((s) => s.isNotEmpty)
          .join(', ');
    }

    return isSundayLeave ? '$base (Sun Leave)' : base;
  }

  String get timeLabel {
    if (timeRanges.isEmpty) return 'No timings set';
    return timeRanges.map((r) => r.formattedRange).join(' · ');
  }

  DoctorSession toDoctorSession() {
    final sortedRanges = [...timeRanges]
      ..sort((a, b) => a.startTotalMinutes.compareTo(b.startTotalMinutes));
    final firstRange = sortedRanges.isNotEmpty
        ? sortedRanges.first
        : const ClinicTimeRangeRx(
            startHour: 10,
            startMinute: 0,
            endHour: 13,
            endMinute: 0,
          );
    final lastRange = sortedRanges.isNotEmpty ? sortedRanges.last : firstRange;

    return DoctorSession(
      id: id,
      locationName: clinicName,
      address: address,
      mapUrl: mapUrl,
      weekdays: effectiveWeekdays,
      daysLabel: daysLabel,
      start: firstRange.startTime,
      end: lastRange.endTime,
      timeLabel: timeLabel,
      slotGroups: sortedRanges.map((r) => r.toTimeSlotGroup()).toList(),
      temporarilyUnavailable: !isActive,
    );
  }

  DoctorClinicRx copyWith({
    String? id,
    String? doctorId,
    String? clinicName,
    String? address,
    String? mapUrl,
    List<int>? weekdays,
    bool? isSundayLeave,
    List<ClinicTimeRangeRx>? timeRanges,
    bool? isActive,
    DateTime? updatedAt,
  }) {
    return DoctorClinicRx(
      id: id ?? this.id,
      doctorId: doctorId ?? this.doctorId,
      clinicName: clinicName ?? this.clinicName,
      address: address ?? this.address,
      mapUrl: mapUrl ?? this.mapUrl,
      weekdays: weekdays ?? this.weekdays,
      isSundayLeave: isSundayLeave ?? this.isSundayLeave,
      timeRanges: timeRanges ?? this.timeRanges,
      isActive: isActive ?? this.isActive,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'doctorId': doctorId,
    'clinicName': clinicName,
    'address': address,
    'mapUrl': mapUrl,
    'weekdays': effectiveWeekdays,
    'isSundayLeave': isSundayLeave,
    'timeRanges': timeRanges.map((t) => t.toJson()).toList(),
    'isActive': isActive,
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory DoctorClinicRx.fromJson(Map<String, dynamic> json) {
    final rawDays =
        (json['weekdays'] as List?)?.map((e) => (e as num).toInt()).toList() ??
        <int>[];
    final rawRanges =
        (json['timeRanges'] as List?)
            ?.whereType<Map>()
            .map(
              (m) => ClinicTimeRangeRx.fromJson(Map<String, dynamic>.from(m)),
            )
            .toList() ??
        <ClinicTimeRangeRx>[];
    final parsedUpdated = json['updatedAt'] is String
        ? DateTime.tryParse(json['updatedAt'] as String)
        : null;
    final rawAddress = json['address'] as String? ?? '';
    final rawClinicName = json['clinicName'] as String? ?? '';
    final rawMapUrl = json['mapUrl'] as String? ?? '';
    final isBbRoadBranch =
        '$rawClinicName $rawAddress'.toLowerCase().contains('bb road') ||
        '$rawClinicName $rawAddress'.toLowerCase().contains('bb rd') ||
        rawAddress.contains('105/1');
    final resolvedMapUrl = rawMapUrl.isNotEmpty
        ? rawMapUrl
        : ((rawAddress.startsWith('http://') ||
                  rawAddress.startsWith('https://'))
              ? rawAddress
              : (isBbRoadBranch
                    ? 'https://maps.app.goo.gl/rGD4Yh23aTX3q3eF7'
                    : ''));

    return DoctorClinicRx(
      id: json['id'] as String? ?? '',
      doctorId: json['doctorId'] as String? ?? '',
      clinicName: json['clinicName'] as String? ?? '',
      address: rawAddress,
      mapUrl: resolvedMapUrl,
      weekdays: rawDays,
      isSundayLeave: json['isSundayLeave'] as bool? ?? true,
      timeRanges: rawRanges,
      isActive: json['isActive'] as bool? ?? true,
      updatedAt: parsedUpdated ?? DateTime.now(),
    );
  }
}
