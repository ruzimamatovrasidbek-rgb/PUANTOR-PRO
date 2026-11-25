import 'dart:convert';
import 'dart:typed_data';

import 'package:excel/excel.dart';

import 'attendance_status.dart';
import 'store.dart';

enum TimesheetFormat {
  csv('csv', 'text/csv'),
  xlsx(
    'xlsx',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  );

  const TimesheetFormat(this.extension, this.mimeType);
  final String extension;
  final String mimeType;
}

typedef ExportData = ({
  TimesheetFormat format,
  DateTime month,
  List<TimesheetRow> workers,
  String workerLabel,
  String unmarkedLabel,
});

Uint8List exportTimesheetBytes(ExportData data) {
  final days = DateTime(data.month.year, data.month.month + 1, 0).day;
  final headers = [
    'ID',
    data.workerLabel,
    for (var d = 1; d <= days; d++)
      dayKey(DateTime(data.month.year, data.month.month, d)),
    for (final status in AttendanceStatus.values) 'Σ ${status.symbol}',
    data.unmarkedLabel,
  ];

  if (data.format == TimesheetFormat.csv) {
    final csv = StringBuffer('\uFEFF')
      ..write('${headers.map(_csvText).join(',')}\r\n');
    for (final worker in data.workers) {
      final values = _values(worker, days);
      final cells = [
        for (final (index, value) in values.indexed)
          value is String
              ? _csvText(value, untrusted: index == 1)
              : value.toString(),
      ];
      csv.write('${cells.join(',')}\r\n');
    }
    return Uint8List.fromList(utf8.encode(csv.toString()));
  }

  final workbook = Excel.createExcel();
  final sheet = workbook[workbook.getDefaultSheet()!];
  sheet.appendRow(headers.map(TextCellValue.new).toList());
  for (final worker in data.workers) {
    sheet.appendRow([
      for (final value in _values(worker, days))
        value is int ? IntCellValue(value) : TextCellValue(value as String),
    ]);
  }
  return Uint8List.fromList(workbook.save()!);
}

List<Object> _values(TimesheetRow worker, int days) {
  final counts = <AttendanceStatus, int>{};
  for (final status in worker.marks.values) {
    counts.update(status, (count) => count + 1, ifAbsent: () => 1);
  }
  return [
    worker.id,
    worker.name,
    for (var d = 1; d <= days; d++) worker.marks[d]?.symbol ?? '',
    for (final status in AttendanceStatus.values) counts[status] ?? 0,
    days - worker.marks.length,
  ];
}

String _csvText(String value, {bool untrusted = false}) {
  final resemblesFormula = RegExp(r'^[\s\uFEFF]*[=+\-@]').hasMatch(value);
  final safe = untrusted && resemblesFormula ? "'$value" : value;
  return '"${safe.replaceAll('"', '""')}"';
}
