import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puantor_pro/attendance_status.dart';
import 'package:puantor_pro/store.dart';
import 'package:puantor_pro/timesheet_export.dart';

void main() {
  final worker = TimesheetRow(id: 7, name: ' =test, "Özbek"')
    ..marks[1] = AttendanceStatus.present
    ..marks[29] = AttendanceStatus.sick;
  final month = DateTime(2024, 2);

  test('CSV: Unicode, qo‘shtirnoq, satr va formula himoyasi', () {
    final bytes = exportTimesheetBytes((
      format: TimesheetFormat.csv,
      month: month,
      workers: [worker],
      workerLabel: 'Ishchi',
      unmarkedLabel: 'Belgilanmagan',
    ));
    expect(bytes.take(3), [239, 187, 191]);
    final lines = utf8.decode(bytes).split('\r\n');
    expect(lines.first, contains('2024-02-29'));
    expect(lines.first, isNot(contains('2024-02-30')));
    expect(lines[1], startsWith('7,"\' =test, ""Özbek""","+"'));
    expect(lines[1], endsWith(',27'));
  });

  test('XLSX: haqiqiy fayl ochiladi, ID va jami son sifatida saqlanadi', () {
    final bytes = exportTimesheetBytes((
      format: TimesheetFormat.xlsx,
      month: month,
      workers: [worker],
      workerLabel: 'Ishchi',
      unmarkedLabel: 'Belgilanmagan',
    ));
    final workbook = Excel.decodeBytes(bytes);
    final rows = workbook.tables.values.single.rows;
    expect(rows[1][0]?.value, IntCellValue(7));
    expect(rows[1][1]?.value, TextCellValue(worker.name));
    expect(rows[1][2]?.value, TextCellValue('+'));
    expect(rows[1][30]?.value, TextCellValue('R'));
    expect(rows[1].last?.value, IntCellValue(27));
  });
  test('PDF: Unicode shrift, kabisa oyi va ikki sahifali tabel', () async {
    final names = List.generate(
      23,
      (index) =>
          TimesheetRow(id: index + 1, name: 'O‘tkir Işık Иванов ${index + 1}')
            ..marks[29] = AttendanceStatus.leave,
    );
    final bytes = await exportTimesheetPdf((
      report: (
        format: TimesheetFormat.pdf,
        month: month,
        workers: names,
        workerLabel: 'Ishchi',
        unmarkedLabel: 'Belgilanmagan',
      ),
      font: ByteData.sublistView(
        await File('assets/fonts/DejaVuSans.ttf').readAsBytes(),
      ),
      logo: await File('assets/puantor_logo.png').readAsBytes(),
      title: 'Oylik tabel',
      signature: 'Imzo',
    ));
    final content = latin1.decode(bytes);
    expect(content, startsWith('%PDF-'));
    expect(RegExp(r'/Type\s*/Page\b').allMatches(content).length, 2);
    expect(content, contains('/ToUnicode'));
  });
}
