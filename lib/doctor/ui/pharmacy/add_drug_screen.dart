import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../receptionist/ui/breakpoints.dart';
import '../../../receptionist/ui/shared/rx_formatters.dart';
import '../../../receptionist/ui/shared/rx_ui.dart';
import '../../data/models/medicine_rx.dart';
import '../../providers/doctor_providers.dart';
import '../../providers/doctor_session_provider.dart';

class AddDrugScreen extends ConsumerStatefulWidget {
  const AddDrugScreen({super.key});

  @override
  ConsumerState<AddDrugScreen> createState() => _AddDrugScreenState();
}

class _AddDrugScreenState extends ConsumerState<AddDrugScreen> {
  final _formKey = GlobalKey<FormState>();

  TextEditingController? _brandNameCtrlField;
  TextEditingController? _genericNameCtrlField;
  TextEditingController? _strengthCtrlField;
  TextEditingController? _quantityCtrlField;
  TextEditingController? _tabletsPerStripCtrlField;
  TextEditingController? _unitPriceCtrlField;
  TextEditingController? _stripPriceCtrlField;
  TextEditingController? _instructionsCtrlField;
  TextEditingController? _genericAutocompleteCtrl;

  TextEditingController get _brandNameCtrl =>
      _brandNameCtrlField ??= TextEditingController();
  TextEditingController get _genericNameCtrl =>
      _genericNameCtrlField ??= TextEditingController();
  TextEditingController get _strengthCtrl =>
      _strengthCtrlField ??= TextEditingController();
  TextEditingController get _quantityCtrl =>
      _quantityCtrlField ??= TextEditingController();
  TextEditingController get _tabletsPerStripCtrl =>
      _tabletsPerStripCtrlField ??= TextEditingController();
  TextEditingController get _unitPriceCtrl =>
      _unitPriceCtrlField ??= TextEditingController();
  TextEditingController get _stripPriceCtrl =>
      _stripPriceCtrlField ??= TextEditingController();
  TextEditingController get _instructionsCtrl =>
      _instructionsCtrlField ??= TextEditingController();

  DateTime? _selectedExpiryDate;
  bool _isAutoCalculating = false;

  String _selectedForm = 'Tablet';
  final List<String> _forms = const [
    'Tablet',
    'Capsule',
    'Syrup',
    'Injection',
    'Ointment',
    'Drops',
  ];

  String _selectedSpecialty = 'general';

  bool get _showStripFields =>
      _selectedForm == 'Tablet' || _selectedForm == 'Capsule';

  String _stockLabelFor(String form) {
    switch (form) {
      case 'Tablet':
      case 'Capsule':
        return 'Total intend';
      case 'Syrup':
      case 'Drops':
        return 'Bottles in stock';
      case 'Injection':
        return 'Ampoules in stock';
      case 'Ointment':
        return 'Tubes in stock';
      default:
        return 'Units in stock';
    }
  }

  String _stripCountLabelFor(String form) {
    if (form == 'Capsule') {
      return 'Capsules in 1 strip?';
    }
    return 'tablets in 1 strip?';
  }

  String _unitPriceLabelFor(String form) {
    switch (form) {
      case 'Tablet':
        return 'price of 1 tablet';
      case 'Capsule':
        return 'Price of 1 capsule';
      case 'Syrup':
      case 'Drops':
        return 'Price of 1 bottle';
      case 'Injection':
        return 'Price of 1 ampoule';
      case 'Ointment':
        return 'Price of 1 tube';
      default:
        return 'Price of 1 unit';
    }
  }

  @override
  void initState() {
    super.initState();
    _brandNameCtrlField = TextEditingController();
    _genericNameCtrlField = TextEditingController();
    _strengthCtrlField = TextEditingController();
    _quantityCtrlField = TextEditingController();
    _tabletsPerStripCtrlField = TextEditingController();
    _unitPriceCtrlField = TextEditingController();
    _stripPriceCtrlField = TextEditingController();
    _instructionsCtrlField = TextEditingController();

    final doctor = ref.read(doctorSessionProvider);
    _selectedSpecialty = doctor.specialtyGroup;
    _selectedExpiryDate = DateTime.now().add(const Duration(days: 365));
  }

