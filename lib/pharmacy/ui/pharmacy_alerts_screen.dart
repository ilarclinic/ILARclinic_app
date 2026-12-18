import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../doctor/data/models/medicine_rx.dart';
import '../../doctor/providers/doctor_providers.dart';
import '../../receptionist/ui/breakpoints.dart';
import '../../receptionist/ui/shared/rx_ui.dart';
import '../../shared/widgets/center_loading_overlay.dart';

enum _AlertFilter { outOfStock, lowStock, expiringSoon }

/// Live Stock & Expiry Alert Monitor for the standalone Pharmacist portal.
class PharmacyAlertsScreen extends ConsumerStatefulWidget {
  const PharmacyAlertsScreen({super.key});

  @override
  ConsumerState<PharmacyAlertsScreen> createState() =>
      _PharmacyAlertsScreenState();
}

class _PharmacyAlertsScreenState extends ConsumerState<PharmacyAlertsScreen> {
  _AlertFilter _filter = _AlertFilter.outOfStock;

  Future<void> _quickRestock(MedicineRx med, int delta) async {
    await CenterLoadingOverlay.run(
      context,
      () => ref.read(medicinesRepositoryProvider).adjustStock(med.id, delta),
      message: 'Restocking ${med.brandName}...',
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Added +$delta units to ${med.brandName}'),
        backgroundColor: const Color(0xFF16A34A),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final medsAsync = ref.watch(medicinesStreamProvider);
    final isPhone = RxBreakpoints.isPhone(context);
    final now = DateTime.now();

    return Scaffold(
      backgroundColor: RxTokens.canvasColor,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isPhone ? 16 : 28,
            vertical: 18,
          ),
          child: medsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Error loading stock: $e')),
            data: (allMeds) {
              final outOfStock = allMeds
                  .where((m) => m.quantityInStock <= 0)
                  .toList();
              final lowStock = allMeds
                  .where(
                    (m) =>
                        m.quantityInStock > 0 &&
                        m.quantityInStock <= m.lowStockThreshold,
                  )
                  .toList();
              final expiringSoon = allMeds
                  .where(
                    (m) =>
                        m.expiryDate != null &&
                        m.expiryDate!.difference(now).inDays <= 30,
                  )
                  .toList();

              final activeList = switch (_filter) {
                _AlertFilter.outOfStock => outOfStock,
                _AlertFilter.lowStock => lowStock,
                _AlertFilter.expiringSoon => expiringSoon,
              };

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RxPageHeader(
                    title: 'Stock Alerts',
                    subtitle:
                        'Monitor out-of-stock, low-inventory, and expiring medicines',
                  ),
                  const SizedBox(height: 14),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildFilterChip(
                          label: 'Out of Stock (${outOfStock.length})',
                          selected: _filter == _AlertFilter.outOfStock,
                          accent: const Color(0xFFDC2626),
                          onTap: () =>
                              setState(() => _filter = _AlertFilter.outOfStock),
                        ),
                        const SizedBox(width: 8),
                        _buildFilterChip(
                          label: 'Low Stock (${lowStock.length})',
                          selected: _filter == _AlertFilter.lowStock,
                          accent: const Color(0xFFD97706),
                          onTap: () =>
                              setState(() => _filter = _AlertFilter.lowStock),
                        ),
                        const SizedBox(width: 8),
                        _buildFilterChip(
                          label: 'Expiring ≤ 30d (${expiringSoon.length})',
                          selected: _filter == _AlertFilter.expiringSoon,
                          accent: const Color(0xFF7C3AED),
                          onTap: () => setState(
                            () => _filter = _AlertFilter.expiringSoon,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: activeList.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.check_circle_outline_rounded,
                                  size: 48,
                                  color: const Color(0xFF16A34A)
                                      .withValues(alpha: 0.6),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'All clear in this category',
                                  style: GoogleFonts.inter(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: RxTokens.textDark,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ListView.separated(
                            itemCount: activeList.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, idx) {
                              final med = activeList[idx];
                              return RxCard(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            med.brandName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: GoogleFonts.inter(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              color: RxTokens.textDark,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${med.genericName} · ${med.form} ${med.strength}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: GoogleFonts.inter(
                                              fontSize: 12.5,
                                              color: RxTokens.textMuted,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Stock: ${med.quantityInStock} (Min ${med.lowStockThreshold})',
                                            style: GoogleFonts.inter(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: med.quantityInStock <= 0
                                                  ? const Color(0xFFDC2626)
                                                  : const Color(0xFFD97706),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: RxTokens.primaryBlue,
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 9,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.add_rounded,
                                        size: 16,
                                      ),
                                      label: Text(
                                        '+50',
                                        style: GoogleFonts.inter(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      onPressed: () => _quickRestock(med, 50),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool selected,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return ChoiceChip(
      label: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: selected ? Colors.white : accent,
        ),
      ),
      selected: selected,
      selectedColor: accent,
      backgroundColor: accent.withValues(alpha: 0.08),
      showCheckmark: false,
      side: BorderSide(color: accent.withValues(alpha: 0.3)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      onSelected: (_) => onTap(),
    );
  }
}
