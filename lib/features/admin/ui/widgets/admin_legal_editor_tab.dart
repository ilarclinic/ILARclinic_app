import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/models/clinic_info_config.dart';
import '../../../../core/providers/clinic_live_config_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../services/admin_operations_service.dart';

/// Non-destructive Admin editor for Privacy Policy, Data Usage & Security,
/// and Terms & Conditions. Always pre-fills existing content so nothing is lost.
class AdminLegalEditorTab extends ConsumerStatefulWidget {
  final void Function(String action, String target) onAudit;

  const AdminLegalEditorTab({super.key, required this.onAudit});

  @override
  ConsumerState<AdminLegalEditorTab> createState() =>
      _AdminLegalEditorTabState();
}

class _AdminLegalEditorTabState extends ConsumerState<AdminLegalEditorTab> {
  int _selectedDoc = 0; // 0 = Privacy, 1 = Data Usage, 2 = Terms
  late LegalDocumentsConfig _draft;
  bool _initialized = false;
  bool _isSaving = false;

  @override
  Widget build(BuildContext context) {
    final liveLegal = ref.watch(legalDocumentsStreamProvider).valueOrNull ??
        const LegalDocumentsConfig();
    if (!_initialized) {
      _draft = liveLegal;
      _initialized = true;
    }

    final sections = _selectedDoc == 0
        ? _draft.privacySections
        : _selectedDoc == 1
            ? _draft.dataUsageSections
            : _draft.termsSections;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF0FDF4),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFBBF7D0)),
          ),
          child: Row(
            children: [
              const Icon(Icons.verified_user_outlined,
                  color: Color(0xFF15803D), size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Existing sections are preserved. Edit any section below or add a new section without losing current legal text.',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF166534),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, label: Text('Privacy')),
            ButtonSegment(value: 1, label: Text('Data Usage')),
            ButtonSegment(value: 2, label: Text('Terms')),
          ],
          selected: {_selectedDoc},
          onSelectionChanged: (v) => setState(() => _selectedDoc = v.first),
        ),
        const SizedBox(height: 16),
        ...List.generate(sections.length, (idx) {
          final item = sections[idx];
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: AppColors.cardBorder),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.title,
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Edit Section',
                        icon: const Icon(Icons.edit_outlined,
                            size: 18, color: AppColors.primary),
                        onPressed: () => _editSection(idx, item),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.body,
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      height: 1.45,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _addSection,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add Section'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _resetSelectedToDefaults,
                icon: const Icon(Icons.restore_rounded, size: 18),
                label: const Text('Reset Default'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        PrimaryButton(
          label: _isSaving ? 'Publishing...' : 'Publish Legal Updates Live',
          onPressed: _isSaving ? null : _publish,
        ),
        const SizedBox(height: 30),
      ],
    );
  }

  Future<void> _editSection(int index, LegalSectionItem current) async {
    final titleCtrl = TextEditingController(text: current.title);
    final bodyCtrl = TextEditingController(text: current.body);
    final updated = await showDialog<LegalSectionItem>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Legal Section'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Section Title'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: bodyCtrl,
                maxLines: 6,
                decoration: const InputDecoration(labelText: 'Section Content'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (titleCtrl.text.trim().isEmpty ||
                  bodyCtrl.text.trim().isEmpty) {
                return;
              }
              Navigator.pop(
                ctx,
                LegalSectionItem(
                  title: titleCtrl.text.trim(),
                  body: bodyCtrl.text.trim(),
                ),
              );
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    if (updated != null) {
      setState(() => _replaceSection(index, updated));
    }
  }

  Future<void> _addSection() async {
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    final created = await showDialog<LegalSectionItem>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Legal Section'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Section Title'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: bodyCtrl,
                maxLines: 5,
                decoration: const InputDecoration(labelText: 'Section Content'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (titleCtrl.text.trim().isEmpty ||
                  bodyCtrl.text.trim().isEmpty) {
                return;
              }
              Navigator.pop(
                ctx,
                LegalSectionItem(
                  title: titleCtrl.text.trim(),
                  body: bodyCtrl.text.trim(),
                ),
              );
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (created != null) {
      setState(() {
        if (_selectedDoc == 0) {
          _draft = _draft.copyWith(
              privacySections: [..._draft.privacySections, created]);
        } else if (_selectedDoc == 1) {
          _draft = _draft.copyWith(
              dataUsageSections: [..._draft.dataUsageSections, created]);
        } else {
          _draft =
              _draft.copyWith(termsSections: [..._draft.termsSections, created]);
        }
      });
    }
  }

  void _replaceSection(int idx, LegalSectionItem updated) {
    if (_selectedDoc == 0) {
      final list = List<LegalSectionItem>.from(_draft.privacySections);
      list[idx] = updated;
      _draft = _draft.copyWith(privacySections: list);
    } else if (_selectedDoc == 1) {
      final list = List<LegalSectionItem>.from(_draft.dataUsageSections);
      list[idx] = updated;
      _draft = _draft.copyWith(dataUsageSections: list);
    } else {
      final list = List<LegalSectionItem>.from(_draft.termsSections);
      list[idx] = updated;
      _draft = _draft.copyWith(termsSections: list);
    }
  }

  void _resetSelectedToDefaults() {
    setState(() {
      if (_selectedDoc == 0) {
        _draft = _draft.copyWith(
            privacySections: LegalDocumentsConfig.defaultPrivacySections);
      } else if (_selectedDoc == 1) {
        _draft = _draft.copyWith(
            dataUsageSections: LegalDocumentsConfig.defaultDataUsageSections);
      } else {
        _draft = _draft.copyWith(
            termsSections: LegalDocumentsConfig.defaultTermsSections);
      }
    });
  }

  Future<void> _publish() async {
    setState(() => _isSaving = true);
    try {
      await AdminOperationsService().saveLegalDocuments(_draft);
      widget.onAudit('Published Legal Documents', 'Privacy / Data Usage / Terms');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.primary,
            content: Text('Legal documents published live!'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text('Publish error: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
