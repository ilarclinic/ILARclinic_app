import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../receptionist/ui/breakpoints.dart';
import '../../../receptionist/ui/shared/rx_formatters.dart';
import '../../../receptionist/ui/shared/rx_ui.dart';
import '../../data/models/medicine_rx.dart';
import '../../providers/doctor_providers.dart';
import '../../providers/doctor_session_provider.dart';

class PharmacyScreen extends ConsumerStatefulWidget {
  final String addDrugRoute;
  final bool isPharmacistPortal;

  const PharmacyScreen({
    super.key,
    this.addDrugRoute = '/doctor/pharmacy/add',
    this.isPharmacistPortal = false,
  });

  @override
  ConsumerState<PharmacyScreen> createState() => _PharmacyScreenState();
}

class _PharmacyScreenState extends ConsumerState<PharmacyScreen> {
  TextEditingController? _searchCtrlField;
  TextEditingController get _searchCtrl =>
      _searchCtrlField ??= TextEditingController();
  String? _selectedCategory;
  String? _selectedMedicineId;

  @override
  void initState() {
    super.initState();
    _searchCtrlField = TextEditingController();
    _selectedCategory = 'All';
  }

  @override
  void dispose() {
    _searchCtrlField?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final doctor = ref.watch(doctorSessionProvider);
    final medsAsync = ref.watch(medicinesStreamProvider);
    final isPhone = RxBreakpoints.isPhone(context);

    final categories = widget.isPharmacistPortal
        ? const ['All', 'General', 'Orthopaedics', 'Gynaecology']
        : [
            'All',
            doctor.specialtyGroup == 'ortho'
                ? 'Ortho + General'
                : 'Gynae + General',
            'Orthopaedics',
            'Gynaecology',
            'General',
          ];

    return Scaffold(
      backgroundColor: RxTokens.canvasColor,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isPhone ? 16 : 24,
            vertical: 18,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header Row ─────────────────────────────────────────────────
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pharmacy',
                          style: GoogleFonts.inter(
                            fontSize: isPhone ? 22 : 24,
                            fontWeight: FontWeight.w800,
                            color: RxTokens.textDark,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Clinic stock inventory, unit pricing, and prescription formulary',
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            color: RxTokens.textSubtle,
                          ),
                        ),
                      ],
                    ),
                  ),
                  isPhone
                      ? IconButton(
                          style: IconButton.styleFrom(
                            backgroundColor: RxTokens.primaryBlue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.all(10),
                          ),
                          icon: const Icon(Icons.add, size: 22),
                          tooltip: 'Add Drug',
                          onPressed: () => context.push(widget.addDrugRoute),
                        )
                      : RxPrimaryButton(
                          label: '+ Add Drug',
                          icon: Icons.add,
                          onPressed: () => context.push(widget.addDrugRoute),
                        ),
                ],
              ),
              const SizedBox(height: 12),

              // ── Compact Status Strip (Replacing 6 bulky cards) ─────────────
              medsAsync.maybeWhen(
                data: (allMeds) => _buildInventorySummaryStrip(allMeds),
                orElse: () => const SizedBox.shrink(),
              ),
              const SizedBox(height: 12),

              // ── Search & Filter Controls ──────────────────────────────────
              RxInputContainer(
                child: Row(
                  children: [
                    const Icon(
                      Icons.search_rounded,
                      color: RxTokens.textHint,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (_) => setState(() {}),
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          color: RxTokens.textDark,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Search brand name or salt formula...',
                          hintStyle: GoogleFonts.inter(
                            fontSize: 13.5,
                            color: RxTokens.textHint,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 12,
                          ),
                        ),
                      ),
                    ),
                    if (_searchCtrl.text.isNotEmpty)
                      GestureDetector(
                        onTap: () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6),
                          child: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: RxTokens.textMuted,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // Category Filter Chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: categories.map((cat) {
                    final isSelected = _selectedCategory == cat;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: ChoiceChip(
                        label: Text(
                          cat,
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
                          if (val) setState(() => _selectedCategory = cat);
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 14),

              // ── Master-Detail Layout ──────────────────────────────────────
              Expanded(
                child: medsAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) =>
                      Center(child: Text('Error loading medicines: $e')),
                  data: (medList) {
                    final query = _searchCtrl.text.trim().toLowerCase();
                    final filtered = medList.where((m) {
                      if (query.isNotEmpty) {
                        final matchesQuery =
                            m.brandName.toLowerCase().contains(query) ||
                            m.genericName.toLowerCase().contains(query);
                        if (!matchesQuery) return false;
                      }

                      if (_selectedCategory == 'Ortho + General') {
                        return m.specialty == 'ortho' ||
                            m.specialty == 'general';
                      } else if (_selectedCategory == 'Gynae + General') {
                        return m.specialty == 'gynae' ||
                            m.specialty == 'general';
                      } else if (_selectedCategory == 'Orthopaedics') {
                        return m.specialty == 'ortho';
                      } else if (_selectedCategory == 'Gynaecology') {
                        return m.specialty == 'gynae';
                      } else if (_selectedCategory == 'General') {
                        return m.specialty == 'general';
                      }
                      return true;
                    }).toList();

                    if (medList.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: const BoxDecoration(
                                color: Color(0xFFF1F5F9),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.medication_outlined,
                                size: 40,
                                color: RxTokens.textSubtle,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'No medicines in inventory yet',
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: RxTokens.textDark,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Add drugs to your clinic pharmacy formulary to track inventory and pricing.',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                color: RxTokens.textSubtle,
                              ),
                            ),
                            const SizedBox(height: 16),
                            RxPrimaryButton(
                              label: '+ Add First Drug',
                              icon: Icons.add,
                              onPressed: () => context.push(widget.addDrugRoute),
                            ),
                          ],
                        ),
                      );
                    }

                    if (filtered.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.search_off,
                              size: 44,
                              color: RxTokens.textSubtle,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'No medications found',
                              style: GoogleFonts.inter(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: RxTokens.textDark,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Try adjusting your search query or specialty filter.',
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                color: RxTokens.textSubtle,
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    // Auto-select first item if current selection not in filtered
                    MedicineRx? selectedMed;
                    if (_selectedMedicineId != null) {
                      selectedMed = filtered
                          .where((m) => m.id == _selectedMedicineId)
                          .firstOrNull;
                    }
                    selectedMed ??= filtered.first;

                    // Phone Layout: Single column list (tap opens modal sheet)
                    if (isPhone) {
                      return ListView.builder(
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final med = filtered[index];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _buildMedicineCard(
                              med: med,
                              isSelected: false,
                              onTap: () => _openDetailsSheet(med),
                            ),
                          );
                        },
                      );
                    }

                    // Desktop / Tablet: Master List (Left 5) + Unified Details Preview (Right 6)
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Left Pane: Clean Medicine List Cards
                        Expanded(
                          flex: 5,
                          child: ListView.builder(
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                              final med = filtered[index];
                              final isSelected = med.id == selectedMed?.id;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: _buildMedicineCard(
                                  med: med,
                                  isSelected: isSelected,
                                  onTap: () {
                                    setState(
                                      () => _selectedMedicineId = med.id,
                                    );
                                  },
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 16),

                        // Right Pane: Minimal Unified Details Preview
                        Expanded(
                          flex: 6,
                          child: _buildDetailsPreview(selectedMed),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Compact Inline Summary Strip ──────────────────────────────────────────
  Widget _buildInventorySummaryStrip(List<MedicineRx> allMeds) {
    if (allMeds.isEmpty) return const SizedBox.shrink();
    final totalDrugs = allMeds.length;
    final totalStock = allMeds.fold<int>(0, (sum, m) => sum + m.quantityInStock);
    final lowStockCount = allMeds.where((m) => m.isLowStock == true).length;
    final expiringSoonCount = allMeds
        .where((m) => m.isExpiringSoon == true)
        .length;
    final totalInventoryValue = allMeds.fold<double>(0, (sum, m) => sum + m.inventoryValue);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          // Total Count
          _buildCompactPill(
            icon: Icons.inventory_2_outlined,
            label: '$totalDrugs drugs · $totalStock units',
            bg: const Color(0xFFF1F5F9),
            textColor: const Color(0xFF475569),
          ),
          const SizedBox(width: 8),

          // Total Value
          _buildCompactPill(
            icon: Icons.currency_rupee_rounded,
            label: '${RxFormatters.formatCurrency(totalInventoryValue)} value',
            bg: const Color(0xFFECFDF5),
            textColor: const Color(0xFF059669),
          ),
          const SizedBox(width: 8),

          // Low Stock Alert (Only if > 0)
          if (lowStockCount > 0) ...[
            _buildCompactPill(
              icon: Icons.warning_amber_rounded,
              label: '$lowStockCount Low Stock (<=5)',
              bg: const Color(0xFFFEF3C7),
              textColor: const Color(0xFFB45309),
            ),
            const SizedBox(width: 8),
          ],

          // Expiring Soon Alert (Only if > 0)
          if (expiringSoonCount > 0) ...[
            _buildCompactPill(
              icon: Icons.schedule_rounded,
              label: '$expiringSoonCount Expiring soon (<60d)',
              bg: const Color(0xFFFFEDD5),
              textColor: const Color(0xFFC2410C),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCompactPill({
    required IconData icon,
    required String label,
    required Color bg,
    required Color textColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: textColor),
          const SizedBox(width: 6),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }

  // ── Clean & Minimal Medicine List Card ────────────────────────────────────
  Widget _buildMedicineCard({
    required MedicineRx med,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    Color stockBg;
    Color stockTextColor;
    String stockLabel;

    if (med.isOutOfStock) {
      stockBg = const Color(0xFFFEE2E2);
      stockTextColor = const Color(0xFFDC2626);
      stockLabel = 'Out of stock';
    } else if (med.isLowStock) {
      stockBg = const Color(0xFFFEF3C7);
      stockTextColor = const Color(0xFFD97706);
      stockLabel = 'Low: ${med.quantityInStock}';
    } else {
      stockBg = const Color(0xFFF0FDF4);
      stockTextColor = const Color(0xFF16A34A);
      stockLabel = '${med.quantityInStock} in stock';
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFFF0F7FF) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? RxTokens.primary : const Color(0xFFDCE2EA),
              width: isSelected ? 1.5 : 1.0,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: RxTokens.primary.withValues(alpha: 0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : [
                    BoxShadow(
                      color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Line 1: Brand Name + Stock Pill
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      med.brandName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: isSelected
                            ? RxTokens.primary
                            : RxTokens.textDark,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2.5,
                    ),
                    decoration: BoxDecoration(
                      color: stockBg,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      stockLabel,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: stockTextColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),

              // Line 2: Form, Strength & Unit Price
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      '${med.form} · ${med.strength}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: RxTokens.textSubtle,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '₹${med.pricePerUnit.toStringAsFixed(1)} / tab',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isSelected
                          ? RxTokens.primary
                          : const Color(0xFF475569),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Unified, Breathable Right Details Preview Pane ────────────────────────
  Widget _buildDetailsPreview(MedicineRx med, {bool isSheet = false}) {
    String specialtyTitle;
    if (med.specialty == 'ortho') {
      specialtyTitle = 'Orthopaedics';
    } else if (med.specialty == 'gynae') {
      specialtyTitle = 'Obstetrics & Gynaecology';
    } else {
      specialtyTitle = 'General Medicine';
    }

    return RxCard(
      padding: const EdgeInsets.all(22),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── 1. Header: Brand, Stock Status Pill & Salt Composition ──────
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        med.brandName,
                        style: GoogleFonts.inter(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: RxTokens.textDark,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              med.genericName,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                color: RxTokens.textSubtle,
                                height: 1.35,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.copy_rounded,
                              size: 15,
                              color: RxTokens.textSubtle,
                            ),
                            tooltip: 'Copy chemical salt',
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () {
                              Clipboard.setData(
                                ClipboardData(text: med.genericName),
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Copied: ${med.genericName}'),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3.5,
                  ),
                  decoration: BoxDecoration(
                    color: med.isExpired
                        ? const Color(0xFFFEE2E2)
                        : med.isExpiringSoon
                        ? const Color(0xFFFEF3C7)
                        : const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    med.isExpired
                        ? 'EXPIRED'
                        : med.isExpiringSoon
                        ? 'EXPIRING SOON'
                        : 'VALID STOCK',
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: med.isExpired
                          ? const Color(0xFFDC2626)
                          : med.isExpiringSoon
                          ? const Color(0xFFB45309)
                          : const Color(0xFF059669),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Form, Strength & Specialty Pills
            Row(
              children: [
                _buildTagPill(med.form),
                const SizedBox(width: 6),
                _buildTagPill(med.strength),
                const SizedBox(width: 6),
                _buildTagPill(specialtyTitle),
              ],
            ),
            const SizedBox(height: 20),
            const Divider(height: 1, color: Color(0xFFF1F5F9)),
            const SizedBox(height: 18),

            // ── 2. In-House Stock Counter & Quick Adjusters ──────────────────
            Text(
              'Current Stock',
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: RxTokens.textSubtle,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  '${med.quantityInStock}',
                  style: GoogleFonts.inter(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: med.isLowStock
                        ? const Color(0xFFD97706)
                        : RxTokens.primary,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'units',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: RxTokens.textSubtle,
                  ),
                ),
                const Spacer(),
                // Steppers: -10, -, +, +10
                _buildStepperBtn('-10', () {
                  ref
                      .read(medicinesRepositoryProvider)
                      .adjustStock(med.id, -10);
                }),
                const SizedBox(width: 6),
                _buildStepperBtn('-', () {
                  ref.read(medicinesRepositoryProvider).adjustStock(med.id, -1);
                }, icon: Icons.remove),
                const SizedBox(width: 8),
                _buildStepperBtn('+', () {
                  ref.read(medicinesRepositoryProvider).adjustStock(med.id, 1);
                }, icon: Icons.add),
                const SizedBox(width: 6),
                _buildStepperBtn('+10', () {
                  ref.read(medicinesRepositoryProvider).adjustStock(med.id, 10);
                }),
              ],
            ),
            const SizedBox(height: 20),
            const Divider(height: 1, color: Color(0xFFF1F5F9)),
            const SizedBox(height: 18),

            // ── 3. Clean Key Specifications (No inner nested box) ───────────
            Text(
              'Pricing Details',
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: RxTokens.textSubtle,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      _buildSpecItem(
                        'Unit Price',
                        '₹${med.pricePerUnit.toStringAsFixed(2)}',
                      ),
                      const SizedBox(height: 12),
                      _buildSpecItem(
                        'Strip Price',
                        '₹${(med.stripPrice ?? (med.pricePerUnit * med.tabletsPerStrip)).toStringAsFixed(2)} (${med.tabletsPerStrip} tabs)',
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: Column(
                    children: [
                      _buildSpecItem(
                        'Stock Value',
                        '₹${RxFormatters.formatCurrency(med.inventoryValue)}',
                      ),
                      const SizedBox(height: 12),
                      _buildSpecItem(
                        'Expiry Date',
                        med.expiryDate != null
                            ? RxFormatters.formatDateShort(med.expiryDate!)
                            : 'Not recorded',
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // ── 4. Clinical Storage Instructions (If recorded) ──────────────
            if (med.instructions != null && med.instructions!.isNotEmpty) ...[
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline,
                      size: 15,
                      color: Color(0xFFB45309),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        med.instructions!,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: const Color(0xFF92400E),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 24),

            // ── 5. Clean Action Buttons ─────────────────────────────────────
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.copy_rounded, size: 15),
                    label: Text(
                      'Copy Info',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: RxTokens.primary,
                      side: const BorderSide(color: Color(0xFFBFDBFE)),
                      backgroundColor: const Color(0xFFF8FAFC),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(
                          text:
                              '${med.brandName} (${med.strength}) - ${med.genericName} [₹${med.pricePerUnit}/tab]',
                        ),
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Copied ${med.brandName} details'),
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    },
                  ),
                ),
                if (isSheet) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: RxTokens.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Close'),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 16,
                  color: Color(0xFFDC2626),
                ),
                label: Text(
                  'Delete Drug from Inventory',
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFDC2626),
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFDC2626),
                  side: const BorderSide(color: Color(0xFFFECACA)),
                  backgroundColor: const Color(0xFFFEF2F2),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: () => _confirmDeleteMedicine(med, isSheet: isSheet),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTagPill(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: const Color(0xFF475569),
        ),
      ),
    );
  }

  Widget _buildSpecItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: RxTokens.textSubtle,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: RxTokens.textDark,
          ),
        ),
      ],
    );
  }

  Widget _buildStepperBtn(
    String text,
    VoidCallback onPressed, {
    IconData? icon,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFCBD5E1)),
          ),
          child: icon != null
              ? Icon(icon, size: 14, color: RxTokens.textDark)
              : Text(
                  text,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: RxTokens.textDark,
                  ),
                ),
        ),
      ),
    );
  }

  void _openDetailsSheet(MedicineRx med) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.85,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Expanded(child: _buildDetailsPreview(med, isSheet: true)),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteMedicine(
    MedicineRx med, {
    required bool isSheet,
  }) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(
          'Delete ${med.brandName}?',
          style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        content: Text(
          'Are you sure you want to remove "${med.brandName}" from clinic inventory? This will permanently delete it from both the app and the backend.',
          style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF475569)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancel',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                color: const Color(0xFF64748B),
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      if (isSheet) {
        Navigator.of(context).pop();
      }
      setState(() {
        if (_selectedMedicineId == med.id) {
          _selectedMedicineId = null;
        }
      });
      await ref.read(medicinesRepositoryProvider).deleteMedicine(med.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${med.brandName} removed from inventory'),
            backgroundColor: const Color(0xFFDC2626),
          ),
        );
      }
    }
  }
}
