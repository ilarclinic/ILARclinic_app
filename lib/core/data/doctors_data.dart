import 'package:flutter/material.dart';
import '../models/doctor_model.dart';

/// Static repository of ILAR Clinic specialists and their schedules.
class DoctorsData {
  DoctorsData._();

  static const Doctor ramprasath = Doctor(
    id: 'ramprasath',
    name: 'Dr. D. R. Ramprasath',
    specialty: 'Orthopaedics',
    specialtySubtitle: 'Orthopaedics & Joint Replacement',
    initials: 'DR',
    credentials:
        'MS Ortho, D.Ortho · Professor of Orthopaedics, Stanley Medical College',
    shortBio:
        'Senior Orthopaedic Surgeon and Professor of Orthopaedics at Stanley Medical College with 20+ years of clinical excellence in trauma care, joint replacement, spine disorders, and sports injury management.',
    photoAsset: 'assets/docphoto/ramprasathpfp.jpeg',
    schedule: [
      DoctorSession(
        id: 'ram_bb_road',
        locationName: 'ILAR Clinic – Perambur (BB Road)',
        address:
            '106, 105/1, BB Rd, opp. Aavin Parlour, Chinnaiyan Colony, Perambur, Chennai 600011',
        weekdays: [1, 2, 3, 4, 5, 6], // Mon - Sat
        daysLabel: 'Mon – Sat',
        start: TimeOfDay(hour: 18, minute: 0),
        end: TimeOfDay(hour: 21, minute: 0),
        timeLabel: '6:00 PM – 9:00 PM',
        slotGroups: [
          TimeSlotGroup(
            title: 'Evening',
            timeRange: '6 PM – 9 PM',
            isMorning: false,
            slots: [
              '6:00 PM',
              '6:30 PM',
              '7:00 PM',
              '7:30 PM',
              '8:00 PM',
              '8:30 PM',
            ],
          ),
        ],
        temporarilyUnavailable: false,
      ),
    ],
  );

  static const Doctor anuradha = Doctor(
    id: 'anuradha',
    name: 'Dr. L. V. Anuradha',
    specialty: "Women's Health",
    specialtySubtitle: 'Obstetrics & Gynaecology, Infertility',
    initials: 'LA',
    credentials:
        'DGO, DNB (OG), DRM (UKSH, Germany) · Obstetrician & Gynaecologist',
    shortBio:
        'Reproductive Medicine and Women\'s Health specialist with advanced training from Germany. Dedicated to compassionate prenatal care, infertility management, and women\'s preventive wellness.',
    photoAsset: 'assets/docphoto/anuradhapfp.jpeg',
    schedule: [
      DoctorSession(
        id: 'anu_bb_road',
        locationName: 'Perambur BB Road Clinic',
        address:
            '106, 105/1, BB Rd, opp. Aavin Parlour, Chinnaiyan Colony, Perambur, Chennai 600011',
        weekdays: [3, 6], // Wed & Sat
        daysLabel: 'Wed & Sat',
        start: TimeOfDay(hour: 10, minute: 0),
        end: TimeOfDay(hour: 17, minute: 0),
        timeLabel: '10 AM – 1 PM & 2 PM – 5 PM',
        slotGroups: [
          TimeSlotGroup(
            title: 'Morning',
            timeRange: '10 AM – 1 PM',
            isMorning: true,
            slots: [
              '10:00 AM',
              '10:30 AM',
              '11:00 AM',
              '11:30 AM',
              '12:00 PM',
              '12:30 PM',
            ],
          ),
          TimeSlotGroup(
            title: 'Afternoon',
            timeRange: '2 PM – 5 PM',
            isMorning: false,
            slots: [
              '2:00 PM',
              '2:30 PM',
              '3:00 PM',
              '3:30 PM',
              '4:00 PM',
              '4:30 PM',
            ],
          ),
        ],
        temporarilyUnavailable: false,
      ),
      DoctorSession(
        id: 'anu_kavarapettai',
        locationName: 'Kavarapettai Clinic',
        address: 'GNT Road, Kavarapettai, Thiruvallur',
        weekdays: [1, 5], // Mon & Fri
        daysLabel: 'Mon & Fri',
        start: TimeOfDay(hour: 10, minute: 0),
        end: TimeOfDay(hour: 13, minute: 0),
        timeLabel: '10:00 AM – 1:00 PM',
        slotGroups: [
          TimeSlotGroup(
            title: 'Morning',
            timeRange: '10 AM – 1 PM',
            isMorning: true,
            slots: [
              '10:00 AM',
              '10:30 AM',
              '11:00 AM',
              '11:30 AM',
              '12:00 PM',
              '12:30 PM',
            ],
          ),
        ],
        temporarilyUnavailable: false,
      ),
      DoctorSession(
        id: 'anu_barracks',
        locationName: 'Perambur Barracks Road',
        address: 'Barracks Rd, Perambur, Chennai',
        weekdays: [1, 2, 3, 4, 5, 6],
        daysLabel: 'Mon – Sat',
        start: TimeOfDay(hour: 18, minute: 30),
        end: TimeOfDay(hour: 20, minute: 30),
        timeLabel: '6:30 PM – 8:30 PM',
        slotGroups: [],
        temporarilyUnavailable: true,
      ),
    ],
  );

  static const List<Doctor> all = [ramprasath, anuradha];

  static Doctor? findById(String id) {
    if (id == 'ramprasath') return ramprasath;
    if (id == 'anuradha') return anuradha;
    return null;
  }
}
