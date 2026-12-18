import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../receptionist/data/models/bill_rx.dart';
import '../../../receptionist/data/models/patient_rx.dart';
import '../../../receptionist/providers/receptionist_providers.dart';
import '../../../receptionist/ui/breakpoints.dart';
import '../../../receptionist/ui/shared/rx_formatters.dart';
import '../../../receptionist/ui/shared/rx_ui.dart';
import '../../providers/doctor_session_provider.dart';
import '../../services/doctor_billing_service.dart';
import 'doctor_bill_card.dart';
import 'doctor_bill_creator_sheet.dart';

/// Dedicated Doctor Billing & Finance page:
/// - Houses Finance Insights (moved from InsightsScreen)
/// - Lists all bills & receptionist review requests with patient/status/method/source filters
class DoctorBillingScreen extends ConsumerStatefulWidget {
  const DoctorBillingScreen({super.key});

  @override
  ConsumerState<DoctorBillingScreen> createState() =>
      _DoctorBillingScreenState();
}

class _DoctorBillingScreenState extends ConsumerState<DoctorBillingScreen> {
  String _selectedRange = 'This Month';
  bool _onlyMyBills = true;

  // Bill list filters
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _selectedPatientFilter = 'all'; // 'all' or normalized patient key
  String _statusFilter = 'all'; // 'all' | 'review' | 'pending' | 'paid' | 'rejected'
  String _sourceFilter = 'all'; // 'all' | 'rx_generated' | 'doctor_manual' | 'receptionist_created'
  PaymentMethod? _methodFilter; // null = All
  String? _selectedBillId;

  final List<String> _ranges = const [
    'Today',
    'This Week',
    'This Month',
    '6 Months',
    '1 Year',
    'All Time',
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _isWithinRange(DateTime date, String range) {
    if (range == 'All Time') return true;
    final now = DateTime.now();
    switch (range) {
      case 'Today':
        return date.year == now.year &&
            date.month == now.month &&
            date.day == now.day;
      case 'This Week':
        final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
        final startOfDay =
            DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day);
        return date.isAfter(startOfDay) ||
            (date.year == startOfDay.year &&
                date.month == startOfDay.month &&
                date.day == startOfDay.day);
      case 'This Month':
        return date.year == now.year && date.month == now.month;
      case '6 Months':
        final sixMonthsAgo = DateTime(now.year, now.month - 6, now.day);
        return date.isAfter(sixMonthsAgo);
      case '1 Year':
        final oneYearAgo = DateTime(now.year - 1, now.month, now.day);
        return date.isAfter(oneYearAgo);
      default:
        return true;
    }
  }

  Future<void> _pickPatientAndCreateBill(List<PatientRx> patients) async {
    if (patients.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No registered patients found yet.')),
      );
      return;
    }

    final selected = await showDialog<PatientRx>(
      context: context,
      builder: (ctx) => _PatientPickerDialog(patients: patients),
    );

