import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/notification_item_rx.dart';
import '../services/firestore_collections.dart';

class NotificationsRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection(FirestoreCollections.notifications);

  /// Streams notifications targeted for a specific role and/or recipient ID.
  /// Strictly isolates roles:
  /// - Patients ONLY receive notifications explicitly sent to 'patient' or 'all' with matching phone.
  /// - Doctors receive notifications sent to 'doctor' with matching doctorId, 'both', 'all', or 'all_staff'.
  /// - Receptionists receive notifications sent to 'receptionist', 'all', or 'all_staff'.
  /// - Admins receive all notifications.
  Stream<List<NotificationItemRx>> streamNotifications({
    required String role,
    required String recipientId,
  }) {
    try {
      return _collection
          .orderBy('createdAt', descending: true)
          .limit(100)
          .snapshots()
          .map((snapshot) {
        final list = <NotificationItemRx>[];
        final isStaff = role == 'doctor' || role == 'receptionist' || role == 'admin';

        for (final doc in snapshot.docs) {
          final item = NotificationItemRx.fromJson(doc.data());

          // 1. Strict Role Guard
          if (role == 'patient') {
            // Patient must NEVER see doctor, receptionist, or all_staff notifications
            if (item.recipientRole == 'doctor' ||
                item.recipientRole == 'receptionist' ||
                item.recipientRole == 'all_staff') {
              continue;
            }
            if (item.recipientRole != 'patient' && item.recipientRole != 'all') {
              continue;
            }
          } else if (role == 'doctor') {
            if (item.recipientRole != 'doctor' &&
                item.recipientRole != 'all_staff' &&
                item.recipientRole != 'all') {
              continue;
            }
          } else if (role == 'receptionist') {
            if (item.recipientRole != 'receptionist' &&
                item.recipientRole != 'all_staff' &&
                item.recipientRole != 'all') {
              continue;
            }
          }

          // 2. Strict ID Guard
          bool idMatch = false;
          if (role == 'admin') {
            idMatch = true;
          } else if (item.recipientRole == 'all_staff' && isStaff) {
            idMatch = true;
          } else if (item.recipientId == 'all' || item.recipientId == 'both') {
            idMatch = true;
          } else if (role == 'receptionist') {
            idMatch = true; // Receptionist events are clinic-wide
          } else if (role == 'doctor') {
            final normUserDoc = recipientId.toLowerCase().trim();
            final normItemDoc = item.recipientId.toLowerCase().trim();
            idMatch = normItemDoc.isEmpty ||
                normItemDoc == 'all' ||
                normItemDoc == 'both' ||
                normItemDoc == normUserDoc ||
                (normUserDoc.contains('ramprasath') && normItemDoc.contains('ramprasath')) ||
                (normUserDoc.contains('anuradha') && normItemDoc.contains('anuradha'));
          } else if (role == 'patient') {
            final cleanUserPhone = recipientId.replaceAll(RegExp(r'\D'), '');
            final cleanItemPhone = item.recipientId.replaceAll(RegExp(r'\D'), '');
            if (cleanUserPhone.isEmpty || cleanItemPhone.isEmpty) {
              idMatch = false;
            } else if (cleanUserPhone == cleanItemPhone) {
              idMatch = true;
            } else if (cleanUserPhone.length >= 10 && cleanItemPhone.length >= 10) {
              idMatch = cleanUserPhone.substring(cleanUserPhone.length - 10) ==
                  cleanItemPhone.substring(cleanItemPhone.length - 10);
            }
          }

          if (idMatch) {
            list.add(item);
          }
        }
        return list;
      }).handleError((error) {
        debugPrint('streamNotifications stream notice: $error');
        return <NotificationItemRx>[];
      });
    } catch (e) {
      debugPrint('streamNotifications error: $e');
      return const Stream.empty();
    }
  }

  /// Dispatches a notification to Firestore.
  Future<void> sendNotification(NotificationItemRx notif) async {
    try {
      await _collection.doc(notif.id).set(notif.toJson(), SetOptions(merge: true));
      debugPrint('Dispatched notification [${notif.type}] to ${notif.recipientRole}:${notif.recipientId}');
    } catch (e) {
      debugPrint('sendNotification error: $e');
    }
  }

  /// Marks a notification as read.
  Future<void> markAsRead(String notifId) async {
    try {
      await _collection.doc(notifId).update({'isRead': true});
    } catch (e) {
      debugPrint('markAsRead error: $e');
    }
  }

  /// Marks all notifications as read for a recipient.
  Future<void> markAllAsRead({
    required String role,
    required String recipientId,
  }) async {
    try {
      final snap = await _collection.where('isRead', isEqualTo: false).get();
      final batch = _firestore.batch();
      for (final doc in snap.docs) {
        final item = NotificationItemRx.fromJson(doc.data());
        if (role == 'patient') {
          if (item.recipientRole != 'patient' && item.recipientRole != 'all') continue;
          final cleanUserPhone = recipientId.replaceAll(RegExp(r'\D'), '');
          final cleanItemPhone = item.recipientId.replaceAll(RegExp(r'\D'), '');
          if (cleanUserPhone.isNotEmpty &&
              cleanItemPhone.isNotEmpty &&
              (cleanUserPhone == cleanItemPhone ||
                  (cleanUserPhone.length >= 10 &&
                      cleanItemPhone.length >= 10 &&
                      cleanUserPhone.substring(cleanUserPhone.length - 10) ==
                          cleanItemPhone.substring(cleanItemPhone.length - 10)))) {
            batch.update(doc.reference, {'isRead': true});
          }
        } else if (role == 'receptionist') {
          if (item.recipientRole == 'receptionist' ||
              item.recipientRole == 'all_staff' ||
              item.recipientRole == 'all') {
            batch.update(doc.reference, {'isRead': true});
          }
        } else if (role == 'doctor') {
          if (item.recipientRole == 'all_staff' || item.recipientRole == 'all') {
            batch.update(doc.reference, {'isRead': true});
          } else if (item.recipientRole == 'doctor') {
            final normUserDoc = recipientId.toLowerCase().trim();
            final normItemDoc = item.recipientId.toLowerCase().trim();
            if (normItemDoc.isEmpty ||
                normItemDoc == 'all' ||
                normItemDoc == 'both' ||
                normItemDoc == normUserDoc ||
                (normUserDoc.contains('ramprasath') && normItemDoc.contains('ramprasath')) ||
                (normUserDoc.contains('anuradha') && normItemDoc.contains('anuradha'))) {
              batch.update(doc.reference, {'isRead': true});
            }
          }
        } else if (role == 'admin') {
          batch.update(doc.reference, {'isRead': true});
        }
      }
      await batch.commit();
    } catch (e) {
      debugPrint('markAllAsRead error: $e');
    }
  }
}
