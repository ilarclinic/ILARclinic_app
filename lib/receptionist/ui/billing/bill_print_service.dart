import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../data/models/bill_rx.dart';
import '../../data/models/clinic_config_rx.dart';
import '../../data/models/staff_rx.dart';
import '../shared/rx_formatters.dart';

class BillPrintService {
  BillPrintService._();

  static Future<void> printBill({
    required BillRx bill,
    required ClinicConfig config,
    required StaffSettings settings,
  }) async {
    final pdf = pw.Document();

    final pdfPageFormat = switch (settings.paperSize) {
      PaperSize.a5 => PdfPageFormat.a5,
      PaperSize.receipt80mm => const PdfPageFormat(80 * PdfPageFormat.mm, double.infinity, marginAll: 5 * PdfPageFormat.mm),
      _ => PdfPageFormat.a4,
    };

    pdf.addPage(
      pw.Page(
        pageFormat: pdfPageFormat,
        build: (pw.Context context) {
          return pw.Padding(
            padding: const pw.EdgeInsets.all(24),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // ── Clinic Header ───────────────────────────────────────────
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          config.clinicInfo.name,
                          style: pw.TextStyle(
                            fontSize: 20,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.teal900,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          config.clinicInfo.address,
                          style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
                        ),
                        pw.Text(
                          'Phone: ${config.clinicInfo.phone} · Email: ${config.clinicInfo.email}',
                          style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
                        ),
                      ],
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: PdfColors.grey400),
                        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        children: [
                          pw.Text('RECEIPT / INVOICE', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                          pw.Text(bill.id, style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.teal800)),
                          pw.Text('Date: ${bill.date}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                        ],
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 16),
                pw.Divider(thickness: 1, color: PdfColors.grey300),
                pw.SizedBox(height: 12),

                // ── Patient & Doctor Details ────────────────────────────────
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('PATIENT DETAILS', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.grey600)),
                        pw.Text(bill.patientName, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
                        pw.Text('Phone: ${bill.patientPhone}', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                      ],
                    ),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text('CONSULTING DOCTOR', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.grey600)),
                        pw.Text(bill.doctorName, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
                        pw.Text(bill.doctorSpecialty, style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                      ],
                    ),
                  ],
                ),
                pw.SizedBox(height: 20),

                // ── Line Items Table ────────────────────────────────────────
                pw.TableHelper.fromTextArray(
                  headers: ['#', 'Particulars / Service', 'Category', 'Amount (Rs.)'],
                  headerStyle: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                  headerDecoration: const pw.BoxDecoration(color: PdfColors.teal800),
                  cellHeight: 28,
                  cellAlignments: {
                    0: pw.Alignment.centerLeft,
                    1: pw.Alignment.centerLeft,
                    2: pw.Alignment.centerLeft,
                    3: pw.Alignment.centerRight,
                  },
                  data: List.generate(bill.items.length, (idx) {
                    final it = bill.items[idx];
                    final catLabel = it.category.name.toUpperCase();
                    return [
                      '${idx + 1}',
                      it.name,
                      catLabel,
                      it.amount.toStringAsFixed(2),
                    ];
                  }),
                ),
                pw.SizedBox(height: 16),

                // ── Totals & Payment Status ─────────────────────────────────
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Row(
                          children: [
                            pw.Text('Status: ', style: const pw.TextStyle(fontSize: 11)),
                            pw.Text(
                              bill.isPaid ? 'PAID' : 'PENDING PAYMENT',
                              style: pw.TextStyle(
                                fontSize: 11,
                                fontWeight: pw.FontWeight.bold,
                                color: bill.isPaid ? PdfColors.green800 : PdfColors.red800,
                              ),
                            ),
                          ],
                        ),
                        if (bill.isPaid && bill.paymentMethod != null) ...[
                          pw.Text(
                            'Paid by: ${bill.paymentMethod!.name.toUpperCase()}',
                            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
                          ),
                          if (bill.paidAt != null)
                            pw.Text(
                              'Paid on: ${RxFormatters.formatDateShort(bill.paidAt!)} at ${RxFormatters.formatTime(bill.paidAt!)}',
                              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
                            ),
                        ],
                      ],
                    ),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Row(
                          children: [
                            pw.Text('TOTAL AMOUNT: ', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                            pw.Text(
                              'Rs. ${bill.totalAmount.toStringAsFixed(2)}',
                              style: pw.TextStyle(
                                fontSize: 16,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColors.teal900,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
                pw.Spacer(),

                // ── Footer ──────────────────────────────────────────────────
                pw.Divider(thickness: 0.5, color: PdfColors.grey400),
                pw.SizedBox(height: 6),
                pw.Center(
                  child: pw.Text(
                    'Thank you for choosing ILAR Clinic. Wishing you good health!',
                    style: pw.TextStyle(fontSize: 9, fontStyle: pw.FontStyle.italic, color: PdfColors.grey600),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: '${bill.id}_receipt.pdf',
    );
  }
}

