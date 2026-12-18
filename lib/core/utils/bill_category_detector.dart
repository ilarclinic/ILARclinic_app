import '../../receptionist/data/models/bill_rx.dart';

/// Automatically infers [BillCategory] from a bill line item's description
/// so doctors do not need to manually pick a category for each item.
class BillCategoryDetector {
  BillCategoryDetector._();

  static BillCategory detect(String itemName) {
    final text = itemName.toLowerCase().trim();
    if (text.isEmpty) return BillCategory.others;

    if (text.contains('registration') ||
        text.contains('reg fee') ||
        text.contains('first visit') ||
        text.contains('new file')) {
      return BillCategory.registration;
    }

    if (text.contains('surgery') ||
        text.contains('surgical') ||
        text.contains('operation') ||
        text.contains('arthroscopy') ||
        text.contains('replacement') ||
        text.contains('c-section') ||
        text.contains('laparoscop') ||
        text.contains('hysteroscopy') ||
        text.contains('delivery') ||
        text.contains('ot ') ||
        text.contains(' acl')) {
      return BillCategory.surgery;
    }

    if (text.contains('x-ray') ||
        text.contains('xray') ||
        text.contains('scan') ||
        text.contains('mri') ||
        text.contains('ct ') ||
        text.contains('usg') ||
        text.contains('ultrasound') ||
        text.contains('radiology') ||
        text.contains('imaging') ||
        text.contains('ecg') ||
        text.contains('echo')) {
      return BillCategory.xray;
    }

    if (text.contains('procedure') ||
        text.contains('dressing') ||
        text.contains('suture') ||
        text.contains('stitch') ||
        text.contains('cast') ||
        text.contains('plaster') ||
        text.contains('pop') ||
        text.contains('splint') ||
        text.contains('wound') ||
        text.contains('injection') ||
        text.contains('inj') ||
        text.contains('iv ') ||
        text.contains('drip') ||
        text.contains('nebul') ||
        text.contains('physio')) {
      return BillCategory.procedure;
    }

    if (text.contains('medicine') ||
        text.contains('medication') ||
        RegExp(r'\bmeds?\b').hasMatch(text) ||
        text.contains('tablet') ||
        text.contains('tab ') ||
        text.contains('capsule') ||
        text.contains('cap ') ||
        text.contains('syrup') ||
        text.contains('ointment') ||
        text.contains('cream') ||
        text.contains('drop') ||
        text.contains('pharmacy') ||
        text.contains('drug')) {
      return BillCategory.medicine;
    }

    if (text.contains('consult') ||
        text.contains('opd') ||
        text.contains('follow up') ||
        text.contains('follow-up') ||
        text.contains('review') ||
        text.contains('doctor fee')) {
      return BillCategory.consultation;
    }

    return BillCategory.others;
  }
}
