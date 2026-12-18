import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../receptionist/data/models/patient_rx.dart';
import '../../../receptionist/data/models/visit_rx.dart';
import '../../../receptionist/providers/receptionist_providers.dart';
import '../../../receptionist/ui/breakpoints.dart';
import '../../../receptionist/ui/shared/rx_ui.dart';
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
  String _selectedRange = 'This Month';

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
        final startOfDay = DateTime(
          startOfWeek.year,
          startOfWeek.month,
          startOfWeek.day,
        );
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

    final allVisits = visitsAsync.valueOrNull ?? const [];
    final allPrescriptions = prescriptionsAsync.valueOrNull ?? const [];
    final allSurgeries = surgeriesAsync.valueOrNull ?? const [];
    final allPatients = patientsAsync.valueOrNull ?? const [];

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
              // â”€â”€ Top Header Row with Integrated Range Filter â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
              LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= 640;

                  final headerTitles = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Practice Insights',
                        style: GoogleFonts.inter(
                          fontSize: isPhone ? 22 : 24,
                          fontWeight: FontWeight.w800,
                          color: RxTokens.textDark,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Clinical analytics and activity overview for ${doctor.name}',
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
                        Flexible(child: headerTitles),
                        const SizedBox(width: 12),
                        Flexible(child: rangeSelector),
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

              // â”€â”€ App Registrations Metric Card â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
              _buildAppRegistrationsBox(context, ref),
              const SizedBox(height: 16),

              // â”€â”€ Unified Minimal KPI Summary Bar â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
              RxCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 720;

                    final totalConsults = visitsInRange.length;
                    final completedConsults = visitsInRange
                        .where((v) => v.isCompleted)
                        .length;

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
                        .where(
                          (v) =>
                              v.checkInAt != null &&
                              v.isCompleted &&
                              v.updatedAt.isAfter(v.checkInAt!),
                        )
                        .map(
                          (v) => v.updatedAt.difference(v.checkInAt!).inMinutes,
                        )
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
                        label: isOrtho
                            ? 'Surgeries Advised'
                            : 'Deliveries & OT',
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
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 2.15,
                      children: metricItems,
                    );
                  },
                ),
              ),
              const SizedBox(height: 18),

              // â”€â”€ 2-Column Main Insights Grid â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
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
            ],
          ),
        ),
      ),
    );
  }

  // â”€â”€ Helper: KPI Item in Bar â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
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
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: RxTokens.textSubtle,
          ),
        ),
        const SizedBox(height: 3),
        Row(
          children: [
            Text(
              value,
              style: GoogleFonts.inter(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: RxTokens.textDark,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  badge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: badgeColor,
                  ),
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

  // â”€â”€ Card 1: Clinical Conditions Breakdown (Derived Dynamically) â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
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
              Expanded(
                child: Text(
                  isOrtho
                      ? 'Top Diagnosed Conditions'
                      : 'Clinical Care Distribution',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: RxTokens.textDark,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 7,
                  vertical: 2.5,
                ),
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

  // â”€â”€ Card 2: Practice Mix & Prescriptions (Derived Dynamically) â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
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
      final avgAge = (patientAges.reduce((a, b) => a + b) / patientAges.length)
          .round();
      ageSummary = 'Age spread: $minAgeâ€“$maxAge yrs (Average: $avgAge yrs)';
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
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
            ...topMeds.map(
              (entry) => Padding(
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
              ),
            ),
        ],
      ),
    );
  }

  // â”€â”€ App Registrations Minimal Box â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  Widget _buildAppRegistrationsBox(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(appRegistrationsStatsProvider);
    final stats = statsAsync.valueOrNull ?? AppRegistrationStats.empty;

    return RxCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      borderRadius: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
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
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1.5,
                                ),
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
                          const SizedBox(height: 2),
                          Text(
                            'Registered patients tracking across timeline',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: RxTokens.textSubtle,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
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
              border: Border.all(color: const Color(0xFFDBEAFE), width: 1),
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
              Flexible(
                child: Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                    color: isHighlighted ? accentColor : RxTokens.textSubtle,
                  ),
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
}
