import 'package:shared_preferences/shared_preferences.dart';
import '../models/notification_item_rx.dart';

/// Tracks which patient notification IDs have already triggered a local
/// popup / floating banner so that:
/// 1) Real-time updates on ANY screen pop immediately.
/// 2) Unread `booking_confirmed` / `booking_cancelled` alerts that arrived
///    while logged out, killed, or switching roles on the same device still
///    surface once upon login/resume without repeating on future opens.
class PatientNotificationPopupTracker {
  static const String _prefsKey = 'seen_patient_popup_notif_ids_v1';
  static const int _maxStoredIds = 100;

  static final Set<String> _memorySeenIds = <String>{};
  static bool _loadedFromPrefs = false;

  static Future<Set<String>> _loadSeenIds() async {
    if (_loadedFromPrefs) return _memorySeenIds;
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_prefsKey) ?? const <String>[];
      _memorySeenIds.addAll(list);
      _loadedFromPrefs = true;
    } catch (_) {
      _loadedFromPrefs = true;
    }
    return _memorySeenIds;
  }

  static Future<void> markSeen(Iterable<String> ids) async {
    final seen = await _loadSeenIds();
    bool changed = false;
    for (final id in ids) {
      if (id.isNotEmpty && seen.add(id)) {
        changed = true;
      }
    }
    if (!changed) return;

    // Keep bounded
    while (seen.length > _maxStoredIds) {
      seen.remove(seen.first);
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefsKey, seen.toList());
    } catch (_) {}
  }

  /// Pure selection logic (easy to unit test).
  static List<NotificationItemRx> selectToPopup({
    required List<NotificationItemRx> currentItems,
    required Set<String> seenIds,
    required bool isInitialLoad,
    Set<String>? previousIds,
    DateTime? now,
  }) {
    final currentTime = now ?? DateTime.now();
    final results = <NotificationItemRx>[];

    for (final item in currentItems) {
      if (item.recipientRole != 'patient' && item.recipientRole != 'all') {
        continue;
      }
      if (item.isRead || seenIds.contains(item.id)) {
        continue;
      }

      if (isInitialLoad) {
        // On login / cold start / role switch, surface recent unread
        // doctor accept/reject notifications that arrived while away.
        final isBookingDecision = item.type == 'booking_confirmed' ||
            item.type == 'booking_cancelled';
        if (isBookingDecision &&
            currentTime.difference(item.createdAt).inHours.abs() < 24) {
          results.add(item);
          if (results.length >= 2) break;
        }
      } else {
        final isNewInStream =
            previousIds == null || !previousIds.contains(item.id);
        if (isNewInStream &&
            currentTime.difference(item.createdAt).inMinutes.abs() < 10) {
          results.add(item);
        }
      }
    }

    return results;
  }

  static Future<List<NotificationItemRx>> filterAndMarkNew({
    required List<NotificationItemRx> currentItems,
    required bool isInitialLoad,
    Set<String>? previousIds,
    DateTime? now,
  }) async {
    final seen = await _loadSeenIds();
    final toPopup = selectToPopup(
      currentItems: currentItems,
      seenIds: seen,
      isInitialLoad: isInitialLoad,
      previousIds: previousIds,
      now: now,
    );
    if (toPopup.isNotEmpty) {
      await markSeen(toPopup.map((e) => e.id));
    }
    return toPopup;
  }

  /// For unit tests only.
  static void resetForTest() {
    _memorySeenIds.clear();
    _loadedFromPrefs = false;
  }
}
