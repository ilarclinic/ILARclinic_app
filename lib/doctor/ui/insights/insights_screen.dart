import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../receptionist/data/models/bill_rx.dart';
import '../../../receptionist/data/models/patient_rx.dart';
import '../../../receptionist/data/models/visit_rx.dart';
import '../../../receptionist/providers/receptionist_providers.dart';
import '../../../receptionist/ui/breakpoints.dart';
import '../../../receptionist/ui/shared/rx_formatters.dart';
import '../../../receptionist/ui/shared/rx_ui.dart';
import '../../data/models/doctor_profile_rx.dart';
import '../../data/models/prescription_rx.dart';
import '../../providers/app_registrations_provider.dart';
import '../../providers/doctor_providers.dart';
import '../../providers/doctor_session_provider.dart';

class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key});

  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen> {
  int _selectedSection = 0; // 0: Practice Analytics, 1: Finance & Billing
  String _selectedRange = 'This Month';
  bool _onlyMyBills = true; // true: Logged-in doctor only, false: All clinic

  final List<String> _ranges = const [
    'Today',
    'This Week',
    'This Month',
    '6 Months',
    '1 Year',
  ];

  bool _isWithinRange(DateTime date, String range) {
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

  @override
  Widget build(BuildContext context) {
    final doctor = ref.watch(doctorSessionProvider);
    final isOrtho = doctor.specialtyGroup == 'ortho';
    final isPhone = RxBreakpoints.isPhone(context);

    final visitsAsync = ref.watch(visitsStreamProvider);
    final prescriptionsAsync = ref.watch(prescriptionsStreamProvider);
    final surgeriesAsync = ref.watch(surgeriesStreamProvider);
    final patientsAsync = ref.watch(patientsStreamProvider);

    final allVisits = visitsAsync.value ?? const [];
    final allPrescriptions = prescriptionsAsync.value ?? const [];
    final allSurgeries = surgeriesAsync.value ?? const [];
    final allPatients = patientsAsync.value ?? const [];
    final allBills = ref.watch(billsStreamProvider).value ?? const [];

    // Filter by doctor
    final doctorVisits = allVisits.where((v) {
      return v.doctorId == doctor.id ||
          v.doctorName.toLowerCase().contains(doctor.name.toLowerCase());
    }).toList();

    final doctorPrescriptions = allPrescriptions.where((p) {
      return p.doctorId == doctor.id ||
          p.doctorName.toLowerCase().contains(doctor.name.toLowerCase());
    }).toList();

    final doctorSurgeries = allSurgeries.where((s) {
      return s.doctorId == doctor.id ||
          s.doctorName.toLowerCase().contains(doctor.name.toLowerCase());
    }).toList();

    // Doctor bills filter (My bills vs All clinic)
    final relevantBills = _onlyMyBills
        ? allBills.where((b) {
            return b.doctorName
                    .toLowerCase()
                    .contains(doctor.name.toLowerCase()) ||
                (doctor.id.contains('ramprasath') &&
                    b.doctorName.toLowerCase().contains('ramprasath')) ||
                (doctor.id.contains('anuradha') &&
                    b.doctorName.toLowerCase().contains('anuradha'));
          }).toList()
        : allBills;

    // Filter by active time range
    final visitsInRange = doctorVisits
        .where((v) => _isWithinRange(v.createdAt, _selectedRange))
        .toList();
    final prescriptionsInRange = doctorPrescriptions
        .where((p) => _isWithinRange(p.createdAt, _selectedRange))
        .toList();
    final surgeriesInRange = doctorSurgeries
        .where((s) => _isWithinRange(s.createdAt, _selectedRange))
        .toList();
    final billsInRange = relevantBills
        .where((b) => _isWithinRange(b.paidAt ?? b.createdAt, _selectedRange))
        .toList();

    return Scaffold(
      backgroundColor: RxTokens.canvasColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isPhone ? 16 : 24,
            vertical: 18,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Top Header Row with Integrated Range Filter ────────────────
              LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= 640;

                  final headerTitles = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _selectedSection == 0
                            ? 'Practice Insights'
                            : 'Finance & Billing Insights',
                        style: GoogleFonts.inter(
                          fontSize: isPhone ? 22 : 24,
                          fontWeight: FontWeight.w800,
                          color: RxTokens.textDark,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _selectedSection == 0
                            ? 'Clinical analytics and activity overview for ${doctor.name}'
                            : (_onlyMyBills
                                ? 'Revenue, category breakdown & invoices for ${doctor.name}'
                                : 'Clinic-wide revenue, category breakdown & billing analytics'),
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          color: RxTokens.textSubtle,
                        ),
                      ),
                    ],
                  );

                  final rangeSelector = SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _ranges.map((range) {
                        final isSelected = _selectedRange == range;
                        return Padding(
                          padding: const EdgeInsets.only(left: 6.0),
                          child: ChoiceChip(
                            label: Text(
                              range,
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                color: isSelected
                                    ? RxTokens.primary
                                    : RxTokens.textDark,
                              ),
                            ),
                            selected: isSelected,
                            selectedColor: const Color(0xFFEFF6FF),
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
                              if (val) setState(() => _selectedRange = range);
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  );

                  if (isWide) {
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        headerTitles,
                        rangeSelector,
                      ],
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      headerTitles,
                      const SizedBox(height: 12),
                      rangeSelector,
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),

              // ── Section Switcher Tab Bar ─────────────────────────────────
              _buildSectionTabBar(isPhone),
              const SizedBox(height: 16),

              if (_selectedSection == 0) ...[
                // ── App Registrations Metric Card ──────────────────────────────
                _buildAppRegistrationsBox(context, ref),
                const SizedBox(height: 16),

                // ── Unified Minimal KPI Summary Bar ────────────────────────────
                RxCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth >= 720;

                      final totalConsults = visitsInRange.length;
                      final completedConsults =
                          visitsInRange.where((v) => v.isCompleted).length;

                      // Walkin vs Online ratio
                      final walkins = visitsInRange
                          .where((v) => v.source == VisitSource.walkin)
                          .length;
                      final onlines = visitsInRange
                          .where((v) => v.source == VisitSource.online)
                          .length;
                      final totalWalkinOnline = walkins + onlines;
                      final walkinOnlineStr = totalWalkinOnline > 0
                          ? '${((walkins / totalWalkinOnline) * 100).round()}% / ${((onlines / totalWalkinOnline) * 100).round()}%'
                          : '- / -';

                      // Avg Consultation duration
                      final durations = visitsInRange
                          .where((v) =>
                              v.checkInAt != null &&
                              v.isCompleted &&
                              v.updatedAt.isAfter(v.checkInAt!))
                          .map((v) =>
                              v.updatedAt.difference(v.checkInAt!).inMinutes)
                          .where((mins) => mins >= 2 && mins <= 120)
                          .toList();
                      final avgMins = durations.isNotEmpty
                          ? (durations.reduce((a, b) => a + b) / durations.length)
                              .round()
                          : null;

                      final metricItems = [
                        _buildMetricItem(
                          label: 'Total Consultations',
                          value: '$totalConsults',
                          badge: totalConsults == 0
                              ? 'No visits'
                              : '$completedConsults completed',
                          isPositive: totalConsults > 0,
                        ),
                        _buildMetricItem(
                          label: 'Avg. Consultation',
                          value: avgMins != null ? '$avgMins mins' : '-',
                          badge: avgMins != null ? 'Real-time' : 'No data',
                          isPositive: avgMins != null,
                        ),
                        _buildMetricItem(
                          label: 'Walk-in / Online',
                          value: walkinOnlineStr,
                          badge: totalWalkinOnline > 0
                              ? '$walkins walk-in'
                              : 'No visits',
                          isPositive: null,
                        ),
                        _buildMetricItem(
                          label: isOrtho ? 'Surgeries Advised' : 'Deliveries & OT',
                          value: '${surgeriesInRange.length}',
                          badge: surgeriesInRange.isEmpty
                              ? '0 this period'
                              : '${surgeriesInRange.length} advised',
                          isPositive: surgeriesInRange.isNotEmpty ? true : null,
                        ),
                      ];

                      if (isWide) {
                        return Row(
                          children: [
                            Expanded(child: metricItems[0]),
                            _buildVerticalDivider(),
                            Expanded(child: metricItems[1]),
                            _buildVerticalDivider(),
                            Expanded(child: metricItems[2]),
                            _buildVerticalDivider(),
                            Expanded(child: metricItems[3]),
                          ],
                        );
                      }

                      return GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        childAspectRatio: 1.8,
                        children: metricItems,
                      );
                    },
                  ),
                ),
                const SizedBox(height: 18),

                // ── 2-Column Main Insights Grid ────────────────────────────────
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 820;

                    final conditionsCard = _buildConditionsCard(
                      isOrtho: isOrtho,
                      prescriptions: prescriptionsInRange,
                    );
                    final practiceMixCard = _buildPracticeMixCard(
                      isOrtho: isOrtho,
                      visits: visitsInRange,
                      allVisits: doctorVisits,
                      prescriptions: prescriptionsInRange,
                      patients: allPatients,
                    );

                    if (isWide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 6, child: conditionsCard),
                          const SizedBox(width: 16),
                          Expanded(flex: 5, child: practiceMixCard),
                        ],
                      );
                    }

                    return Column(
                      children: [
                        conditionsCard,
                        const SizedBox(height: 16),
                        practiceMixCard,
                      ],
                    );
                  },
                ),
              ] else ...[
                _buildFinanceAndBillingSection(
                  bills: billsInRange,
                  doctor: doctor,
                  isPhone: isPhone,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ── Helper: KPI Item in Bar ────────────────────────────────────────────────
  Widget _buildMetricItem({
    required String label,
    required String value,
    required String badge,
    bool? isPositive,
  }) {
    Color badgeBg = const Color(0xFFF1F5F9);
    Color badgeColor = const Color(0xFF475569);

    if (isPositive == true) {
      badgeBg = const Color(0xFFECFDF5);
      badgeColor = const Color(0xFF059669);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: RxTokens.textSubtle,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Text(
              value,
              style: GoogleFonts.inter(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: RxTokens.textDark,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                badge,
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: badgeColor,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildVerticalDivider() {
    return Container(
      width: 1,
      height: 38,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      color: const Color(0xFFF1F5F9),
    );
  }

  // ── Card 1: Clinical Conditions Breakdown (Derived Dynamically) ───────────
  Widget _buildConditionsCard({
    required bool isOrtho,
    required List<PrescriptionRx> prescriptions,
  }) {
    // Count diagnoses
    final conditionCounts = <String, int>{};
    for (final rx in prescriptions) {
      final diag = rx.diagnosis.trim();
      if (diag.isNotEmpty) {
        final lines = diag.split(RegExp(r'[,;\n]+'));
        for (final item in lines) {
          final trimmed = item.trim();
          if (trimmed.isNotEmpty) {
            conditionCounts[trimmed] = (conditionCounts[trimmed] ?? 0) + 1;
          }
        }
      }
    }

    final sortedEntries = conditionCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topConditions = sortedEntries.take(5).toList();
    final totalCases = conditionCounts.values.fold<int>(0, (a, b) => a + b);

    return RxCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isOrtho
                    ? 'Top Diagnosed Conditions'
                    : 'Clinical Care Distribution',
                style: GoogleFonts.inter(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: RxTokens.textDark,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  _selectedRange,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: RxTokens.textSubtle,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (topConditions.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 36),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: const BoxDecoration(
                        color: Color(0xFFF1F5F9),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.analytics_outlined,
                        size: 32,
                        color: RxTokens.textSubtle,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No diagnosis records for this period',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: RxTokens.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Diagnoses entered during consultations will automatically appear here.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: RxTokens.textSubtle,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ...topConditions.map((entry) {
              final ratio = totalCases > 0 ? (entry.value / totalCases) : 0.0;
              final percent = (ratio * 100).round();
              return _buildCleanProgressRow(
                entry.key,
                ratio.clamp(0.0, 1.0),
                '${entry.value} ${entry.value == 1 ? 'case' : 'cases'} ($percent%)',
              );
            }),
        ],
      ),
    );
  }

  Widget _buildCleanProgressRow(String label, double ratio, String countText) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: RxTokens.textDark,
                  ),
                ),
              ),
              Text(
                countText,
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: RxTokens.textSubtle,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 6,
              backgroundColor: const Color(0xFFF1F5F9),
              valueColor: const AlwaysStoppedAnimation<Color>(RxTokens.primary),
            ),
          ),
        ],
      ),
    );
  }

  // ── Card 2: Practice Mix & Prescriptions (Derived Dynamically) ────────────
  Widget _buildPracticeMixCard({
    required bool isOrtho,
    required List<VisitRx> visits,
    required List<VisitRx> allVisits,
    required List<PrescriptionRx> prescriptions,
    required List<PatientRx> patients,
  }) {
    // 1. Patient Mix: New vs Return
    final patientVisitCounts = <String, int>{};
    for (final v in allVisits) {
      patientVisitCounts[v.patientId] =
          (patientVisitCounts[v.patientId] ?? 0) + 1;
    }

    int newPatientsCount = 0;
    int followUpCount = 0;
    for (final v in visits) {
      if ((patientVisitCounts[v.patientId] ?? 1) <= 1) {
        newPatientsCount++;
      } else {
        followUpCount++;
      }
    }

    final totalVisitsInCard = visits.length;
    final newPercentStr = totalVisitsInCard > 0
        ? '${((newPatientsCount / totalVisitsInCard) * 100).round()}%'
        : '-';
    final followUpPercentStr = totalVisitsInCard > 0
        ? '${((followUpCount / totalVisitsInCard) * 100).round()}%'
        : '-';

    // Age distribution string
    final patientMap = {for (final p in patients) p.id: p};
    final patientAges = visits
        .map((v) => patientMap[v.patientId]?.calculatedAgeYears)
        .whereType<int>()
        .toList();

    String ageSummary;
    if (patientAges.isEmpty) {
      ageSummary = 'No patient age data recorded yet for this period.';
    } else {
      final minAge = patientAges.reduce(min);
      final maxAge = patientAges.reduce(max);
      final avgAge = (patientAges.reduce((a, b) => a + b) / patientAges.length).round();
      ageSummary = 'Age spread: $minAge–$maxAge yrs (Average: $avgAge yrs)';
    }

    // 2. Top Prescribed Medications
    final medCounts = <String, (String generic, int count)>{};
    for (final rx in prescriptions) {
      for (final med in rx.medicines) {
        final name = med.drugName.trim();
        if (name.isNotEmpty) {
          final existing = medCounts[name];
          medCounts[name] = (
            med.genericComposition.isNotEmpty
                ? med.genericComposition
                : (existing?.$1 ?? ''),
            (existing?.$2 ?? 0) + 1,
          );
        }
      }
    }

    final sortedMeds = medCounts.entries.toList()
      ..sort((a, b) => b.value.$2.compareTo(a.value.$2));
    final topMeds = sortedMeds.take(4).toList();

    return RxCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section A: Patient Mix
          Text(
            'Patient Mix & Demographics',
            style: GoogleFonts.inter(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: RxTokens.textDark,
            ),
          ),
          const SizedBox(height: 14),

          // New vs Follow-up Split
          Row(
            children: [
              Expanded(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'New Patients',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: RxTokens.textSubtle,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        newPercentStr,
                        style: GoogleFonts.inter(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: RxTokens.textDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Follow-ups',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: RxTokens.textSubtle,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        followUpPercentStr,
                        style: GoogleFonts.inter(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: RxTokens.textDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            ageSummary,
            style: GoogleFonts.inter(fontSize: 11, color: RxTokens.textSubtle),
          ),

          const SizedBox(height: 18),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 16),

          // Section B: Top Prescribed Medications
          Text(
            'Top Prescribed Medications',
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: RxTokens.textDark,
            ),
          ),
          const SizedBox(height: 12),
          if (topMeds.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: const BoxDecoration(
                        color: Color(0xFFF1F5F9),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.medication_outlined,
                        size: 26,
                        color: RxTokens.textSubtle,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'No prescriptions written yet',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: RxTokens.textDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Medications prescribed will be summarized here.',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        color: RxTokens.textSubtle,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ...topMeds.map((entry) => Padding(
                  padding: const EdgeInsets.only(bottom: 10.0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.key,
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: RxTokens.textDark,
                              ),
                            ),
                            if (entry.value.$1.isNotEmpty)
                              Text(
                                entry.value.$1,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 10.5,
                                  color: RxTokens.textSubtle,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          '${entry.value.$2} ${entry.value.$2 == 1 ? 'Rx' : 'Rxs'}',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: RxTokens.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                )),
        ],
      ),
    );
  }

  // ── App Registrations Minimal Box ──────────────────────────────────────────
  Widget _buildAppRegistrationsBox(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(appRegistrationsStatsProvider);
    final stats = statsAsync.value ?? AppRegistrationStats.empty;

    return RxCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      borderRadius: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: const Color(0xFFDBEAFE),
                        width: 1,
                      ),
                    ),
                    child: const Icon(
                      Icons.how_to_reg_rounded,
                      size: 18,
                      color: Color(0xFF034DA2),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'App User Registrations',
                            style: GoogleFonts.inter(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: RxTokens.textDark,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEEF2FF),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'ILAR Clinic App',
                              style: GoogleFonts.inter(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF4338CA),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 1),
                      Text(
                        'Registered patients tracking across timeline',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: RxTokens.textSubtle,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              // Live Sync Pill
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFFA7F3D0),
                    width: 0.8,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: Color(0xFF10B981),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Live Sync',
                      style: GoogleFonts.inter(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF047857),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, thickness: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 10),

          // 5-Metric Breakdown
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 640;

              final items = [
                _buildRegMetricItem(
                  label: 'Daily',
                  sublabel: 'Today',
                  value: '${stats.today}',
                  accentColor: const Color(0xFF0284C7),
                ),
                _buildRegMetricItem(
                  label: 'Weekly',
                  sublabel: 'This week',
                  value: '${stats.thisWeek}',
                  accentColor: const Color(0xFF6366F1),
                ),
                _buildRegMetricItem(
                  label: 'Monthly',
                  sublabel: 'This month',
                  value: '${stats.thisMonth}',
                  accentColor: const Color(0xFF8B5CF6),
                ),
                _buildRegMetricItem(
                  label: '6 Months',
                  sublabel: 'Past 180 days',
                  value: '${stats.past6Months}',
                  accentColor: const Color(0xFFD97706),
                ),
                _buildRegMetricItem(
                  label: 'Totally',
                  sublabel: 'All registered',
                  value: '${stats.total}',
                  accentColor: const Color(0xFF034DA2),
                  isHighlighted: true,
                ),
              ];

              if (isWide) {
                return Row(
                  children: [
                    Expanded(child: items[0]),
                    _buildMiniDivider(),
                    Expanded(child: items[1]),
                    _buildMiniDivider(),
                    Expanded(child: items[2]),
                    _buildMiniDivider(),
                    Expanded(child: items[3]),
                    _buildMiniDivider(),
                    Expanded(child: items[4]),
                  ],
                );
              }

              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    SizedBox(width: 90, child: items[0]),
                    _buildMiniDivider(),
                    SizedBox(width: 90, child: items[1]),
                    _buildMiniDivider(),
                    SizedBox(width: 90, child: items[2]),
                    _buildMiniDivider(),
                    SizedBox(width: 95, child: items[3]),
                    _buildMiniDivider(),
                    SizedBox(width: 105, child: items[4]),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRegMetricItem({
    required String label,
    required String sublabel,
    required String value,
    required Color accentColor,
    bool isHighlighted = false,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isHighlighted ? 10 : 6,
        vertical: 6,
      ),
      decoration: isHighlighted
          ? BoxDecoration(
              color: const Color(0xFFF0F6FF),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: const Color(0xFFDBEAFE),
                width: 1,
              ),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  color: accentColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                label.toUpperCase(),
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  color: isHighlighted ? accentColor : RxTokens.textSubtle,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: isHighlighted ? accentColor : RxTokens.textDark,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            sublabel,
            style: GoogleFonts.inter(
              fontSize: 9.5,
              fontWeight: FontWeight.w500,
              color: RxTokens.textSubtle,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniDivider() {
    return Container(
      width: 1,
      height: 30,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      color: const Color(0xFFF1F5F9),
    );
  }

  // ════════════════════════════════════════════════════════════════════════════
  // ── Section 1: Segmented Switcher Tab Bar ─────────────────────────────────
  // ════════════════════════════════════════════════════════════════════════════

  Widget _buildSectionTabBar(bool isPhone) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildSectionTabButton(
            index: 0,
            title: 'Practice Analytics',
            icon: Icons.analytics_outlined,
            isPhone: isPhone,
          ),
          const SizedBox(width: 4),
          _buildSectionTabButton(
            index: 1,
            title: 'Finance & Billing',
            icon: Icons.account_balance_wallet_outlined,
            isPhone: isPhone,
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTabButton({
    required int index,
    required String title,
    required IconData icon,
    required bool isPhone,
  }) {
    final isSelected = _selectedSection == index;
    return InkWell(
      onTap: () {
        if (_selectedSection != index) {
          setState(() => _selectedSection = index);
        }
      },
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(
          horizontal: isPhone ? 12 : 20,
          vertical: 9,
        ),
        decoration: BoxDecoration(
          color: isSelected ? RxTokens.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? Colors.white : RxTokens.textSubtle,
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? Colors.white : RxTokens.textDark,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════════════════
  // ── Section 2: Dedicated Finance & Billing Section ────────────────────────
  // ════════════════════════════════════════════════════════════════════════════

  Widget _buildFinanceAndBillingSection({
    required List<BillRx> bills,
    required DoctorProfileRx doctor,
    required bool isPhone,
  }) {
    // 1. Calculate executive financial KPIs
    final totalBilled =
        bills.fold<double>(0.0, (sum, bill) => sum + bill.totalAmount);
    final paidBills = bills.where((b) => b.isPaid).toList();
    final totalCollected =
        paidBills.fold<double>(0.0, (sum, b) => sum + b.totalAmount);
    final pendingBills = bills.where((b) => b.isPending).toList();
    final totalPending =
        pendingBills.fold<double>(0.0, (sum, b) => sum + b.totalAmount);

    final billCount = bills.length;
    final avgInvoiceValue = billCount > 0 ? (totalBilled / billCount) : 0.0;
    final collectionRate =
        totalBilled > 0 ? ((totalCollected / totalBilled) * 100).round() : 0;

    // Digital payments (UPI + Card)
    final upiBills =
        paidBills.where((b) => b.paymentMethod == PaymentMethod.upi);
    final cardBills =
        paidBills.where((b) => b.paymentMethod == PaymentMethod.card);
    final digitalAmount = upiBills.fold<double>(0.0, (s, b) => s + b.totalAmount) +
        cardBills.fold<double>(0.0, (s, b) => s + b.totalAmount);
    final digitalPct = totalCollected > 0
        ? ((digitalAmount / totalCollected) * 100).roundToDouble()
        : 0.0;

    // 2. Aggregate 7 Categories totals
    final catTotals = <BillCategory, double>{};
    for (final cat in BillCategory.values) {
      catTotals[cat] = 0.0;
    }
    for (final bill in bills) {
      for (final item in bill.items) {
        catTotals[item.category] =
            (catTotals[item.category] ?? 0.0) + item.amount;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Doctor Scope Filter & Summary Pill ──────────────────────────────
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 600;

            final scopeSelector = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ChoiceChip(
                  label: Text('Dr. ${doctor.name.split(' ').first} Bills'),
                  selected: _onlyMyBills,
                  selectedColor: const Color(0xFFEFF6FF),
                  backgroundColor: Colors.white,
                  showCheckmark: false,
                  labelStyle: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight:
                        _onlyMyBills ? FontWeight.w700 : FontWeight.w500,
                    color: _onlyMyBills ? RxTokens.primary : RxTokens.textDark,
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
                      setState(() => _onlyMyBills = true);
                    }
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('All Clinic Bills'),
                  selected: !_onlyMyBills,
                  selectedColor: const Color(0xFFEFF6FF),
                  backgroundColor: Colors.white,
                  showCheckmark: false,
                  labelStyle: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight:
                        !_onlyMyBills ? FontWeight.w700 : FontWeight.w500,
                    color:
                        !_onlyMyBills ? RxTokens.primary : RxTokens.textDark,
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
                      setState(() => _onlyMyBills = false);
                    }
                  },
                ),
              ],
            );

            final countSummaryBadge = Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$billCount invoices in $_selectedRange',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: RxTokens.textSubtle,
                ),
              ),
            );

            if (isWide) {
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  scopeSelector,
                  countSummaryBadge,
                ],
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                scopeSelector,
                const SizedBox(height: 8),
                countSummaryBadge,
              ],
            );
          },
        ),
        const SizedBox(height: 16),

        // ── Executive Financial KPIs Bar ────────────────────────────────────
        _buildFinancialKpiBar(
          totalBilled: totalBilled,
          totalCollected: totalCollected,
          totalPending: totalPending,
          pendingCount: pendingBills.length,
          collectionRate: collectionRate,
          billCount: billCount,
          avgInvoiceValue: avgInvoiceValue,
          digitalPct: digitalPct,
          digitalAmount: digitalAmount,
          isPhone: isPhone,
        ),
        const SizedBox(height: 16),

        // ── Proportional 7-Category Revenue Distribution Visual Bar ─────────
        _buildCategoryDistributionCard(
          bills: bills,
          totalBilled: totalBilled,
          catTotals: catTotals,
          isPhone: isPhone,
        ),
        const SizedBox(height: 16),

        // ── 7 Billing Category Detailed Cards Grid ──────────────────────────
        _buildAllCategoryCardsGrid(
          bills: bills,
          totalBilled: totalBilled,
          catTotals: catTotals,
          isPhone: isPhone,
        ),
        const SizedBox(height: 16),

        // ── Payment Methods & Financial Health Breakdown ────────────────────
        _buildPaymentMethodsAndHealthCard(
          bills: bills,
          totalBilled: totalBilled,
          paidBills: paidBills,
          totalCollected: totalCollected,
          isPhone: isPhone,
        ),
        const SizedBox(height: 16),

        // ── Recent Invoices Ledger with Itemized Inspection Sheet ───────────
        _buildRecentInvoicesLedger(
          bills: bills,
          isPhone: isPhone,
        ),
      ],
    );
  }

  // ── Executive Financial KPIs Bar ──────────────────────────────────────────
  Widget _buildFinancialKpiBar({
    required double totalBilled,
    required double totalCollected,
    required double totalPending,
    required int pendingCount,
    required int collectionRate,
    required int billCount,
    required double avgInvoiceValue,
    required double digitalPct,
    required double digitalAmount,
    required bool isPhone,
  }) {
    return RxCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 780;

          final items = [
            _buildMetricItem(
              label: 'Total Invoiced',
              value: RxFormatters.formatCurrency(totalBilled),
              badge: '$billCount bills',
              isPositive: billCount > 0,
            ),
            _buildMetricItem(
              label: 'Collected Revenue',
              value: RxFormatters.formatCurrency(totalCollected),
              badge: '$collectionRate% collected',
              isPositive: totalCollected > 0,
            ),
            _buildMetricItem(
              label: 'Pending / Due',
              value: RxFormatters.formatCurrency(totalPending),
              badge: pendingCount == 0 ? 'All cleared' : '$pendingCount unpaid',
              isPositive: pendingCount == 0,
            ),
            _buildMetricItem(
              label: 'Avg. Invoice Value',
              value: RxFormatters.formatCurrency(avgInvoiceValue),
              badge: 'Per bill',
              isPositive: avgInvoiceValue > 0,
            ),
            _buildMetricItem(
              label: 'Digital Collection',
              value: '${digitalPct.round()}%',
              badge: 'UPI & Card',
              isPositive: digitalPct >= 50,
            ),
          ];

          if (isWide) {
            return Row(
              children: [
                Expanded(child: items[0]),
                _buildVerticalDivider(),
                Expanded(child: items[1]),
                _buildVerticalDivider(),
                Expanded(child: items[2]),
                _buildVerticalDivider(),
                Expanded(child: items[3]),
                _buildVerticalDivider(),
                Expanded(child: items[4]),
              ],
            );
          }

          return GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            childAspectRatio: 1.85,
            children: items,
          );
        },
      ),
    );
  }

  // ── Proportional 7-Category Revenue Distribution Card ─────────────────────
  Widget _buildCategoryDistributionCard({
    required List<BillRx> bills,
    required double totalBilled,
    required Map<BillCategory, double> catTotals,
    required bool isPhone,
  }) {
    final hasData = totalBilled > 0;

    return RxCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '7-Category Revenue Distribution',
                style: GoogleFonts.inter(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: RxTokens.textDark,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  _selectedRange,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: RxTokens.textSubtle,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Proportional Visual Bar
          if (hasData)
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                height: 14,
                child: Row(
                  children: BillCategory.values.map((cat) {
                    final rev = catTotals[cat] ?? 0.0;
                    if (rev <= 0) return const SizedBox.shrink();
                    final flex = (rev * 100).round();
                    return Flexible(
                      flex: flex > 0 ? flex : 1,
                      child: Container(
                        color: _getCategoryColor(cat),
                      ),
                    );
                  }).toList(),
                ),
              ),
            )
          else
            Container(
              height: 14,
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(8),
              ),
            ),

          const SizedBox(height: 16),

          // Chips Legend for each of the 7 categories
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: BillCategory.values.map((cat) {
              final rev = catTotals[cat] ?? 0.0;
              final pct =
                  hasData ? (rev / totalBilled * 100).toStringAsFixed(1) : '0.0';
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: _getCategoryColor(cat),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      cat.displayName,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: RxTokens.textDark,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${RxFormatters.formatCurrency(rev)} ($pct%)',
                      style: GoogleFonts.inter(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: RxTokens.textSubtle,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ── Grid of 7 Category Detailed Insight Cards ─────────────────────────────
  Widget _buildAllCategoryCardsGrid({
    required List<BillRx> bills,
    required double totalBilled,
    required Map<BillCategory, double> catTotals,
    required bool isPhone,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth >= 900
            ? 3
            : (constraints.maxWidth >= 580 ? 2 : 1);

        final cards = BillCategory.values.map((cat) {
          final catTotal = catTotals[cat] ?? 0.0;
          return _buildCategoryDetailedCard(
            category: cat,
            bills: bills,
            totalBilled: totalBilled,
            categoryTotal: catTotal,
            isPhone: isPhone,
          );
        }).toList();

        if (crossAxisCount == 1) {
          return Column(
            children: cards
                .map((c) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: c,
                    ))
                .toList(),
          );
        }

        // Chunk into rows of crossAxisCount
        final rows = <Widget>[];
        for (int i = 0; i < cards.length; i += crossAxisCount) {
          final chunk = cards.sublist(
            i,
            min(i + crossAxisCount, cards.length),
          );
          rows.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: chunk.map((c) {
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: c,
                    ),
                  );
                }).toList(),
              ),
            ),
          );
        }

        return Column(children: rows);
      },
    );
  }

  // ── Single Category Detailed Insight Card ─────────────────────────────────
  Widget _buildCategoryDetailedCard({
    required BillCategory category,
    required List<BillRx> bills,
    required double totalBilled,
    required double categoryTotal,
    required bool isPhone,
  }) {
    final catColor = _getCategoryColor(category);
    final catBg = _getCategoryBgColor(category);
    final catIcon = _getCategoryIcon(category);

    final itemsInCategory = <BillLineItem>[];
    double catPaid = 0.0;
    double catPending = 0.0;
    final itemCounts = <String, int>{};
    final itemAmounts = <String, double>{};

    for (final bill in bills) {
      for (final item in bill.items) {
        if (item.category == category) {
          itemsInCategory.add(item);
          if (bill.isPaid) {
            catPaid += item.amount;
          } else {
            catPending += item.amount;
          }
          itemCounts[item.name] = (itemCounts[item.name] ?? 0) + 1;
          itemAmounts[item.name] =
              (itemAmounts[item.name] ?? 0.0) + item.amount;
        }
      }
    }

    final itemCount = itemsInCategory.length;
    final avgItemTicket =
        itemCount > 0 ? (categoryTotal / itemCount) : 0.0;
    final sharePct =
        totalBilled > 0 ? (categoryTotal / totalBilled * 100) : 0.0;

    // Top 3 items in this category
    final sortedItemNames = itemCounts.keys.toList()
      ..sort((a, b) => (itemAmounts[b] ?? 0.0).compareTo(itemAmounts[a] ?? 0.0));
    final topItems = sortedItemNames.take(3).toList();

    return RxCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: catBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(catIcon, color: catColor, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.displayName,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: RxTokens.textDark,
                      ),
                    ),
                    Text(
                      _getCategorySublabel(category),
                      style: GoogleFonts.inter(
                        fontSize: 10.5,
                        color: RxTokens.textSubtle,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: catBg,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '${sharePct.toStringAsFixed(1)}%',
                  style: GoogleFonts.inter(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: catColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Big Total Amount
          Text(
            RxFormatters.formatCurrency(categoryTotal),
            style: GoogleFonts.inter(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: RxTokens.textDark,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 6),

          // Volume & Avg Ticket Row
          Row(
            children: [
              Text(
                '$itemCount services/items',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: RxTokens.textSubtle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '•  Avg: ${RxFormatters.formatCurrency(avgItemTicket)}',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: RxTokens.textSubtle,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Paid vs Pending Mini Indicator
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFFF1F5F9)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: Color(0xFF10B981),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Paid: ${RxFormatters.formatCurrency(catPaid)}',
                      style: GoogleFonts.inter(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF047857),
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: Color(0xFFF59E0B),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Due: ${RxFormatters.formatCurrency(catPending)}',
                      style: GoogleFonts.inter(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFB45309),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (topItems.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Top Particulars',
              style: GoogleFonts.inter(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: RxTokens.textSubtle,
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(height: 4),
            ...topItems.map((name) {
              final count = itemCounts[name] ?? 0;
              final amount = itemAmounts[name] ?? 0.0;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '$name (x$count)',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: RxTokens.textDark,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      RxFormatters.formatCurrency(amount),
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: RxTokens.textDark,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  // ── Payment Methods & Financial Health Breakdown ──────────────────────────
  Widget _buildPaymentMethodsAndHealthCard({
    required List<BillRx> bills,
    required double totalBilled,
    required List<BillRx> paidBills,
    required double totalCollected,
    required bool isPhone,
  }) {
    final upiBills =
        paidBills.where((b) => b.paymentMethod == PaymentMethod.upi).toList();
    final cashBills =
        paidBills.where((b) => b.paymentMethod == PaymentMethod.cash).toList();
    final cardBills =
        paidBills.where((b) => b.paymentMethod == PaymentMethod.card).toList();

    final upiAmount =
        upiBills.fold<double>(0.0, (s, b) => s + b.totalAmount);
    final cashAmount =
        cashBills.fold<double>(0.0, (s, b) => s + b.totalAmount);
    final cardAmount =
        cardBills.fold<double>(0.0, (s, b) => s + b.totalAmount);

    final digitalAmount = upiAmount + cardAmount;

    return RxCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Payment Methods & Health',
                style: GoogleFonts.inter(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: RxTokens.textDark,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${paidBills.length} Collected Bills',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: RxTokens.textSubtle,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Cash vs Digital Visual Comparison Bar
          if (totalCollected > 0) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 10,
                child: Row(
                  children: [
                    Flexible(
                      flex: (digitalAmount * 10).round() > 0
                          ? (digitalAmount * 10).round()
                          : 1,
                      child: Container(color: const Color(0xFF2563EB)),
                    ),
                    Flexible(
                      flex: (cashAmount * 10).round() > 0
                          ? (cashAmount * 10).round()
                          : 1,
                      child: Container(color: const Color(0xFF10B981)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Digital (UPI & Card): ${RxFormatters.formatCurrency(digitalAmount)}',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF2563EB),
                  ),
                ),
                Text(
                  'Cash: ${RxFormatters.formatCurrency(cashAmount)}',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF10B981),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],

          // 3 Method Tiles: UPI, Cash, Card
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 550;

              final upiTile = _buildPaymentMethodTile(
                name: 'UPI / QR',
                icon: Icons.qr_code_rounded,
                amount: upiAmount,
                count: upiBills.length,
                totalCollected: totalCollected,
                accentColor: const Color(0xFF2563EB),
                bgColor: const Color(0xFFEFF6FF),
              );

              final cashTile = _buildPaymentMethodTile(
                name: 'Cash',
                icon: Icons.payments_outlined,
                amount: cashAmount,
                count: cashBills.length,
                totalCollected: totalCollected,
                accentColor: const Color(0xFF10B981),
                bgColor: const Color(0xFFECFDF5),
              );

              final cardTile = _buildPaymentMethodTile(
                name: 'Debit / Credit Card',
                icon: Icons.credit_card_outlined,
                amount: cardAmount,
                count: cardBills.length,
                totalCollected: totalCollected,
                accentColor: const Color(0xFF8B5CF6),
                bgColor: const Color(0xFFF5F3FF),
              );

              if (isWide) {
                return Row(
                  children: [
                    Expanded(child: upiTile),
                    const SizedBox(width: 12),
                    Expanded(child: cashTile),
                    const SizedBox(width: 12),
                    Expanded(child: cardTile),
                  ],
                );
              }

              return Column(
                children: [
                  upiTile,
                  const SizedBox(height: 8),
                  cashTile,
                  const SizedBox(height: 8),
                  cardTile,
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentMethodTile({
    required String name,
    required IconData icon,
    required double amount,
    required int count,
    required double totalCollected,
    required Color accentColor,
    required Color bgColor,
  }) {
    final pct =
        totalCollected > 0 ? (amount / totalCollected * 100).round() : 0;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: bgColor,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Icon(icon, size: 14, color: accentColor),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    name,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: RxTokens.textDark,
                    ),
                  ),
                ],
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '$pct%',
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            RxFormatters.formatCurrency(amount),
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: RxTokens.textDark,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '$count transactions',
            style: GoogleFonts.inter(
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
              color: RxTokens.textSubtle,
            ),
          ),
        ],
      ),
    );
  }

  // ── Recent Invoices Ledger with Inspection Sheet ──────────────────────────
  Widget _buildRecentInvoicesLedger({
    required List<BillRx> bills,
    required bool isPhone,
  }) {
    // Sort newest first
    final sortedBills = List<BillRx>.from(bills)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final displayBills = sortedBills.take(15).toList();

    return RxCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Recent Invoices & Receipts',
                    style: GoogleFonts.inter(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: RxTokens.textDark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Tap any invoice to inspect itemized particulars & particulars',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: RxTokens.textSubtle,
                    ),
                  ),
                ],
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${bills.length} total',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: RxTokens.textSubtle,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          if (displayBills.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'No invoices found for the selected filter & time range.',
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    color: RxTokens.textSubtle,
                  ),
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: displayBills.length,
              separatorBuilder: (context, _) => const Divider(
                height: 1,
                thickness: 0.8,
                color: Color(0xFFF1F5F9),
              ),
              itemBuilder: (context, index) {
                final bill = displayBills[index];
                return _buildInvoiceLedgerTile(bill, isPhone);
              },
            ),
        ],
      ),
    );
  }

  Widget _buildInvoiceLedgerTile(BillRx bill, bool isPhone) {
    final statusColor = bill.isPaid
        ? const Color(0xFF10B981)
        : (bill.isPendingReview
            ? const Color(0xFFF59E0B)
            : const Color(0xFFE11D48));
    final statusBg = bill.isPaid
        ? const Color(0xFFECFDF5)
        : (bill.isPendingReview
            ? const Color(0xFFFFFBEB)
            : const Color(0xFFFFF1F2));
    final statusText = bill.isPaid
        ? 'PAID'
        : (bill.isPendingReview ? 'AWAITING REVIEW' : 'PENDING');

    final paymentMethodIcon = bill.paymentMethod == PaymentMethod.upi
        ? Icons.qr_code_rounded
        : (bill.paymentMethod == PaymentMethod.card
            ? Icons.credit_card_outlined
            : Icons.payments_outlined);

    return InkWell(
      onTap: () => _showBillParticularsSheet(context, bill),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            // Bill Number & Status indicator circle
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: statusBg,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Icon(
                  bill.isPaid
                      ? Icons.check_circle_outline
                      : (bill.isPendingReview
                          ? Icons.hourglass_top_outlined
                          : Icons.receipt_long_outlined),
                  size: 20,
                  color: statusColor,
                ),
              ),
            ),
            const SizedBox(width: 12),

            // Patient Name, Bill ID, Doctor
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        bill.patientName.isNotEmpty
                            ? bill.patientName
                            : 'Patient',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: RxTokens.textDark,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: statusBg,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          statusText,
                          style: GoogleFonts.inter(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: statusColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${bill.id} • ${bill.date} • ${bill.items.length} items',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: RxTokens.textSubtle,
                    ),
                  ),
                ],
              ),
            ),

            // Payment method icon if paid
            if (bill.isPaid && bill.paymentMethod != null) ...[
              Tooltip(
                message: bill.paymentMethod!.name.toUpperCase(),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Icon(paymentMethodIcon,
                      size: 14, color: RxTokens.textSubtle),
                ),
              ),
              const SizedBox(width: 10),
            ],

            // Total Amount
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  RxFormatters.formatCurrency(bill.totalAmount),
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: RxTokens.textDark,
                  ),
                ),
                Text(
                  'Tap to inspect',
                  style: GoogleFonts.inter(
                    fontSize: 9.5,
                    color: RxTokens.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Itemized Invoice Particulars Bottom Sheet Modal ───────────────────────
  void _showBillParticularsSheet(BuildContext context, BillRx bill) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.82,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Drag Handle
              Container(
                margin: const EdgeInsets.only(top: 10, bottom: 6),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // Header Row
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          bill.id,
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: RxTokens.textDark,
                          ),
                        ),
                        Text(
                          'Invoice details & particulars breakdown',
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            color: RxTokens.textSubtle,
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: Color(0xFFF1F5F9)),

              // Patient & Doctor Info Bar
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                color: const Color(0xFFF8FAFC),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          bill.patientName,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: RxTokens.textDark,
                          ),
                        ),
                        Text(
                          bill.patientPhone.isNotEmpty
                              ? RxFormatters.formatPhone(bill.patientPhone)
                              : 'No phone',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: RxTokens.textSubtle,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          bill.doctorName,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: RxTokens.textDark,
                          ),
                        ),
                        Text(
                          bill.date,
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: RxTokens.textSubtle,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Particulars List
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 20, vertical: 14),
                  itemCount: bill.items.length,
                  separatorBuilder: (context, _) => const Divider(
                    height: 1,
                    color: Color(0xFFF1F5F9),
                  ),
                  itemBuilder: (context, idx) {
                    final item = bill.items[idx];
                    final catColor = _getCategoryColor(item.category);
                    final catBg = _getCategoryBgColor(item.category);

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: catBg,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  item.category.displayName.toUpperCase(),
                                  style: GoogleFonts.inter(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    color: catColor,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                item.name,
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: RxTokens.textDark,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            RxFormatters.formatCurrency(item.amount),
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: RxTokens.textDark,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              // Bottom Summary & Total Due
              Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  color: Color(0xFFF8FAFC),
                  border: Border(
                    top: BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'TOTAL AMOUNT',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                            color: RxTokens.textSubtle,
                          ),
                        ),
                        Text(
                          RxFormatters.formatCurrency(bill.totalAmount),
                          style: GoogleFonts.inter(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: RxTokens.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          bill.isPaid
                              ? 'Status: Paid via ${bill.paymentMethod?.name.toUpperCase() ?? "DIRECT"}'
                              : (bill.isPendingReview
                                  ? 'Status: Awaiting Doctor Review'
                                  : 'Status: Payment Pending'),
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: bill.isPaid
                                ? const Color(0xFF059669)
                                : const Color(0xFFD97706),
                          ),
                        ),
                        if (bill.paidAt != null)
                          Text(
                            DateFormat('d MMM, h:mm a').format(bill.paidAt!),
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: RxTokens.textSubtle,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ── Category Color & Icon Helpers for all 7 Billing Categories ─────────────

  Color _getCategoryColor(BillCategory cat) {
    switch (cat) {
      case BillCategory.consultation:
        return const Color(0xFF2563EB); // Blue
      case BillCategory.medicine:
        return const Color(0xFF10B981); // Emerald
      case BillCategory.registration:
        return const Color(0xFFF59E0B); // Amber
      case BillCategory.procedure:
        return const Color(0xFF06B6D4); // Cyan
      case BillCategory.xray:
        return const Color(0xFF8B5CF6); // Purple
      case BillCategory.surgery:
        return const Color(0xFFE11D48); // Rose
      case BillCategory.others:
        return const Color(0xFF64748B); // Slate
    }
  }

  Color _getCategoryBgColor(BillCategory cat) {
    switch (cat) {
      case BillCategory.consultation:
        return const Color(0xFFEFF6FF);
      case BillCategory.medicine:
        return const Color(0xFFECFDF5);
      case BillCategory.registration:
        return const Color(0xFFFFFBEB);
      case BillCategory.procedure:
        return const Color(0xFFECFEFF);
      case BillCategory.xray:
        return const Color(0xFFF5F3FF);
      case BillCategory.surgery:
        return const Color(0xFFFFF1F2);
      case BillCategory.others:
        return const Color(0xFFF8FAFC);
    }
  }

  IconData _getCategoryIcon(BillCategory cat) {
    switch (cat) {
      case BillCategory.consultation:
        return Icons.medical_services_outlined;
      case BillCategory.medicine:
        return Icons.medication_outlined;
      case BillCategory.registration:
        return Icons.badge_outlined;
      case BillCategory.procedure:
        return Icons.healing_outlined;
      case BillCategory.xray:
        return Icons.biotech_outlined;
      case BillCategory.surgery:
        return Icons.local_hospital_outlined;
      case BillCategory.others:
        return Icons.category_outlined;
    }
  }

  String _getCategorySublabel(BillCategory cat) {
    switch (cat) {
      case BillCategory.consultation:
        return 'OPD & Follow-ups';
      case BillCategory.medicine:
        return 'Pharmacy & Rx Items';
      case BillCategory.registration:
        return 'First Visit & Registry';
      case BillCategory.procedure:
        return 'Dressings & Minor OT';
      case BillCategory.xray:
        return 'Radiology & Imaging';
      case BillCategory.surgery:
        return 'OT & Daycare Charges';
      case BillCategory.others:
        return 'Clinical Supplies & Misc';
    }
  }
}