    if (selected != null && mounted) {
      await DoctorBillCreatorSheet.show(context, selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final doctor = ref.watch(doctorSessionProvider);
    final isPhone = RxBreakpoints.isPhone(context);
    final allBills = ref.watch(billsStreamProvider).value ?? const [];
    final allPatients = ref.watch(patientsStreamProvider).value ?? const [];

    // 1. Scope filter (My Bills vs All Bills)
    final scopedBills = _onlyMyBills
        ? allBills
            .where((b) => DoctorBillingService.isBillOwnedByDoctor(b, doctor))
            .toList()
        : allBills;

    // 2. Time range filter for Finance Insights & list
    final billsInRange = scopedBills
        .where((b) => _isWithinRange(b.paidAt ?? b.createdAt, _selectedRange))
        .toList();

    // 3. Unique patient options present in scoped bills
    final patientFilterOptions = <String, String>{};
    for (final b in billsInRange) {
      final key = b.patientId.isNotEmpty ? b.patientId : b.patientName;
      if (key.isNotEmpty) {
        patientFilterOptions[key] = b.patientName.isNotEmpty
            ? b.patientName
            : b.patientPhone;
      }
    }

    // 4. Apply detailed filters to bill list
    final filteredBills = billsInRange.where((b) {
      if (_selectedPatientFilter != 'all') {
        final key = b.patientId.isNotEmpty ? b.patientId : b.patientName;
        if (key != _selectedPatientFilter) return false;
      }

      if (_statusFilter == 'review' && !b.isPendingReview) return false;
      if (_statusFilter == 'pending' && !(b.isPending && !b.isRejected)) {
        return false;
      }
      if (_statusFilter == 'paid' && !b.isPaid) return false;
      if (_statusFilter == 'rejected' && !b.isRejected) return false;

      if (_sourceFilter != 'all' && b.billSource != _sourceFilter) {
        return false;
      }

      if (_methodFilter != null && b.paymentMethod != _methodFilter) {
        return false;
      }

      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matchesId = b.id.toLowerCase().contains(q);
        final matchesName = b.patientName.toLowerCase().contains(q);
        final matchesPhone = b.patientPhone.toLowerCase().contains(q);
        if (!matchesId && !matchesName && !matchesPhone) return false;
      }

      return true;
    }).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final pendingReviewCount =
        billsInRange.where((b) => b.isPendingReview).length;

    BillRx? selectedBill;
    if (_selectedBillId != null) {
      selectedBill =
          filteredBills.where((b) => b.id == _selectedBillId).firstOrNull;
    }
    selectedBill ??= filteredBills.firstOrNull;

    return Scaffold(
      backgroundColor: RxTokens.canvasColor,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final isTwoColumn = width >= 760;
            final horizontalPadding =
                isPhone ? (width < 360 ? 12.0 : 16.0) : 24.0;

            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: isPhone ? 14 : 18,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: RxBreakpoints.maxContentWidth,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── Header + Create Bill ──────────────────────────────
                      _buildHeader(
                        doctorName: doctor.name,
                        isPhone: isPhone,
                        isWide: width >= 640,
                        allPatients: allPatients,
                      ),
                      const SizedBox(height: 14),

                      // ── Scope + Time Range (Horizontal scroll on phone) ───
                      Builder(
                        builder: (context) {
                          final scopeAndRangeChildren = <Widget>[
                            ChoiceChip(
                              label: const Text('My Bills'),
                              selected: _onlyMyBills,
                              selectedColor: const Color(0xFFEFF6FF),
                              backgroundColor: Colors.white,
                              showCheckmark: false,
                              labelStyle: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: _onlyMyBills
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                color: _onlyMyBills
                                    ? RxTokens.primary
                                    : RxTokens.textDark,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                                side: BorderSide(
                                  color: _onlyMyBills
                                      ? RxTokens.primary
                                      : const Color(0xFFCBD5E1),
                                ),
                              ),
                              onSelected: (val) {
                                if (val && !_onlyMyBills) {
                                  setState(() {
                                    _onlyMyBills = true;
                                    _selectedPatientFilter = 'all';
                                  });
                                }
                              },
                            ),
                            const SizedBox(width: 6),
                            ChoiceChip(
                              label: const Text('All Bills'),
                              selected: !_onlyMyBills,
                              selectedColor: const Color(0xFFEFF6FF),
                              backgroundColor: Colors.white,
                              showCheckmark: false,
                              labelStyle: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: !_onlyMyBills
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                color: !_onlyMyBills
                                    ? RxTokens.primary
                                    : RxTokens.textDark,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                                side: BorderSide(
                                  color: !_onlyMyBills
                                      ? RxTokens.primary
                                      : const Color(0xFFCBD5E1),
                                ),
                              ),
                              onSelected: (val) {
                                if (val && _onlyMyBills) {
                                  setState(() {
                                    _onlyMyBills = false;
                                    _selectedPatientFilter = 'all';
                                  });
                                }
                              },
                            ),
                            const SizedBox(width: 10),
                            ..._ranges.map((range) {
                              final isSelected = _selectedRange == range;
                              return Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  label: Text(
                                    range,
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      fontWeight: isSelected
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      color: isSelected
                                          ? Colors.white
                                          : RxTokens.textDark,
                                    ),
                                  ),
                                  selected: isSelected,
                                  selectedColor: RxTokens.primary,
                                  backgroundColor: Colors.white,
                                  showCheckmark: false,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    side: BorderSide(
                                      color: isSelected
                                          ? RxTokens.primary
                                          : const Color(0xFFCBD5E1),
                                    ),
                                  ),
                                  onSelected: (val) {
                                    if (val) {
                                      setState(() {
                                        _selectedRange = range;
                                        _selectedPatientFilter = 'all';
                                      });
                                    }
                                  },
                                ),
                              );
                            }),
                          ];

                          if (isPhone) {
                            return SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(children: scopeAndRangeChildren),
                            );
                          }
                          return Wrap(
                            spacing: 6,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: scopeAndRangeChildren,
                          );
                        },
                      ),
                      const SizedBox(height: 16),

                      // ── Finance Insights Section (2-in-a-row on wide) ──────
                      _buildFinanceInsights(
                        billsInRange,
                        isTwoColumn: isTwoColumn,
                        isPhone: isPhone,
                      ),
                      const SizedBox(height: 20),

                      // ── Filterable Bills Management Header ────────────────
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'All Bills',
                                style: GoogleFonts.inter(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: RxTokens.textDark,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF6FF),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: const Color(0xFFBFDBFE),
                                  ),
                                ),
                                child: Text(
                                  '${filteredBills.length}',
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: RxTokens.primaryBlue,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (_searchQuery.isNotEmpty ||
                              _selectedPatientFilter != 'all' ||
                              _statusFilter != 'all' ||
                              _sourceFilter != 'all' ||
                              _methodFilter != null)
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  _searchCtrl.clear();
                                  _searchQuery = '';
                                  _selectedPatientFilter = 'all';
                                  _statusFilter = 'all';
                                  _sourceFilter = 'all';
                                  _methodFilter = null;
                                });
                              },
                              child: const Text('Clear Filters'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // ── Search & Filter Controls ──────────────────────────
                      _buildSearchAndFiltersCard(
                        patientFilterOptions: patientFilterOptions,
                        pendingReviewCount: pendingReviewCount,
                      ),
                      const SizedBox(height: 14),

                      // ── Bill Sections (2-pane master-detail on wide, list + sheet on mobile) ──
                      if (filteredBills.isEmpty)
                        RxCard(
                          padding: const EdgeInsets.all(28),
                          child: Center(
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.receipt_long_outlined,
                                  size: 40,
                                  color: RxTokens.textMuted,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'No matching bills found',
                                  style: GoogleFonts.inter(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: RxTokens.textDark,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Try adjusting your filters or create a new bill.',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.inter(
                                    fontSize: 12.5,
                                    color: RxTokens.textSubtle,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else if (isTwoColumn)
                        _buildTwoPaneBillsSection(filteredBills, selectedBill)
                      else
                        ...filteredBills.map(
                          (bill) => _DoctorCompactBillCard(
                            bill: bill,
                            isSelected: false,
                            onTap: () => _showBillDetailBottomSheet(context, bill),
                          ),
                        ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader({
    required String doctorName,
    required bool isPhone,
    required bool isWide,
    required List<PatientRx> allPatients,
  }) {
    final headerTitle = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Billing & Finance',
          style: GoogleFonts.inter(
            fontSize: isPhone ? 21 : 24,
            fontWeight: FontWeight.w800,
            color: RxTokens.textDark,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          _onlyMyBills
              ? 'Revenue insights, invoices & review requests for $doctorName'
              : 'Clinic-wide revenue insights, invoices & billing management',
          style: GoogleFonts.inter(
            fontSize: 12.5,
            color: RxTokens.textSubtle,
          ),
        ),
      ],
    );

    final createBtn = ElevatedButton.icon(
      onPressed: () => _pickPatientAndCreateBill(allPatients),
      style: ElevatedButton.styleFrom(
        backgroundColor: RxTokens.primaryBlue,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 11,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      icon: const Icon(Icons.add_rounded, size: 18),
      label: Text(
        'Create Bill',
        style: GoogleFonts.inter(
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    if (isWide) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: headerTitle),
          const SizedBox(width: 12),
          createBtn,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        headerTitle,
        const SizedBox(height: 12),
        SizedBox(width: double.infinity, child: createBtn),
      ],
    );
  }

  Widget _buildSearchAndFiltersCard({
    required Map<String, String> patientFilterOptions,
    required int pendingReviewCount,
  }) {
    return RxCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 680;
              final veryNarrow = constraints.maxWidth < 340;
              final searchField = RxModernSearchField(
                controller: _searchCtrl,
                hintText: 'Search patient name, phone, or bill ID...',
                onChanged: (v) => setState(() => _searchQuery = v.trim()),
              );

              final currentPatientLabel =
                  patientFilterOptions[_selectedPatientFilter] ?? 'All Patients';
              final patientDropdown = RxModernDropdownPill<String>(
                title: 'Filter by Patient',
                icon: Icons.person_outline_rounded,
                currentLabel: currentPatientLabel,
                value: patientFilterOptions.containsKey(_selectedPatientFilter)
                    ? _selectedPatientFilter
                    : 'all',
                isActive: _selectedPatientFilter != 'all',
                options: [
                  const RxDropdownOption(
                    value: 'all',
                    label: 'All Patients',
                    icon: Icons.people_outline_rounded,
                  ),
                  ...patientFilterOptions.entries.map(
                    (e) => RxDropdownOption(
                      value: e.key,
                      label: e.value,
                      icon: Icons.person_outline_rounded,
                    ),
                  ),
                ],
                onSelected: (val) =>
                    setState(() => _selectedPatientFilter = val),
              );

              final sourceLabel = switch (_sourceFilter) {
                'rx_generated' => 'Rx Consultation',
                'doctor_manual' => 'Doctor Manual',
                'receptionist_created' => 'Receptionist',
                _ => 'All Sources',
              };
              final sourceDropdown = RxModernDropdownPill<String>(
                title: 'Filter by Source',
                icon: Icons.source_outlined,
                currentLabel: sourceLabel,
                value: _sourceFilter,
                isActive: _sourceFilter != 'all',
                options: const [
                  RxDropdownOption(
                    value: 'all',
                    label: 'All Sources',
                    icon: Icons.layers_outlined,
                  ),
                  RxDropdownOption(
                    value: 'rx_generated',
                    label: 'Rx Consultation',
                    icon: Icons.medical_services_outlined,
                  ),
                  RxDropdownOption(
                    value: 'doctor_manual',
                    label: 'Doctor Manual',
                    icon: Icons.edit_note_rounded,
                  ),
                  RxDropdownOption(
                    value: 'receptionist_created',
                    label: 'Receptionist',
                    icon: Icons.support_agent_rounded,
                  ),
                ],
                onSelected: (val) => setState(() => _sourceFilter = val),
              );

              if (wide) {
                return Row(
                  children: [
                    Expanded(flex: 3, child: searchField),
                    const SizedBox(width: 10),
                    Expanded(flex: 2, child: patientDropdown),
                    const SizedBox(width: 10),
                    Expanded(flex: 2, child: sourceDropdown),
                  ],
                );
              }
              if (veryNarrow) {
                return Column(
                  children: [
                    searchField,
                    const SizedBox(height: 10),
                    patientDropdown,
                    const SizedBox(height: 10),
                    sourceDropdown,
                  ],
                );
              }
              return Column(
                children: [
                  searchField,
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: patientDropdown),
                      const SizedBox(width: 10),
                      Expanded(child: sourceDropdown),
                    ],
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),

          // Status + Payment Method Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterChip(
                  label: 'All',
                  selected: _statusFilter == 'all',
                  onTap: () => setState(() => _statusFilter = 'all'),
                ),
                _buildFilterChip(
                  label: pendingReviewCount > 0
                      ? 'Needs Review ($pendingReviewCount)'
                      : 'Needs Review',
                  selected: _statusFilter == 'review',
                  onTap: () => setState(() => _statusFilter = 'review'),
                ),
                _buildFilterChip(
                  label: 'Pending',
                  selected: _statusFilter == 'pending',
                  onTap: () => setState(() => _statusFilter = 'pending'),
                ),
                _buildFilterChip(
                  label: 'Paid',
                  selected: _statusFilter == 'paid',
                  onTap: () => setState(() => _statusFilter = 'paid'),
                ),
                _buildFilterChip(
                  label: 'Rejected',
                  selected: _statusFilter == 'rejected',
                  onTap: () => setState(() => _statusFilter = 'rejected'),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 1,
                  height: 20,
                  color: const Color(0xFFE2E8F0),
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  label: 'Cash',
                  selected: _methodFilter == PaymentMethod.cash,
                  onTap: () => setState(() {
                    _methodFilter = _methodFilter == PaymentMethod.cash
                        ? null
                        : PaymentMethod.cash;
                  }),
                ),
                _buildFilterChip(
                  label: 'UPI',
                  selected: _methodFilter == PaymentMethod.upi,
                  onTap: () => setState(() {
                    _methodFilter = _methodFilter == PaymentMethod.upi
                        ? null
                        : PaymentMethod.upi;
                  }),
                ),
                _buildFilterChip(
                  label: 'Card',
                  selected: _methodFilter == PaymentMethod.card,
                  onTap: () => setState(() {
                    _methodFilter = _methodFilter == PaymentMethod.card
                        ? null
                        : PaymentMethod.card;
                  }),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTwoPaneBillsSection(List<BillRx> bills, BillRx? selected) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Left Section: Compact Bills List
        Expanded(
          flex: 5,
          child: Column(
            children: bills.map((b) {
              final isSel = selected?.id == b.id;
              return _DoctorCompactBillCard(
                bill: b,
                isSelected: isSel,
                onTap: () => setState(() => _selectedBillId = b.id),
              );
            }).toList(),
          ),
        ),
        const SizedBox(width: 20),

        // Right Section: Selected Bill Detail Panel
        Expanded(
          flex: 6,
          child: selected == null
              ? RxCard(
                  padding: const EdgeInsets.all(32),
                  child: Center(
                    child: Text(
                      'Select a bill to view particulars',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: RxTokens.textMuted,
                      ),
                    ),
                  ),
                )
              : RxCard(
                  padding: const EdgeInsets.all(24),
                  child: _DoctorBillDetailPanel(bill: selected),
                ),
        ),
      ],
    );
  }

  void _showBillDetailBottomSheet(BuildContext context, BillRx bill) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => Consumer(
        builder: (ctx, sheetRef, _) {
          final liveBill = sheetRef
                  .watch(billsStreamProvider)
                  .value
                  ?.where((b) => b.id == bill.id)
                  .firstOrNull ??
              bill;
          return DraggableScrollableSheet(
            initialChildSize: 0.72,
            minChildSize: 0.4,
            maxChildSize: 0.95,
            expand: false,
            builder: (ctx, scrollCtrl) => Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    controller: scrollCtrl,
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                    child: _DoctorBillDetailPanel(
                      bill: liveBill,
                      onDeleted: () {
                        if (Navigator.of(ctx).canPop()) {
                          Navigator.of(ctx).pop();
                        }
                      },
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? RxTokens.primaryBlue : RxTokens.textDark,
          ),
        ),
        selected: selected,
        selectedColor: const Color(0xFFEFF6FF),
        backgroundColor: Colors.white,
        showCheckmark: false,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? RxTokens.primaryBlue : const Color(0xFFCBD5E1),
          ),
        ),
        onSelected: (_) => onTap(),
      ),
    );
  }

  Widget _buildFinanceInsights(
    List<BillRx> bills, {
    required bool isTwoColumn,
    required bool isPhone,
  }) {
    final totalBilled =
        bills.fold<double>(0.0, (sum, bill) => sum + bill.totalAmount);
    final paidBills = bills.where((b) => b.isPaid).toList();
    final totalCollected =
        paidBills.fold<double>(0.0, (sum, b) => sum + b.totalAmount);
    final totalPending = bills
        .where((b) => b.isPending && !b.isRejected)
        .fold<double>(0.0, (sum, b) => sum + b.totalAmount);

    final upiAmount = paidBills
        .where((b) => b.paymentMethod == PaymentMethod.upi)
        .fold<double>(0.0, (s, b) => s + b.totalAmount);
    final cashAmount = paidBills
        .where((b) => b.paymentMethod == PaymentMethod.cash)
        .fold<double>(0.0, (s, b) => s + b.totalAmount);
    final cardAmount = paidBills
        .where((b) => b.paymentMethod == PaymentMethod.card)
        .fold<double>(0.0, (s, b) => s + b.totalAmount);

    final catTotals = <BillCategory, double>{};
    for (final bill in bills) {
      for (final item in bill.items) {
        if (item.amount > 0) {
          catTotals[item.category] =
              (catTotals[item.category] ?? 0.0) + item.amount;
        }
      }
    }
    final activeCategories = catTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final summaryCard = RxCard(
      padding: EdgeInsets.symmetric(
        horizontal: isPhone ? 14 : 18,
        vertical: 16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Expanded(
                child: _buildMinimalStat(
                  label: 'Collected',
                  value: RxFormatters.formatCurrency(totalCollected),
                  color: const Color(0xFF059669),
                  isPhone: isPhone,
                ),
              ),
              _buildVerticalDivider(isPhone: isPhone),
              Expanded(
                child: _buildMinimalStat(
                  label: 'Pending',
                  value: RxFormatters.formatCurrency(totalPending),
                  color: const Color(0xFFD97706),
                  isPhone: isPhone,
                ),
              ),
              _buildVerticalDivider(isPhone: isPhone),
              Expanded(
                child: _buildMinimalStat(
                  label: 'Total Billed',
                  value: RxFormatters.formatCurrency(totalBilled),
                  color: RxTokens.textDark,
                  isPhone: isPhone,
                ),
              ),
            ],
          ),
          if (totalCollected > 0) ...[
            const SizedBox(height: 12),
            const Divider(height: 1, color: Color(0xFFF1F5F9)),
            const SizedBox(height: 10),
            Text(
              'UPI ${RxFormatters.formatCurrency(upiAmount)}  ·  Cash ${RxFormatters.formatCurrency(cashAmount)}  ·  Card ${RxFormatters.formatCurrency(cardAmount)}',
              style: GoogleFonts.inter(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: RxTokens.textSubtle,
              ),
            ),
          ],
        ],
      ),
    );

    final categoryCard = RxCard(
      padding: EdgeInsets.all(isPhone ? 14 : 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Revenue By Category',
            style: GoogleFonts.inter(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: RxTokens.textDark,
            ),
          ),
          const SizedBox(height: 12),
          if (activeCategories.isEmpty)
            Text(
              'No billing activity in this period',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: RxTokens.textSubtle,
              ),
            )
          else
            ...activeCategories.map((entry) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: _getCategoryColor(entry.key),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        entry.key.displayName,
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: RxTokens.textDark,
                        ),
                      ),
                    ),
                    Text(
                      RxFormatters.formatCurrency(entry.value),
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: RxTokens.textDark,
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );

    if (isTwoColumn) {
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: summaryCard),
            const SizedBox(width: 14),
            Expanded(child: categoryCard),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        summaryCard,
        const SizedBox(height: 12),
        categoryCard,
      ],
    );
  }

  Widget _buildMinimalStat({
    required String label,
    required String value,
    required Color color,
    required bool isPhone,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: isPhone ? 11 : 11.5,
            fontWeight: FontWeight.w500,
            color: RxTokens.textSubtle,
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: GoogleFonts.inter(
              fontSize: isPhone ? 16 : 18,
              fontWeight: FontWeight.w800,
              color: color,
              letterSpacing: -0.3,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildVerticalDivider({required bool isPhone}) {
    return Container(
      width: 1,
      height: 36,
      margin: EdgeInsets.symmetric(horizontal: isPhone ? 8 : 12),
      color: const Color(0xFFF1F5F9),
    );
  }

  Color _getCategoryColor(BillCategory category) {
    switch (category) {
      case BillCategory.consultation:
        return const Color(0xFF034DA2);
      case BillCategory.procedure:
        return const Color(0xFF7C3AED);
      case BillCategory.xray:
        return const Color(0xFF0284C7);
      case BillCategory.surgery:
        return const Color(0xFFDC2626);
      case BillCategory.medicine:
        return const Color(0xFF059669);
      case BillCategory.registration:
        return const Color(0xFFD97706);
      case BillCategory.others:
        return const Color(0xFF64748B);
    }
  }
}

class _PatientPickerDialog extends StatefulWidget {
  final List<PatientRx> patients;

  const _PatientPickerDialog({required this.patients});

  @override
  State<_PatientPickerDialog> createState() => _PatientPickerDialogState();
}

class _PatientPickerDialogState extends State<_PatientPickerDialog> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.patients.where((p) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return p.name.toLowerCase().contains(q) ||
          p.phone.toLowerCase().contains(q);
    }).toList();

    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(
        'Select Patient for Bill',
        style: GoogleFonts.inter(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: RxTokens.textDark,
        ),
      ),
      content: SizedBox(
        width: 420,
        height: 380,
        child: Column(
          children: [
            TextField(
              autofocus: true,
              onChanged: (v) => setState(() => _query = v.trim()),
              decoration: InputDecoration(
                hintText: 'Search patient name or phone...',
                prefixIcon: const Icon(Icons.search_rounded, size: 19),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Text(
                        'No patients match "$_query"',
                        style: GoogleFonts.inter(color: RxTokens.textMuted),
                      ),
                    )
                  : ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) =>
                          const Divider(height: 1, color: Color(0xFFF1F5F9)),
                      itemBuilder: (context, idx) {
                        final p = filtered[idx];
                        return ListTile(
                          dense: true,
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor: const Color(0xFFEFF6FF),
                            child: Text(
                              p.name.isNotEmpty
                                  ? p.name[0].toUpperCase()
                                  : 'P',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: RxTokens.primaryBlue,
                              ),
                            ),
                          ),
                          title: Text(
                            p.name,
                            style: GoogleFonts.inter(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            p.phone,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: RxTokens.textMuted,
                            ),
                          ),
                          onTap: () => Navigator.of(context).pop(p),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

class _DoctorCompactBillCard extends StatelessWidget {
  final BillRx bill;
  final bool isSelected;
  final VoidCallback onTap;

  const _DoctorCompactBillCard({
    required this.bill,
    required this.isSelected,
    required this.onTap,
  });

  Widget _buildStatusBadge() {
    if (bill.isPendingReview) {
      return const RxStatusBadge(
        label: 'AWAITING REVIEW',
        bgColor: Color(0xFFFEF3C7),
        textColor: Color(0xFFB45309),
      );
    }
    if (bill.isRejected) {
      return const RxStatusBadge(
        label: 'REJECTED',
        bgColor: Color(0xFFFEE2E2),
        textColor: Color(0xFFDC2626),
      );
    }
    if (bill.isPaid) {
      final mStr = bill.paymentMethod != null
          ? ' · ${bill.paymentMethod!.name.toUpperCase()}'
          : '';
      return RxStatusBadge(
        label: 'PAID$mStr',
        bgColor: const Color(0xFFDCFCE7),
        textColor: const Color(0xFF15803D),
      );
    }
    return const RxStatusBadge(
      label: 'PENDING',
      bgColor: Color(0xFFFEF3C7),
      textColor: Color(0xFFB45309),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isSelected ? RxTokens.lightBlueBg : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected ? RxTokens.primaryBlue : Colors.transparent,
          width: isSelected ? 1.5 : 0,
        ),
        boxShadow: RxTokens.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? RxTokens.primaryBlue
                              : RxTokens.softBluePill,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          bill.id,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.firaCode(
                            fontWeight: FontWeight.w700,
                            color: isSelected
                                ? Colors.white
                                : RxTokens.primaryBlue,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _buildStatusBadge(),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: isSelected
                          ? RxTokens.primaryBlue
                          : RxTokens.softBluePill,
                      child: Text(
                        bill.patientName.isNotEmpty
                            ? bill.patientName[0].toUpperCase()
                            : 'P',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: isSelected
                              ? Colors.white
                              : RxTokens.primaryBlue,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            bill.patientName,
                            style: GoogleFonts.inter(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: RxTokens.textDark,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${RxFormatters.formatPhone(bill.patientPhone)} · Dr. ${bill.doctorName}',
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              color: RxTokens.textMuted,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        bill.items.map((i) => i.name).join(', '),
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: RxTokens.textLabel,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      RxFormatters.formatCurrency(bill.totalAmount),
                      style: GoogleFonts.firaCode(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: RxTokens.primaryBlue,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DoctorBillDetailPanel extends ConsumerWidget {
  final BillRx bill;
  final VoidCallback? onDeleted;

  const _DoctorBillDetailPanel({
    required this.bill,
    this.onDeleted,
  });

  String get _sourceLabel {
    if (bill.billSource == 'doctor_manual') return 'Doctor Manual';
    if (bill.billSource == 'receptionist_created') return 'Receptionist';
    return 'Rx Consultation';
  }

  Widget _buildStatusBadge() {
    if (bill.isPendingReview) {
      return const RxStatusBadge(
        label: 'AWAITING REVIEW',
        bgColor: Color(0xFFFEF3C7),
        textColor: Color(0xFFB45309),
      );
    }
    if (bill.isRejected) {
      return const RxStatusBadge(
        label: 'REJECTED',
        bgColor: Color(0xFFFEE2E2),
        textColor: Color(0xFFDC2626),
      );
    }
    if (bill.isPaid) {
      final mStr = bill.paymentMethod != null
          ? ' · ${bill.paymentMethod!.name.toUpperCase()}'
          : '';
      return RxStatusBadge(
        label: 'PAID$mStr',
        bgColor: const Color(0xFFDCFCE7),
        textColor: const Color(0xFF15803D),
      );
    }
    return const RxStatusBadge(
      label: 'PENDING',
      bgColor: Color(0xFFFEF3C7),
      textColor: Color(0xFFB45309),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doctor = ref.watch(doctorSessionProvider);
    final isOwner = DoctorBillingService.isBillOwnedByDoctor(bill, doctor);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Invoice & Receipt',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: RxTokens.textDark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${bill.id} · ${bill.date} · $_sourceLabel',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: RxTokens.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _buildStatusBadge(),
                if (!isOwner) ...[
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                    ),
                    child: Text(
                      'VIEW ONLY',
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF475569),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
        const SizedBox(height: 18),

        // Patient Box
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: RxTokens.inputFill,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: RxTokens.primaryBlue,
                child: Text(
                  bill.patientName.isNotEmpty
                      ? bill.patientName[0].toUpperCase()
                      : 'P',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bill.patientName,
                      style: GoogleFonts.inter(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: RxTokens.textDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${RxFormatters.formatPhone(bill.patientPhone)} · Dr. ${bill.doctorName}',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: RxTokens.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        if (bill.rejectionReason != null &&
            bill.rejectionReason!.isNotEmpty) ...[
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFFECACA)),
            ),
            child: Text(
              'Rejection Reason: ${bill.rejectionReason}',
              style: GoogleFonts.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: const Color(0xFFDC2626),
              ),
            ),
          ),
        ],

        const SizedBox(height: 20),

        // Items Breakdown
        Text(
          'Particulars & Line Items',
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: RxTokens.textDark,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFE2E8F0)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              ...bill.items.map((item) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          item.name,
                          style: GoogleFonts.inter(
                            fontSize: 13.5,
                            color: RxTokens.textDark,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        RxFormatters.formatCurrency(item.amount),
                        style: GoogleFonts.firaCode(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: RxTokens.textDark,
                        ),
                      ),
                    ],
                  ),
                );
              }),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Divider(height: 1, color: Color(0xFFE2E8F0)),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Total Amount',
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: RxTokens.textDark,
                    ),
                  ),
                  Text(
                    RxFormatters.formatCurrency(bill.totalAmount),
                    style: GoogleFonts.firaCode(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: RxTokens.primaryBlue,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),
        DoctorBillActionsBar(
          bill: bill,
          onDeleted: onDeleted,
        ),
      ],
    );
  }
}