  @override
  void dispose() {
    _brandNameCtrlField?.dispose();
    _genericNameCtrlField?.dispose();
    _strengthCtrlField?.dispose();
    _quantityCtrlField?.dispose();
    _tabletsPerStripCtrlField?.dispose();
    _unitPriceCtrlField?.dispose();
    _stripPriceCtrlField?.dispose();
    _instructionsCtrlField?.dispose();
    super.dispose();
  }

  // ── Pricing Auto-Calculation Engine ───────────────────────────────────────
  void _onUnitPriceChanged(String val) {
    if (!_showStripFields) return;
    if (_isAutoCalculating) return;
    _isAutoCalculating = true;

    final unitPrice = double.tryParse(val) ?? 0.0;
    final tabsPerStrip = int.tryParse(_tabletsPerStripCtrl.text) ?? 10;
    final computedStrip = unitPrice * tabsPerStrip;
    _stripPriceCtrl.text = computedStrip > 0
        ? computedStrip.toStringAsFixed(2)
        : '';

    _isAutoCalculating = false;
  }

  void _onStripPriceChanged(String val) {
    if (!_showStripFields) return;
    if (_isAutoCalculating) return;
    _isAutoCalculating = true;

    final stripPrice = double.tryParse(val) ?? 0.0;
    final tabsPerStrip = int.tryParse(_tabletsPerStripCtrl.text) ?? 10;
    if (tabsPerStrip > 0) {
      final computedUnit = stripPrice / tabsPerStrip;
      _unitPriceCtrl.text = computedUnit > 0
          ? computedUnit.toStringAsFixed(2)
          : '';
    }

    _isAutoCalculating = false;
  }

  void _onTabsPerStripChanged(String val) {
    if (!_showStripFields) return;
    if (_isAutoCalculating) return;
    _isAutoCalculating = true;

    final tabsPerStrip = int.tryParse(val) ?? 10;
    final unitPrice = double.tryParse(_unitPriceCtrl.text) ?? 0.0;
    if (tabsPerStrip > 0 && unitPrice > 0) {
      final computedStrip = unitPrice * tabsPerStrip;
      _stripPriceCtrl.text = computedStrip.toStringAsFixed(2);
    }

    _isAutoCalculating = false;
  }

