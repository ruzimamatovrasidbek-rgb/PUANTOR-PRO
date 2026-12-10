import 'package:flutter_test/flutter_test.dart';
import 'package:puantor_pro/attendance_status.dart';
import 'package:puantor_pro/payroll.dart';

void main() {
  test('Kunlik ish haqi butun pul birliklarida hisoblanadi', () {
    const draft = PayrollDraft(
      currency: 'USD',
      rate: 1001,
      additions: 200,
      advances: 1800,
      deductions: 12,
    );
    const marks = [
      AttendanceStatus.present,
      AttendanceStatus.halfDay,
      AttendanceStatus.absent,
      AttendanceStatus.late,
    ];
    expect(draft.basicPay(marks), 1502);
    expect(draft.balance(marks), -110);
    expect(formatMoney(draft.balance(marks)), '−1.10');
    expect(parseMoney(' 10,1 '), 1010);
    expect(parseMoney('0.001'), isNull);
    expect(parseMoney('-5'), isNull);
  });
}
