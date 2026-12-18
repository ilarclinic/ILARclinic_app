import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../providers/session_provider.dart';
import '../providers/user_provider.dart';

class SavedSessionSnapshot {
  final SessionState session;
  final UserProfile? userProfile;
  final bool hasCompletedProfile;

  const SavedSessionSnapshot({
    required this.session,
    this.userProfile,
    this.hasCompletedProfile = true,
  });
}

/// Persists the active authenticated user session locally on the device
/// so the app remembers who is logged in across app kills and restarts
/// until the user explicitly logs out or uninstalls the app.
class SessionPersistenceService {
  SessionPersistenceService._();

  static const String _storageKey = 'ilar_saved_session_v1';
  static Future<void> _writeChain = Future<void>.value();

  static Future<void> _enqueueWrite(Future<void> Function() task) {
    final next = _writeChain.then((_) => task(), onError: (_) => task());
    _writeChain = next.catchError((_) {});
    return next;
  }

  static Future<SavedSessionSnapshot?> loadSavedSession() async {
    await _writeChain;
    return _readRawSnapshot();
  }

  static Future<SavedSessionSnapshot?> _readRawSnapshot() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.trim().isEmpty) return null;

      final map = jsonDecode(raw) as Map<String, dynamic>;
      final roleName = map['role'] as String? ?? '';
      final role = UserRole.values.firstWhere(
        (r) => r.name == roleName,
        orElse: () => UserRole.unauthenticated,
      );
      if (role == UserRole.unauthenticated) return null;

      final phone = map['phone'] as String? ?? '';
      if (phone.trim().isEmpty) return null;

      final session = SessionState(
        phone: phone,
        role: role,
        name: map['name'] as String? ?? '',
        uid: map['uid'] as String? ?? '',
      );

      UserProfile? profile;
      final profileMap = map['userProfile'];
      if (profileMap is Map) {
        final p = Map<String, dynamic>.from(profileMap);
        final dobStr = p['dob'] as String?;
        profile = UserProfile(
          fullName: p['fullName'] as String? ?? '',
          phone: p['phone'] as String? ?? phone,
          dob: (dobStr != null ? DateTime.tryParse(dobStr) : null) ??
              DateTime(2000, 1, 1),
          gender: p['gender'] as String? ?? '',
          email: p['email'] as String?,
          isFamilyMember: p['isFamilyMember'] as bool? ?? false,
          guardianName: p['guardianName'] as String?,
          relationship: p['relationship'] as String?,
          bloodGroup: p['bloodGroup'] as String? ?? '',
          allergies: p['allergies'] as String? ?? '',
          emergencyContact: p['emergencyContact'] as String? ?? '',
          city: p['city'] as String? ?? 'Chennai',
        );
      }

      final hasCompletedProfile = map['hasCompletedProfile'] as bool? ?? true;
      return SavedSessionSnapshot(
        session: session,
        userProfile: profile,
        hasCompletedProfile: hasCompletedProfile,
      );
    } catch (e) {
      debugPrint('SessionPersistenceService.loadSavedSession notice: $e');
      return null;
    }
  }

  static Future<void> saveSession({
    required SessionState session,
    UserProfile? userProfile,
    bool? hasCompletedProfile,
  }) {
    return _enqueueWrite(() async {
      await _writeSessionInternal(
        session: session,
        userProfile: userProfile,
        hasCompletedProfile: hasCompletedProfile,
      );
    });
  }

  static Future<void> _writeSessionInternal({
    required SessionState session,
    UserProfile? userProfile,
    bool? hasCompletedProfile,
  }) async {
    if (!session.isAuthenticated) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKey);
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = await _readRawSnapshot();
      final effectiveProfile = userProfile ?? existing?.userProfile;
      final effectiveCompleted =
          hasCompletedProfile ?? existing?.hasCompletedProfile ?? true;

      final payload = <String, dynamic>{
        'phone': session.phone,
        'role': session.role.name,
        'name': session.name,
        'uid': session.uid,
        'hasCompletedProfile': effectiveCompleted,
        if (effectiveProfile != null)
          'userProfile': {
            'fullName': effectiveProfile.fullName,
            'phone': effectiveProfile.phone,
            'dob': effectiveProfile.dob.toIso8601String(),
            'gender': effectiveProfile.gender,
            'email': effectiveProfile.email,
            'isFamilyMember': effectiveProfile.isFamilyMember,
            'guardianName': effectiveProfile.guardianName,
            'relationship': effectiveProfile.relationship,
            'bloodGroup': effectiveProfile.bloodGroup,
            'allergies': effectiveProfile.allergies,
            'emergencyContact': effectiveProfile.emergencyContact,
            'city': effectiveProfile.city,
          },
      };
      await prefs.setString(_storageKey, jsonEncode(payload));
    } catch (e) {
      debugPrint('SessionPersistenceService.saveSession notice: $e');
    }
  }

  static Future<void> saveUserProfile(UserProfile profile) {
    return _enqueueWrite(() async {
      try {
        final existing = await _readRawSnapshot();
        if (existing == null || !existing.session.isAuthenticated) return;
        await _writeSessionInternal(
          session: existing.session,
          userProfile: profile,
          hasCompletedProfile: profile.fullName.trim().isNotEmpty
              ? true
              : existing.hasCompletedProfile,
        );
      } catch (e) {
        debugPrint('SessionPersistenceService.saveUserProfile notice: $e');
      }
    });
  }

  static Future<void> clearSession() {
    return _enqueueWrite(() async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_storageKey);
      } catch (e) {
        debugPrint('SessionPersistenceService.clearSession notice: $e');
      }
    });
  }
}
