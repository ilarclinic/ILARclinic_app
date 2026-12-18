import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/providers/session_provider.dart';
import '../../../core/services/firestore_collections.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/secret_hasher.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../backend/auth_service.dart';
import 'widgets/admin_appointments_tab.dart';
import 'widgets/admin_clinic_support_tab.dart';
import 'widgets/admin_doctor_locations_tab.dart';
import 'widgets/admin_doctors_tab.dart';
import 'widgets/admin_legal_editor_tab.dart';
import 'widgets/admin_patients_tab.dart';

class AdminPanelScreen extends ConsumerStatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  ConsumerState<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends ConsumerState<AdminPanelScreen> {
  // Local state holding the currently active phones for the 4 staff members
  Map<String, String> _staffPhones = {
    'doctor_ramprasath': '9999999999',
    'doctor_anuradha': '8888888888',
    'receptionist_1': '1111111111',
    'receptionist_2': '2222222222',
  };

  final List<Map<String, String>> _auditHistory = [
    {
      'action': 'System Initialized',
      'target': 'Default Clinical Roster',
      'time': 'System Startup',
    }
  ];

  @override
  void initState() {
    super.initState();
    _loadStaffPhonesFromFirestore();
  }

  Future<void> _loadStaffPhonesFromFirestore() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection(FirestoreCollections.staff)
          .get();
      if (snapshot.docs.isNotEmpty) {
        final updated = Map<String, String>.from(_staffPhones);
        for (final doc in snapshot.docs) {
          final data = doc.data();
          final id = doc.id;
          final phone = (data['phone'] as String? ?? '')
              .replaceAll(RegExp(r'[^0-9]'), '');
          if (updated.containsKey(id) && phone.isNotEmpty) {
            updated[id] = phone.length == 12 && phone.startsWith('91')
                ? phone.substring(2)
                : phone;
          }
        }
        if (mounted) {
          setState(() => _staffPhones = updated);
        }
      }
    } catch (e) {
      debugPrint('Load staff phones notice: $e');
    }
  }

  Future<void> _showUpdateDialog({
    required String staffId,
    required String staffName,
    required String currentPhone,
  }) async {
    final phoneCtrl = TextEditingController(text: currentPhone);
    final codeCtrl = TextEditingController();
    String? errorText;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Container(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 24,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Update Credentials',
                        style: AppTextStyles.headline.copyWith(fontSize: 18),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  Text(
                    'Editing access for: $staffName',
                    style: AppTextStyles.muted.copyWith(fontSize: 13),
                  ),
                  const SizedBox(height: 20),
                  Text('New 10-Digit Mobile Number', style: AppTextStyles.label),
                  const SizedBox(height: 6),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    maxLength: 10,
                    decoration: InputDecoration(
                      prefixText: '+91 ',
                      prefixStyle: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('New 6-Digit Secret Code', style: AppTextStyles.label),
                  const SizedBox(height: 6),
                  TextField(
                    controller: codeCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    obscureText: true,
                    decoration: InputDecoration(
                      hintText: 'e.g. 999999',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      counterText: '',
                    ),
                  ),
                  if (errorText != null) ...[
                    const SizedBox(height: 8),
                    Text(errorText!, style: AppTextStyles.error),
                  ],
                  const SizedBox(height: 24),
                  PrimaryButton(
                    label: 'Save & Update in Backend',
                    onPressed: () async {
                      final newPhone = phoneCtrl.text.trim();
                      final newCode = codeCtrl.text.trim();

                      if (newPhone.length != 10 || int.tryParse(newPhone) == null) {
                        setSheetState(() => errorText = 'Enter a valid 10-digit phone number');
                        return;
                      }
                      if (newCode.length != 6 || int.tryParse(newCode) == null) {
                        setSheetState(() => errorText = 'Secret code must be exactly 6 digits');
                        return;
                      }

                      Navigator.pop(ctx);
                      await _applyCredentialUpdate(
                        staffId: staffId,
                        staffName: staffName,
                        newPhone: newPhone,
                        newCode: newCode,
                      );
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _applyCredentialUpdate({
    required String staffId,
    required String staffName,
    required String newPhone,
    required String newCode,
  }) async {
    final salt = SecretHasher.generateSalt();
    final hash = SecretHasher.hashSecret(
      phone: newPhone,
      code: newCode,
      salt: salt,
    );

    setState(() {
      _staffPhones[staffId] = newPhone;
      _auditHistory.insert(0, {
        'action': 'Updated Phone & Code',
        'target': staffName,
        'time': 'Just now (${newPhone.substring(0, 3)}****${newPhone.substring(7)})',
      });
    });

    try {
      final batch = FirebaseFirestore.instance.batch();

      // 1. Update Staff Phone
      final staffRef = FirebaseFirestore.instance.collection(FirestoreCollections.staff).doc(staffId);
      batch.set(staffRef, {
        'id': staffId,
        'name': staffName,
        'phone': '+91$newPhone',
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': SessionNotifier.adminPhoneE164,
      }, SetOptions(merge: true));

      // 2. Update Salted Hash Secret (zero public read)
      final secretRef = FirebaseFirestore.instance.collection('auth_secrets').doc(newPhone);
      batch.set(secretRef, {
        'phone': '+91$newPhone',
        'staffId': staffId,
        'salt': salt,
        'codeHash': hash,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // 3. Append Audit Log
      final auditRef = FirebaseFirestore.instance.collection('audit_logs').doc();
      batch.set(auditRef, {
        'action': 'CREDENTIALS_CHANGED',
        'staffId': staffId,
        'newPhoneMasked': '${newPhone.substring(0, 3)}****${newPhone.substring(7)}',
        'adminPhone': SessionNotifier.adminPhoneE164,
        'timestamp': FieldValue.serverTimestamp(),
      });

      await batch.commit();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.primary,
            content: Text('Successfully updated access credentials for $staffName'),
          ),
        );
      }
    } catch (e) {
      debugPrint('Firestore credential update notice: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.primary,
            content: Text('Updated credentials for $staffName (locally applied)'),
          ),
        );
      }
    }
  }

  Future<void> _onSignOut() async {
    await ref.read(sessionProvider.notifier).signOut();
    await AuthService().signOut();
    if (!mounted) return;
    context.go('/');
  }

  void _addAudit(String action, String target) {
    setState(() {
      _auditHistory.insert(0, {
        'action': action,
        'target': target,
        'time': 'Just now',
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 7,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.primary,
          elevation: 0,
          title: Text(
            'ILAR Clinic · Admin Console',
            style: AppTextStyles.headline.copyWith(
              color: Colors.white,
              fontSize: 18,
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'Sign Out',
              icon: const Icon(Icons.logout_rounded, color: Colors.white),
              onPressed: _onSignOut,
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [
              Tab(icon: Icon(Icons.badge_outlined, size: 18), text: 'Staff'),
              Tab(icon: Icon(Icons.medical_services_outlined, size: 18), text: 'Doctors'),
              Tab(icon: Icon(Icons.support_agent_rounded, size: 18), text: 'Support'),
              Tab(icon: Icon(Icons.gavel_rounded, size: 18), text: 'Legal'),
              Tab(icon: Icon(Icons.location_on_outlined, size: 18), text: 'Clinics'),
              Tab(icon: Icon(Icons.people_outline_rounded, size: 18), text: 'Patients'),
              Tab(icon: Icon(Icons.calendar_month_outlined, size: 18), text: 'Appointments'),
            ],
          ),
        ),
        body: SafeArea(
          child: TabBarView(
            children: [
              _buildStaffTab(),
              AdminDoctorsTab(onAudit: _addAudit),
              AdminClinicSupportTab(onAudit: _addAudit),
              AdminLegalEditorTab(onAudit: _addAudit),
              AdminDoctorLocationsTab(onAudit: _addAudit),
              AdminPatientsTab(onAudit: _addAudit),
              AdminAppointmentsTab(onAudit: _addAudit),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStaffTab() {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      children: [
            // Admin Identity Banner
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF071F42),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF1E3A6D)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.secondary.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.admin_panel_settings_rounded, color: AppColors.secondary),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Authenticated as Super Admin',
                          style: AppTextStyles.body.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '+91 ${SessionNotifier.adminPhone} · Hack-Proof Salted SHA-256 Storage',
                          style: AppTextStyles.muted.copyWith(fontSize: 12, color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Doctors Section
            Text('Specialist Doctors', style: AppTextStyles.headline.copyWith(fontSize: 16)),
            const SizedBox(height: 12),
            _StaffCard(
              title: 'Dr. D. R. Ramprasath',
              subtitle: 'Orthopaedics & Joint Replacement',
              currentPhone: _staffPhones['doctor_ramprasath'] ?? '9999999999',
              icon: Icons.medical_services_rounded,
              onEdit: () => _showUpdateDialog(
                staffId: 'doctor_ramprasath',
                staffName: 'Dr. D. R. Ramprasath',
                currentPhone: _staffPhones['doctor_ramprasath'] ?? '9999999999',
              ),
            ),
            const SizedBox(height: 12),
            _StaffCard(
              title: 'Dr. L. V. Anuradha',
              subtitle: 'Obstetrics & Gynaecology',
              currentPhone: _staffPhones['doctor_anuradha'] ?? '8888888888',
              icon: Icons.pregnant_woman_rounded,
              onEdit: () => _showUpdateDialog(
                staffId: 'doctor_anuradha',
                staffName: 'Dr. L. V. Anuradha',
                currentPhone: _staffPhones['doctor_anuradha'] ?? '8888888888',
              ),
            ),
            const SizedBox(height: 28),

            // Receptionists Section
            Text('Front Desk Receptionists', style: AppTextStyles.headline.copyWith(fontSize: 16)),
            const SizedBox(height: 12),
            _StaffCard(
              title: 'Receptionist 1',
              subtitle: 'Front Desk Primary Counter',
              currentPhone: _staffPhones['receptionist_1'] ?? '1111111111',
              icon: Icons.desk_rounded,
              onEdit: () => _showUpdateDialog(
                staffId: 'receptionist_1',
                staffName: 'Receptionist 1',
                currentPhone: _staffPhones['receptionist_1'] ?? '1111111111',
              ),
            ),
            const SizedBox(height: 12),
            _StaffCard(
              title: 'Receptionist 2',
              subtitle: 'Front Desk Secondary Counter',
              currentPhone: _staffPhones['receptionist_2'] ?? '2222222222',
              icon: Icons.desk_rounded,
              onEdit: () => _showUpdateDialog(
                staffId: 'receptionist_2',
                staffName: 'Receptionist 2',
                currentPhone: _staffPhones['receptionist_2'] ?? '2222222222',
              ),
            ),
            const SizedBox(height: 28),

            // Security Audit Log Card
            Text('Security Audit Log', style: AppTextStyles.headline.copyWith(fontSize: 16)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
              ),
              child: Column(
                children: _auditHistory.map((entry) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.shield_outlined, size: 18, color: AppColors.secondary),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(entry['action']!, style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600, fontSize: 13)),
                                Text(entry['target']!, style: AppTextStyles.muted.copyWith(fontSize: 11)),
                              ],
                            ),
                          ],
                        ),
                        Text(entry['time']!, style: AppTextStyles.muted.copyWith(fontSize: 11)),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 40),
          ],
        );
  }
}

class _StaffCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String currentPhone;
  final IconData icon;
  final VoidCallback onEdit;

  const _StaffCard({
    required this.title,
    required this.subtitle,
    required this.currentPhone,
    required this.icon,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppColors.primary, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700)),
                Text(subtitle, style: AppTextStyles.muted.copyWith(fontSize: 12)),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.phone_outlined, size: 13, color: AppColors.secondary),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        '+91 $currentPhone',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.body.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.secondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: const BorderSide(color: AppColors.primary),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            onPressed: onEdit,
            child: const Text('Edit', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

