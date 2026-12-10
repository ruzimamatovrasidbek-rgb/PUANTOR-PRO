import 'dart:convert';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'attendance_status.dart';
import 'store.dart';

enum TimesheetFormat {
  csv('csv', 'text/csv'),
  pdf('pdf', 'application/pdf'),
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

  if (data.format != TimesheetFormat.xlsx) {
    throw ArgumentError.value(data.format, 'format');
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

typedef PdfExportData = ({
  ExportData report,
  ByteData font,
  Uint8List logo,
  String title,
  String signature,
});

Future<Uint8List> exportTimesheetPdf(PdfExportData data) async {
  final report = data.report;
  final font = pw.Font.ttf(data.font);
  final logo = pw.MemoryImage(data.logo);
  final document = pw.Document(title: data.title, author: 'PUANTOR PRO');
  final days = DateTime(report.month.year, report.month.month + 1, 0).day;
  final columns = [
    'ID',
    report.workerLabel,
    for (var day = 1; day <= days; day++) '$day',
    for (final status in AttendanceStatus.values) 'Σ${status.symbol}',
    'Σ·',
  ];
  const rowsPerPage = 22;
  final pageCount = report.workers.isEmpty
      ? 1
      : (report.workers.length + rowsPerPage - 1) ~/ rowsPerPage;
  final period = dayKey(report.month).substring(0, 7);
  for (var page = 0; page < pageCount; page++) {
    final rows = report.workers.skip(page * rowsPerPage).take(rowsPerPage);
    document.addPage(
      pw.Page(
        theme: pw.ThemeData.withFont(base: font),
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              children: [
                pw.Image(logo, width: 28, height: 28),
                pw.SizedBox(width: 9),
                pw.Text(
                  'PUANTOR PRO  |  ${data.title}  |  $period',
                  style: const pw.TextStyle(fontSize: 14),
                ),
              ],
            ),
            pw.SizedBox(height: 8),
            pw.Table(
              columnWidths: const {
                0: pw.FixedColumnWidth(29),
                1: pw.FixedColumnWidth(142),
              },
              defaultColumnWidth: const pw.FlexColumnWidth(),
              border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.35),
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [for (final value in columns) _pdfCell(value)],
                ),
                for (final worker in rows)
                  pw.TableRow(
                    children: [
                      for (final (index, value) in _values(
                        worker,
                        days,
                      ).indexed)
                        _pdfCell(value.toString(), name: index == 1),
                    ],
                  ),
              ],
            ),
            pw.SizedBox(height: 7),
            pw.Text(
              'Σ·  ${report.unmarkedLabel}',
              style: const pw.TextStyle(fontSize: 8),
            ),
            pw.Spacer(),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  '${data.signature} ____________________',
                  style: const pw.TextStyle(fontSize: 9),
                ),
                pw.Text(
                  '${page + 1} / $pageCount',
                  style: const pw.TextStyle(fontSize: 9),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
  return document.save();
}

pw.Widget _pdfCell(String text, {bool name = false}) => pw.Container(
  height: 20,
  padding: pw.EdgeInsets.symmetric(horizontal: name ? 3 : 0),
  alignment: name ? pw.Alignment.centerLeft : pw.Alignment.center,
  child: pw.Text(
    text,
    maxLines: name ? 2 : 1,
    overflow: pw.TextOverflow.clip,
    style: const pw.TextStyle(fontSize: 7),
  ),
);
