import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ilarclinic/core/models/notification_item_rx.dart';
import 'package:ilarclinic/core/services/notification_service.dart';
import 'package:ilarclinic/core/services/patient_notification_popup_tracker.dart';

NotificationItemRx _makeNotif({
  required String id,
  String recipientRole = 'patient',
  String type = 'booking_confirmed',
  bool isRead = false,
  DateTime? createdAt,
}) {
  return NotificationItemRx(
    id: id,
    title: 'Test Title $id',
    message: 'Test Body $id',
    type: type,
    priority: NotificationPriority.high,
    recipientRole: recipientRole,
    recipientId: '+919898989898',
    createdAt: createdAt ?? DateTime(2026, 12, 14, 18, 0),
    isRead: isRead,
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PatientNotificationPopupTracker.resetForTest();
  });

  test('NotificationService channel IDs match AndroidManifest high-priority ID',
      () {
    expect(NotificationService.highPriorityChannelId,
        'ilar_clinic_high_priority');
    expect(NotificationService.defaultChannelId, 'ilar_default_channel');
  });

  test(
      'selectToPopup surfaces recent unread booking_confirmed / booking_cancelled on initial load',
      () {
    final now = DateTime(2026, 12, 14, 18, 5);
    final items = [
      _makeNotif(
        id: 'n1',
        type: 'booking_confirmed',
        createdAt: now.subtract(const Duration(minutes: 15)),
      ),
      _makeNotif(
        id: 'n2',
        type: 'booking_cancelled',
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
      _makeNotif(
        id: 'n3',
        type: 'general',
        createdAt: now.subtract(const Duration(minutes: 1)),
      ),
      _makeNotif(
        id: 'n4',
        type: 'booking_confirmed',
        isRead: true,
        createdAt: now.subtract(const Duration(minutes: 5)),
      ),
      _makeNotif(
        id: 'n5',
        type: 'booking_confirmed',
        recipientRole: 'doctor',
        createdAt: now.subtract(const Duration(minutes: 5)),
      ),
    ];

    final picked = PatientNotificationPopupTracker.selectToPopup(
      currentItems: items,
      seenIds: const {},
      isInitialLoad: true,
      now: now,
    );

    expect(picked.map((e) => e.id).toList(), ['n1', 'n2']);
  });

  test('filterAndMarkNew prevents duplicate popups across subsequent checks',
      () async {
    final now = DateTime(2026, 12, 14, 18, 5);
    final item = _makeNotif(
      id: 'n_once',
      type: 'booking_confirmed',
      createdAt: now.subtract(const Duration(minutes: 1)),
    );

    final firstPass = await PatientNotificationPopupTracker.filterAndMarkNew(
      currentItems: [item],
      isInitialLoad: true,
      now: now,
    );
    expect(firstPass.length, 1);

    final secondPass = await PatientNotificationPopupTracker.filterAndMarkNew(
      currentItems: [item],
      isInitialLoad: false,
      previousIds: const {},
      now: now,
    );
    expect(secondPass, isEmpty);
  });

  test('selectToPopup surfaces real-time stream additions within 10 minutes',
      () {
    final now = DateTime(2026, 12, 14, 18, 5);
    final existing = _makeNotif(
      id: 'old_1',
      type: 'booking_confirmed',
      createdAt: now.subtract(const Duration(minutes: 5)),
    );
    final fresh = _makeNotif(
      id: 'new_1',
      type: 'booking_cancelled',
      createdAt: now.subtract(const Duration(seconds: 5)),
    );

    final picked = PatientNotificationPopupTracker.selectToPopup(
      currentItems: [fresh, existing],
      seenIds: const {},
      isInitialLoad: false,
      previousIds: const {'old_1'},
      now: now,
    );

    expect(picked.map((e) => e.id).toList(), ['new_1']);
  });
}
