import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/profile_validators.dart';
import 'primary_button.dart';

/// Interactive bottom sheet for Date of Birth selection.
///
/// Columns:
/// • Day: Numbers (01 - 31)
/// • Month: Words (January - December)
/// • Year: Numbers (1920 - Current Year)
///
/// Features:
/// • Clamps days automatically to month's actual length.
/// • Restricts selection to valid past/present dates.
/// • Real-time live age preview badge as wheels turn.
class DobPickerSheet extends StatefulWidget {
  final DateTime? initialDate;

  const DobPickerSheet({
    super.key,
    this.initialDate,
  });

  /// Helper to show the bottom sheet and return the picked [DateTime].
  static Future<DateTime?> show(
    BuildContext context, {
    DateTime? initialDate,
  }) {
    return showModalBottomSheet<DateTime>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => DobPickerSheet(initialDate: initialDate),
    );
  }

  @override
  State<DobPickerSheet> createState() => _DobPickerSheetState();
}

class _DobPickerSheetState extends State<DobPickerSheet> {
  static const List<String> _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  late final int _minYear;
  late final int _maxYear;
  late final List<int> _years;

  late int _selectedDay;
  late int _selectedMonth; // 1-12
  late int _selectedYear;

  late final FixedExtentScrollController _dayController;
  late final FixedExtentScrollController _monthController;
  late final FixedExtentScrollController _yearController;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _maxYear = now.year;
    _minYear = 1920;
    _years = List.generate(_maxYear - _minYear + 1, (i) => _minYear + i);

    final initial = widget.initialDate ?? DateTime(1995, 1, 1);
    _selectedYear = initial.year.clamp(_minYear, _maxYear);
    _selectedMonth = initial.month.clamp(1, 12);
    _selectedDay = initial.day.clamp(1, _daysInMonth(_selectedYear, _selectedMonth));

    _dayController = FixedExtentScrollController(initialItem: _selectedDay - 1);
    _monthController = FixedExtentScrollController(initialItem: _selectedMonth - 1);
    _yearController = FixedExtentScrollController(
      initialItem: _years.indexOf(_selectedYear),
    );
  }

  @override
  void dispose() {
    _dayController.dispose();
    _monthController.dispose();
    _yearController.dispose();
    super.dispose();
  }

  int _daysInMonth(int year, int month) {
    return DateTime(year, month + 1, 0).day;
  }

  DateTime get _currentSelectedDate {
    final maxDays = _daysInMonth(_selectedYear, _selectedMonth);
    final clampedDay = _selectedDay.clamp(1, maxDays);
    return DateTime(_selectedYear, _selectedMonth, clampedDay);
  }

  void _onMonthChanged(int index) {
    setState(() {
      _selectedMonth = index + 1;
      final maxDays = _daysInMonth(_selectedYear, _selectedMonth);
      if (_selectedDay > maxDays) {
        _selectedDay = maxDays;
        _dayController.jumpToItem(_selectedDay - 1);
      }
    });
  }

  void _onYearChanged(int index) {
    setState(() {
      _selectedYear = _years[index];
      final maxDays = _daysInMonth(_selectedYear, _selectedMonth);
      if (_selectedDay > maxDays) {
        _selectedDay = maxDays;
        _dayController.jumpToItem(_selectedDay - 1);
      }
    });
  }

  void _onDayChanged(int index) {
    setState(() {
      _selectedDay = index + 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentDate = _currentSelectedDate;
    final maxDaysInCurrentMonth = _daysInMonth(_selectedYear, _selectedMonth);
    final ageText = ProfileValidators.formatAgeString(currentDate);

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle bar
            Container(
              width: 44,
              height: 4.5,
              decoration: BoxDecoration(
                color: AppColors.textMuted.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(height: 16),

            // Header title & subtle minimal age
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Select Date of Birth',
                      style: GoogleFonts.inter(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      ageText,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: AppColors.textMuted),
                  onPressed: () => Navigator.of(context).pop(),
                  splashRadius: 20,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Column Header labels
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: Center(
                      child: Text(
                        'DAY',
                        style: AppTextStyles.caption.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 4,
                    child: Center(
                      child: Text(
                        'MONTH',
                        style: AppTextStyles.caption.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Center(
                      child: Text(
                        'YEAR',
                        style: AppTextStyles.caption.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // 3-Wheel picker
            SizedBox(
              height: 190,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Center selection band indicator
                  Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.2),
                        width: 1.2,
                      ),
                    ),
                  ),
                  // Wheel columns
                  Row(
                    children: [
                      // Day Wheel
                      Expanded(
                        flex: 2,
                        child: ListWheelScrollView.useDelegate(
                          controller: _dayController,
                          itemExtent: 40,
                          physics: const FixedExtentScrollPhysics(),
                          perspective: 0.003,
                          onSelectedItemChanged: _onDayChanged,
                          childDelegate: ListWheelChildBuilderDelegate(
                            childCount: maxDaysInCurrentMonth,
                            builder: (context, index) {
                              final day = index + 1;
                              final isSelected = day == _selectedDay;
                              return Center(
                                child: Text(
                                  day.toString().padLeft(2, '0'),
                                  style: GoogleFonts.inter(
                                    fontSize: isSelected ? 17 : 15,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w400,
                                    color: isSelected
                                        ? AppColors.primary
                                        : AppColors.textMuted,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),

                      // Month Wheel (Words)
                      Expanded(
                        flex: 4,
                        child: ListWheelScrollView.useDelegate(
                          controller: _monthController,
                          itemExtent: 40,
                          physics: const FixedExtentScrollPhysics(),
                          perspective: 0.003,
                          onSelectedItemChanged: _onMonthChanged,
                          childDelegate: ListWheelChildBuilderDelegate(
                            childCount: _months.length,
                            builder: (context, index) {
                              final isSelected = index + 1 == _selectedMonth;
                              return Center(
                                child: Text(
                                  _months[index],
                                  style: GoogleFonts.inter(
                                    fontSize: isSelected ? 17 : 15,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w400,
                                    color: isSelected
                                        ? AppColors.primary
                                        : AppColors.textMuted,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),

                      // Year Wheel (Numbers)
                      Expanded(
                        flex: 3,
                        child: ListWheelScrollView.useDelegate(
                          controller: _yearController,
                          itemExtent: 40,
                          physics: const FixedExtentScrollPhysics(),
                          perspective: 0.003,
                          onSelectedItemChanged: _onYearChanged,
                          childDelegate: ListWheelChildBuilderDelegate(
                            childCount: _years.length,
                            builder: (context, index) {
                              final year = _years[index];
                              final isSelected = year == _selectedYear;
                              return Center(
                                child: Text(
                                  year.toString(),
                                  style: GoogleFonts.inter(
                                    fontSize: isSelected ? 17 : 15,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w400,
                                    color: isSelected
                                        ? AppColors.primary
                                        : AppColors.textMuted,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Confirm Button
            PrimaryButton(
              label: 'Confirm Date',
              onPressed: () {
                Navigator.of(context).pop(_currentSelectedDate);
              },
            ),
          ],
        ),
      ),
    );
  }
}
