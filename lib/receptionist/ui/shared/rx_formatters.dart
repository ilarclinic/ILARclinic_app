import 'package:intl/intl.dart';

class RxFormatters {
  RxFormatters._();

  static final NumberFormat _inrFormatter = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static final NumberFormat _inrDecimalFormatter = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  /// Format money with Indian grouping: ₹1,25,000
  static String formatCurrency(double amount) {
    if (amount.truncateToDouble() == amount) {
      return _inrFormatter.format(amount);
    }
    return _inrDecimalFormatter.format(amount);
  }

  /// Format date like "Tue, 14 Oct"
  static String formatDateShort(DateTime date) {
    return DateFormat('EEE, d MMM').format(date);
  }

  /// Format date like "14 Oct 2026"
  static String formatDateFull(DateTime date) {
    return DateFormat('d MMM yyyy').format(date);
  }

  /// Format 12-hour time like "10:30 AM"
  static String formatTime(DateTime time) {
    return DateFormat('h:mm a').format(time);
  }

  /// Format phone number cleanly: +91 98765 43210
  static String formatPhone(String phone) {
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 10) {
      return '+91 ${digits.substring(0, 5)} ${digits.substring(5)}';
    }
    if (digits.length == 12 && digits.startsWith('91')) {
      final sub = digits.substring(2);
      return '+91 ${sub.substring(0, 5)} ${sub.substring(5)}';
    }
    return phone;
  }
}

