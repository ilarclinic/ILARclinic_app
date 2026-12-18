import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../receptionist/data/models/bill_rx.dart';
import '../../receptionist/data/models/clinic_config_rx.dart';
import '../../receptionist/ui/shared/rx_formatters.dart';

/// Generates and shares formal ILAR Clinic Bill / Invoice PDFs via the native OS share sheet.
class BillPdfService {
  BillPdfService._();

  /// Builds an A4 PDF invoice for [bill].
  static Future<Uint8List> generatePdfBytes({
    required BillRx bill,
    ClinicConfig? config,
  }) async {
    final pdf = pw.Document(
      title: 'ILAR Clinic Invoice - ${bill.id}',
      author: 'ILAR Clinic',
    );

    pw.Font fontRegular;
    pw.Font fontBold;
    try {
      fontRegular = await PdfGoogleFonts.interRegular();
      fontBold = await PdfGoogleFonts.interBold();
    } catch (_) {
      fontRegular = pw.Font.helvetica();
      fontBold = pw.Font.helveticaBold();
    }

    final clinicName = config?.clinicInfo.name ?? 'ILAR CLINIC';
    final clinicAddress = config?.clinicInfo.address ??
        '100 Feet Road, Gandhi Nagar, Puducherry';
    final clinicPhone = config?.clinicInfo.phone ?? '+91 95660 24185';

    final statusLabel = bill.isPaid
        ? 'PAID${bill.paymentMethod != null ? ' (${bill.paymentMethod!.name.toUpperCase()})' : ''}'
        : 'PENDING';

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Clinic Header
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.all(14),
                decoration: pw.BoxDecoration(
                  color: const PdfColor.fromInt(0xFF034DA2),
                  borderRadius: pw.BorderRadius.circular(6),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          clinicName,
                          style: pw.TextStyle(
                            font: fontBold,
                            fontSize: 16,
                            color: PdfColors.white,
                          ),
                        ),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          clinicAddress,
                          style: pw.TextStyle(
                            font: fontRegular,
                            fontSize: 9,
                            color: PdfColors.white,
                          ),
                        ),
                        pw.Text(
                          'Phone: $clinicPhone',
                          style: pw.TextStyle(
                            font: fontRegular,
                            fontSize: 9,
                            color: PdfColors.white,
                          ),
                        ),
                      ],
                    ),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text(
                          'INVOICE / BILL',
                          style: pw.TextStyle(
                            font: fontBold,
                            fontSize: 13,
                            color: PdfColors.white,
                          ),
                        ),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          bill.id,
                          style: pw.TextStyle(
                            font: fontBold,
                            fontSize: 10,
                            color: PdfColors.white,
                          ),
                        ),
                        pw.Text(
                          'Date: ${bill.date}',
                          style: pw.TextStyle(
                            font: fontRegular,
                            fontSize: 9,
                            color: PdfColors.white,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 16),

              // Patient & Doctor Meta
              pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: const PdfColor.fromInt(0xFFF8FAFC),
                  border: pw.Border.all(
                    color: const PdfColor.fromInt(0xFFE2E8F0),
                  ),
                  borderRadius: pw.BorderRadius.circular(6),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'PATIENT',
                          style: pw.TextStyle(
                            font: fontBold,
                            fontSize: 8.5,
                            color: PdfColors.grey700,
                          ),
                        ),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          bill.patientName,
                          style: pw.TextStyle(font: fontBold, fontSize: 11.5),
                        ),
                        if (bill.patientPhone.isNotEmpty)
                          pw.Text(
                            RxFormatters.formatPhone(bill.patientPhone),
                            style: pw.TextStyle(
                              font: fontRegular,
                              fontSize: 9.5,
                              color: PdfColors.grey700,
                            ),
                          ),
                      ],
                    ),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text(
                          'CONSULTING DOCTOR',
                          style: pw.TextStyle(
                            font: fontBold,
                            fontSize: 8.5,
                            color: PdfColors.grey700,
                          ),
                        ),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          bill.doctorName,
                          style: pw.TextStyle(font: fontBold, fontSize: 11),
                        ),
                        pw.Text(
                          'Status: $statusLabel',
                          style: pw.TextStyle(
                            font: fontBold,
                            fontSize: 9.5,
                            color: bill.isPaid
                                ? const PdfColor.fromInt(0xFF15803D)
                                : const PdfColor.fromInt(0xFFB45309),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 18),

              // Line Items Table
              pw.Table(
                border: pw.TableBorder.all(
                  color: const PdfColor.fromInt(0xFFE2E8F0),
                ),
                columnWidths: {
                  0: const pw.FlexColumnWidth(2),
                  1: const pw.FlexColumnWidth(5),
                  2: const pw.FlexColumnWidth(2),
                },
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(
                      color: PdfColor.fromInt(0xFFF1F5F9),
                    ),
                    children: [
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(
                          'Category',
                          style: pw.TextStyle(font: fontBold, fontSize: 9.5),
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(
                          'Particulars',
                          style: pw.TextStyle(font: fontBold, fontSize: 9.5),
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(
                          'Amount',
                          textAlign: pw.TextAlign.right,
                          style: pw.TextStyle(font: fontBold, fontSize: 9.5),
                        ),
                      ),
                    ],
                  ),
                  ...bill.items.map(
                    (item) => pw.TableRow(
                      children: [
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(8),
                          child: pw.Text(
                            item.category.displayName,
                            style: pw.TextStyle(
                              font: fontRegular,
                              fontSize: 9.5,
                            ),
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(8),
                          child: pw.Text(
                            item.name,
                            style: pw.TextStyle(
                              font: fontRegular,
                              fontSize: 9.5,
                            ),
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(8),
                          child: pw.Text(
                            'Rs. ${item.amount.toStringAsFixed(0)}',
                            textAlign: pw.TextAlign.right,
                            style: pw.TextStyle(
                              font: fontBold,
                              fontSize: 9.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 16),

              // Total Footer
              pw.Align(
                alignment: pw.Alignment.centerRight,
                child: pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: pw.BoxDecoration(
                    color: const PdfColor.fromInt(0xFFEFF6FF),
                    borderRadius: pw.BorderRadius.circular(6),
                    border: pw.Border.all(
                      color: const PdfColor.fromInt(0xFFBFDBFE),
                    ),
                  ),
                  child: pw.Row(
                    mainAxisSize: pw.MainAxisSize.min,
                    children: [
                      pw.Text(
                        'TOTAL AMOUNT:  ',
                        style: pw.TextStyle(
                          font: fontBold,
                          fontSize: 11,
                          color: const PdfColor.fromInt(0xFF0F172A),
                        ),
                      ),
                      pw.Text(
                        'Rs. ${bill.totalAmount.toStringAsFixed(0)}',
                        style: pw.TextStyle(
                          font: fontBold,
                          fontSize: 14,
                          color: const PdfColor.fromInt(0xFF034DA2),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              pw.Spacer(),
              pw.Divider(color: const PdfColor.fromInt(0xFFE2E8F0)),
              pw.Center(
                child: pw.Text(
                  'Thank you for visiting $clinicName.',
                  style: pw.TextStyle(
                    font: fontRegular,
                    fontSize: 9,
                    color: PdfColors.grey600,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );

    return pdf.save();
  }

  /// Generates the Bill PDF and opens the native OS share sheet (WhatsApp, Email, etc.).
  static Future<void> shareBillPdf({
    required BillRx bill,
    ClinicConfig? config,
  }) async {
    final bytes = await generatePdfBytes(bill: bill, config: config);
    final fileName = 'ILAR_Bill_${bill.id}.pdf';

    await Printing.sharePdf(
      bytes: bytes,
      filename: fileName,
    );
  }
}
