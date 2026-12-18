import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

final _money = NumberFormat.currency(locale: 'en_US', symbol: 'E', decimalDigits: 2);
final _date = DateFormat('d MMM yyyy, HH:mm');

/// 50000 -> "E500.00"
String formatCents(num? cents) => _money.format((cents ?? 0) / 100);

/// "1,250.50" -> 1250.5 ; returns null when invalid or not positive.
double? parseAmount(String text) {
  final value = double.tryParse(text.replaceAll(',', '').replaceAll(' ', '').trim());
  if (value == null || value <= 0) return null;
  return value;
}

String formatDate(dynamic value) {
  if (value is Timestamp) return _date.format(value.toDate());
  return 'just now';
}

/// The current month as "2026-12".
String currentPeriod() => DateFormat('yyyy-MM').format(DateTime.now());

String kindLabel(String kind) => kind == 'loan_repayment' ? 'Loan repayment' : 'Contribution';

String requestTypeLabel(String type) {
  switch (type) {
    case 'loan':
      return 'Loan';
    case 'withdrawal':
      return 'Withdrawal';
    default:
      return 'Payout';
  }
}
