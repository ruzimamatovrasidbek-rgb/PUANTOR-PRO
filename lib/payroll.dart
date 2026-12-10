import 'attendance_status.dart';

const payrollCurrencies = ['UZS', 'TRY', 'USD', 'EUR', 'RUB'];

int? parseMoney(String input) {
  final match = RegExp(
    r'^([0-9]{1,12})(?:[.,]([0-9]{1,2}))?$',
  ).firstMatch(input.trim());
  if (match == null) return null;
  return int.parse(match[1]!) * 100 +
      int.parse((match[2] ?? '').padRight(2, '0'));
}

String formatMoney(int minor) {
  final amount = minor.abs();
  return '${minor < 0 ? '−' : ''}${amount ~/ 100}.${(amount % 100).toString().padLeft(2, '0')}';
}

class PayrollDraft {
  const PayrollDraft({
    required this.currency,
    required this.rate,
    required this.additions,
    required this.advances,
    required this.deductions,
  });

  final String currency;
  final int rate, additions, advances, deductions;

  int basicPay(Iterable<AttendanceStatus> marks) {
    var halfUnits = 0;
    for (final status in marks) {
      if (status == AttendanceStatus.present) halfUnits += 2;
      if (status == AttendanceStatus.halfDay) halfUnits += 1;
    }
    return (rate * halfUnits + 1) ~/ 2;
  }

  int balance(Iterable<AttendanceStatus> marks) =>
      basicPay(marks) + additions - advances - deductions;
}