  Future<void> _submitDrug() async {
    if (!_formKey.currentState!.validate()) return;

    final qty = int.tryParse(_quantityCtrl.text.trim()) ?? 0;
    final tabsPerStrip = _showStripFields
        ? (int.tryParse(_tabletsPerStripCtrl.text.trim()) ?? 10)
        : 1;
    final unitPrice = double.tryParse(_unitPriceCtrl.text.trim()) ?? 0.0;
    final stripPrice = _showStripFields
        ? (double.tryParse(_stripPriceCtrl.text.trim()) ??
              (unitPrice * tabsPerStrip))
        : unitPrice;

    final brand = _brandNameCtrl.text.trim();
    final generic = _genericNameCtrl.text.trim();
    final finalBrand = brand.isNotEmpty ? brand : generic;
    final finalGeneric = generic.isNotEmpty ? generic : brand;

    final newMed = MedicineRx(
      id: 'med_${DateTime.now().millisecondsSinceEpoch}',
      brandName: finalBrand,
      genericName: finalGeneric,
      form: _selectedForm,
      strength: _strengthCtrl.text.trim().isEmpty
          ? 'Standard'
          : _strengthCtrl.text.trim(),
      specialty: _selectedSpecialty,
      quantityInStock: qty,
      tabletsPerStrip: tabsPerStrip,
      pricePerUnit: unitPrice,
      stripPrice: stripPrice,
      expiryDate: _selectedExpiryDate,
      instructions: _instructionsCtrl.text.trim().isEmpty
          ? null
          : _instructionsCtrl.text.trim(),
      addedOn: DateTime.now(),
    );

    await ref.read(medicinesRepositoryProvider).addMedicine(newMed);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$finalBrand added to clinic inventory!'),
          backgroundColor: const Color(0xFF10B981),
        ),
      );
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPhone = RxBreakpoints.isPhone(context);
    final allMeds = ref.watch(allMedicinesWithCatalogueProvider);
    final existingBrands = allMeds.map((m) => m.brandName).toSet().toList();
    final existingGenerics = allMeds.map((m) => m.genericName).toSet().toList();

    return Scaffold(
      backgroundColor: RxTokens.canvasColor,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: RxTokens.textDark),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Add Drug to Clinic Inventory',
          style: GoogleFonts.inter(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: RxTokens.textDark,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isPhone ? 16 : 32,
            vertical: 24,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 740),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Card 1: Drug Identification & Form ────────────────────
                    RxCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '1. Drug Info',
                            style: GoogleFonts.inter(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: RxTokens.textDark,
                            ),
                          ),
                          const SizedBox(height: 16),
                          _buildLabel(
                            _genericNameCtrl.text.trim().isNotEmpty
                                ? 'Brand Name (Optional)'
                                : 'Brand Name *',
                          ),
                          const SizedBox(height: 6),
                          Autocomplete<String>(
                            optionsBuilder: (textEditingValue) {
                              final query = textEditingValue.text
                                  .trim()
                                  .toLowerCase();
                              if (query.isEmpty) {
                                return const Iterable<String>.empty();
                              }
                              final startsWith = existingBrands
                                  .where(
                                    (brand) =>
                                        brand.toLowerCase().startsWith(query),
                                  )
                                  .toList();
                              final contains = existingBrands
                                  .where(
                                    (brand) =>
                                        !brand.toLowerCase().startsWith(
                                          query,
                                        ) &&
                                        brand.toLowerCase().contains(query),
                                  )
                                  .toList();
                              return [...startsWith, ...contains].take(30);
                            },
                            onSelected: (val) {
                              _brandNameCtrl.text = val;
                              final match = allMeds
                                  .where(
                                    (m) =>
                                        m.brandName.toLowerCase() ==
                                        val.toLowerCase(),
                                  )
                                  .firstOrNull;
                              if (match != null) {
                                _genericNameCtrl.text = match.genericName;
                                _genericAutocompleteCtrl?.text =
                                    match.genericName;
                                _strengthCtrl.text = match.strength;
                                setState(() {
                                  _selectedForm = match.form;
                                  _selectedSpecialty = match.specialty;
                                  if (match.pricePerUnit > 0) {
                                    _unitPriceCtrl.text = match.pricePerUnit
                                        .toStringAsFixed(2);
                                  }
                                  if (match.stripPrice != null &&
                                      match.stripPrice! > 0) {
                                    _stripPriceCtrl.text = match.stripPrice!
                                        .toStringAsFixed(2);
                                  }
                                  if (match.tabletsPerStrip > 0) {
                                    _tabletsPerStripCtrl.text = match
                                        .tabletsPerStrip
                                        .toString();
                                  }
                                });
                              } else {
                                setState(() {});
                              }
                            },
                            fieldViewBuilder:
                                (
                                  context,
                                  controller,
                                  focusNode,
                                  onFieldSubmitted,
                                ) {
                                  return RxInputContainer(
                                    child: TextFormField(
                                      controller: controller,
                                      focusNode: focusNode,
                                      onChanged: (val) {
                                        _brandNameCtrl.text = val;
                                        setState(() {});
                                      },
                                      decoration: const InputDecoration(
                                        hintText: 'e.g. Zerodol-SP, Shelcal 500, Orofer XT',
                                        border: InputBorder.none,
                                        isDense: true,
                                      ),
                                      validator: (val) {
                                        final brand = (val ?? controller.text)
                                            .trim();
                                        final generic = _genericNameCtrl.text
                                            .trim();
                                        if (brand.isEmpty && generic.isEmpty) {
                                          return 'Enter Brand Name or Generic Name';
                                        }
                                        return null;
                                      },
                                    ),
                                  );
                                },
                          ),
                          const SizedBox(height: 16),
                          _buildLabel(
                            _brandNameCtrl.text.trim().isNotEmpty
                                ? 'Generic Name (Optional)'
                                : 'Generic Name *',
                          ),
                          const SizedBox(height: 6),
                          Autocomplete<String>(
                            optionsBuilder: (textEditingValue) {
                              final query = textEditingValue.text
                                  .trim()
                                  .toLowerCase();
                              if (query.isEmpty) {
                                return const Iterable<String>.empty();
                              }
                              final startsWith = existingGenerics
                                  .where(
                                    (gen) =>
                                        gen.toLowerCase().startsWith(query),
                                  )
                                  .toList();
                              final contains = existingGenerics
                                  .where(
                                    (gen) =>
                                        !gen.toLowerCase().startsWith(query) &&
                                        gen.toLowerCase().contains(query),
                                  )
                                  .toList();
                              return [...startsWith, ...contains].take(30);
                            },
                            onSelected: (val) {
                              _genericNameCtrl.text = val;
                              setState(() {});
                            },
                            fieldViewBuilder:
                                (
                                  context,
                                  controller,
                                  focusNode,
                                  onFieldSubmitted,
                                ) {
                                  _genericAutocompleteCtrl = controller;
                                  return RxInputContainer(
                                    child: TextFormField(
                                      controller: controller,
                                      focusNode: focusNode,
                                      onChanged: (val) {
                                        _genericNameCtrl.text = val;
                                        setState(() {});
                                      },
                                      decoration: const InputDecoration(
                                        hintText: 'e.g. Aceclofenac 100mg + Paracetamol 325mg',
                                        border: InputBorder.none,
                                        isDense: true,
                                      ),
                                      validator: (val) {
                                        final generic = (val ?? controller.text)
                                            .trim();
                                        final brand = _brandNameCtrl.text
                                            .trim();
                                        if (generic.isEmpty && brand.isEmpty) {
                                          return 'Enter Generic Name or Brand Name';
                                        }
                                        return null;
                                      },
                                    ),
                                  );
                                },
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _buildLabel('Drug Form *'),
                                    const SizedBox(height: 6),
                                    RxInputContainer(
                                      child: DropdownButtonHideUnderline(
                                        child: DropdownButton<String>(
                                          value: _selectedForm,
                                          isExpanded: true,
                                          items: _forms.map((f) {
                                            return DropdownMenuItem(
                                              value: f,
                                              child: Text(f),
                                            );
                                          }).toList(),
                                          onChanged: (val) {
                                            if (val != null) {
                                              setState(
                                                () => _selectedForm = val,
                                              );
                                            }
                                          },
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _buildLabel('Drug Strength *'),
                                    const SizedBox(height: 6),
                                    RxInputContainer(
                                      child: TextFormField(
                                        controller: _strengthCtrl,
                                        decoration: const InputDecoration(
                                          hintText: 'e.g. 500 mg, 650 mg',
                                          border: InputBorder.none,
                                          isDense: true,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          _buildLabel('Specialty Category'),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _buildSpecialtyChip(
                                'ortho',
                                'Orthopaedics',
                                Icons.accessibility_new,
                              ),
                              _buildSpecialtyChip(
                                'gynae',
                                'Gynaecology',
                                Icons.pregnant_woman,
                              ),
                              _buildSpecialtyChip(
                                'general',
                                'General',
                                Icons.local_pharmacy,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // ── Card 2: Stock & Reactive Price Calculator ──────────────
                    RxCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '2. Stock & Pricing',
                                style: GoogleFonts.inter(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: RxTokens.textDark,
                                ),
                              ),
                              if (_showStripFields)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEFF6FF),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'Auto-calculating',
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: RxTokens.primary,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _buildLabel(
                                      '${_stockLabelFor(_selectedForm)} *',
                                    ),
                                    const SizedBox(height: 6),
                                    RxInputContainer(
                                      child: TextFormField(
                                        controller: _quantityCtrl,
                                        keyboardType: TextInputType.number,
                                        decoration: const InputDecoration(
                                          border: InputBorder.none,
                                          isDense: true,
                                        ),
                                        validator: (val) {
                                          if (val == null ||
                                              val.trim().isEmpty) {
                                            return 'Stock required';
                                          }
                                          return null;
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (_showStripFields) ...[
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      _buildLabel(
                                        _stripCountLabelFor(_selectedForm),
                                      ),
                                      const SizedBox(height: 6),
                                      RxInputContainer(
                                        child: TextFormField(
                                          controller: _tabletsPerStripCtrl,
                                          keyboardType: TextInputType.number,
                                          onChanged: _onTabsPerStripChanged,
                                          decoration: const InputDecoration(
                                            border: InputBorder.none,
                                            isDense: true,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _buildLabel(
                                      _unitPriceLabelFor(_selectedForm),
                                    ),
                                    const SizedBox(height: 6),
                                    RxInputContainer(
                                      child: Row(
                                        children: [
                                          const Text(
                                            '₹',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              color: RxTokens.primary,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: TextFormField(
                                              controller: _unitPriceCtrl,
                                              keyboardType:
                                                  const TextInputType.numberWithOptions(
                                                    decimal: true,
                                                  ),
                                              onChanged: _onUnitPriceChanged,
                                              decoration: const InputDecoration(
                                                border: InputBorder.none,
                                                isDense: true,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (_showStripFields) ...[
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      _buildLabel('Price of 1 strip'),
                                      const SizedBox(height: 6),
                                      RxInputContainer(
                                        child: Row(
                                          children: [
                                            const Text(
                                              '₹',
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                color: RxTokens.primary,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: TextFormField(
                                                controller: _stripPriceCtrl,
                                                keyboardType:
                                                    const TextInputType.numberWithOptions(
                                                      decimal: true,
                                                    ),
                                                onChanged: _onStripPriceChanged,
                                                decoration:
                                                    const InputDecoration(
                                                      border: InputBorder.none,
                                                      isDense: true,
                                                    ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _buildLabel('Expiry Date'),
                                    const SizedBox(height: 6),
                                    InkWell(
                                      onTap: () async {
                                        final picked = await showDatePicker(
                                          context: context,
                                          initialDate:
                                              _selectedExpiryDate ??
                                              DateTime.now().add(
                                                const Duration(days: 365),
                                              ),
                                          firstDate: DateTime.now().subtract(
                                            const Duration(days: 30),
                                          ),
                                          lastDate: DateTime.now().add(
                                            const Duration(days: 365 * 5),
                                          ),
                                        );
                                        if (picked != null) {
                                          setState(
                                            () => _selectedExpiryDate = picked,
                                          );
                                        }
                                      },
                                      child: RxInputContainer(
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              _selectedExpiryDate != null
                                                  ? RxFormatters.formatDateFull(
                                                      _selectedExpiryDate!,
                                                    )
                                                  : 'Pick Expiry Date',
                                              style: GoogleFonts.inter(
                                                fontSize: 13,
                                                color: RxTokens.textDark,
                                              ),
                                            ),
                                            const Icon(
                                              Icons.calendar_today,
                                              size: 16,
                                              color: RxTokens.primary,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          _buildLabel('Storage Notes'),
                          const SizedBox(height: 6),
                          RxInputContainer(
                            child: TextFormField(
                              controller: _instructionsCtrl,
                              maxLines: 2,
                              decoration: const InputDecoration(
                                hintText: 'e.g. Store below 25°C; protect from direct sunlight',
                                border: InputBorder.none,
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Actions
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => context.pop(),
                          child: Text(
                            'Cancel',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: RxTokens.textSubtle,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        RxPrimaryButton(
                          label: 'Save Drug to Inventory',
                          icon: Icons.check,
                          onPressed: _submitDrug,
                        ),
                      ],
                    ),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: GoogleFonts.inter(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: RxTokens.textDark,
      ),
    );
  }

  Widget _buildSpecialtyChip(String value, String label, IconData icon) {
    final isSelected = _selectedSpecialty == value;
    return InkWell(
      onTap: () => setState(() => _selectedSpecialty = value),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? RxTokens.primary : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? RxTokens.primary : RxTokens.inputBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: isSelected ? Colors.white : RxTokens.textSubtle,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? Colors.white : RxTokens.textDark,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
