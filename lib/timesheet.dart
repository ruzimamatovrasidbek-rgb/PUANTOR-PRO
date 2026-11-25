import 'dart:io';
import 'dart:ui' show PointerDeviceKind;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import 'attendance_status.dart';
import 'store.dart';
import 'timesheet_export.dart';

typedef TimesheetTranslation =
    String Function(String uz, String tr, String ru, String en);

class Timesheet extends StatefulWidget {
  const Timesheet({
    super.key,
    required this.store,
    required this.initialDate,
    required this.tr,
  });

  final Store store;
  final DateTime initialDate;
  final TimesheetTranslation tr;

  @override
  State<Timesheet> createState() => _TimesheetState();
}

class _TimesheetState extends State<Timesheet> {
  final horizontal = ScrollController();
  late DateTime month = DateTime(
    widget.initialDate.year,
    widget.initialDate.month,
  );
  TimesheetFilter filter = (company: null, site: null, crew: null);
  int page = 0;
  bool exporting = false;
  late Future<List<TimesheetRow>> rows = widget.store.timesheet(
    month,
    page,
    filter,
  );
  TimesheetTranslation get t => widget.tr;
  int get dayCount => DateTime(month.year, month.month + 1, 0).day;

  @override
  void dispose() {
    horizontal.dispose();
    super.dispose();
  }

  void load(int nextPage) => setState(() {
    page = nextPage;
    if (horizontal.hasClients) horizontal.jumpTo(0);
    rows = widget.store.timesheet(month, page, filter);
  });

  void moveMonth(int delta) {
    month = DateTime(month.year, month.month + delta);
    load(0);
  }

  Future<void> chooseFilter() async {
    final selected = await showDialog<TimesheetFilter>(
      context: context,
      builder: (_) => _FilterDialog(store: widget.store, filter: filter, tr: t),
    );
    if (!mounted || selected == null) return;
    filter = selected;
    load(0);
  }

  Future<void> export(TimesheetFormat format) async {
    final exportMonth = month;
    final exportFilter = filter;
    final name =
        'PUANTOR-PRO-${dayKey(exportMonth).substring(0, 7)}.${format.extension}';
    final workerLabel = t('Ishchi', 'Çalışan', 'Сотрудник', 'Worker');
    final unmarkedLabel = t(
      'Belgilanmagan',
      'İşaretlenmedi',
      'Без отметки',
      'Unmarked',
    );
    setState(() => exporting = true);
    try {
      final workers = await widget.store.exportTimesheet(
        exportMonth,
        exportFilter,
      );
      if (!mounted) return;
      final report = (
        format: format,
        month: exportMonth,
        workers: workers,
        workerLabel: workerLabel,
        unmarkedLabel: unmarkedLabel,
      );
      final Uint8List bytes;
      if (format == TimesheetFormat.pdf) {
        final title = t(
          'Oylik tabel',
          'Aylık puantaj',
          'Табель за месяц',
          'Monthly timesheet',
        );
        final signature = t('Imzo', 'İmza', 'Подпись', 'Signature');
        final font = await rootBundle.load('assets/fonts/DejaVuSans.ttf');
        final logo = await rootBundle.load('assets/puantor_logo.png');
        if (!mounted) return;
        bytes = await compute(exportTimesheetPdf, (
          report: report,
          font: font,
          logo: logo.buffer.asUint8List(logo.offsetInBytes, logo.lengthInBytes),
          title: title,
          signature: signature,
        ));
      } else {
        bytes = await compute(exportTimesheetBytes, report);
      }
      if (!mounted) return;
      final file = XFile.fromData(bytes, name: name, mimeType: format.mimeType);
      if (Platform.isWindows) {
        final destination = await getSaveLocation(
          suggestedName: name,
          acceptedTypeGroups: [
            XTypeGroup(label: format.extension, extensions: [format.extension]),
          ],
        );
        if (destination != null) await file.saveTo(destination.path);
      } else {
        await SharePlus.instance.share(
          ShareParams(files: [file], fileNameOverrides: [name]),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Hisobotni chiqarib bo‘lmadi',
                'Rapor dışa aktarılamadı',
                'Не удалось экспортировать отчёт',
                'Could not export the report',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: t(
                  'Oldingi oy',
                  'Önceki ay',
                  'Прошлый месяц',
                  'Previous month',
                ),
                onPressed: month.year == 2000 && month.month == 1
                    ? null
                    : () => moveMonth(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              Text(MaterialLocalizations.of(context).formatMonthYear(month)),
              IconButton(
                tooltip: t(
                  'Keyingi oy',
                  'Sonraki ay',
                  'Следующий месяц',
                  'Next month',
                ),
                onPressed: month.year == 2100 && month.month == 12
                    ? null
                    : () => moveMonth(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          OutlinedButton.icon(
            onPressed: chooseFilter,
            icon: Icon(
              filter.company == null ? Icons.filter_list : Icons.filter_alt,
            ),
            label: Text(t('Filtrlar', 'Filtreler', 'Фильтры', 'Filters')),
          ),
          PopupMenuButton<TimesheetFormat>(
            enabled: !exporting,
            onSelected: export,
            tooltip: t(
              'Hisobotni chiqarish',
              'Raporu dışa aktar',
              'Экспорт отчёта',
              'Export report',
            ),
            icon: exporting
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: TimesheetFormat.xlsx,
                child: Text('Excel (.xlsx)'),
              ),
              PopupMenuItem(
                value: TimesheetFormat.pdf,
                child: Text('PDF (.pdf)'),
              ),
              PopupMenuItem(
                value: TimesheetFormat.csv,
                child: Text('CSV (.csv)'),
              ),
            ],
          ),
        ],
      ),
      const SizedBox(height: 8),
      Expanded(
        child: FutureBuilder(
          future: rows,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: TextButton(
                  onPressed: () => load(page),
                  child: Text(
                    t('Qayta urinish', 'Tekrar dene', 'Повторить', 'Retry'),
                  ),
                ),
              );
            }
            final workers = snapshot.data!;
            if (workers.isEmpty) {
              return Center(
                child: Text(
                  t(
                    'Ishchilar topilmadi',
                    'Çalışan bulunamadı',
                    'Сотрудники не найдены',
                    'No workers found',
                  ),
                ),
              );
            }
            return Column(
              children: [
                Expanded(child: grid(workers.take(Store.pageSize))),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: t(
                        'Oldingi sahifa',
                        'Önceki sayfa',
                        'Предыдущая страница',
                        'Previous page',
                      ),
                      onPressed: page == 0 ? null : () => load(page - 1),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Text('${page + 1}'),
                    IconButton(
                      tooltip: t(
                        'Keyingi sahifa',
                        'Sonraki sayfa',
                        'Следующая страница',
                        'Next page',
                      ),
                      onPressed: workers.length <= Store.pageSize
                          ? null
                          : () => load(page + 1),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    ],
  );

  Widget grid(Iterable<TimesheetRow> workers) {
    final names = <Widget>[
      cell(
        t('Ishchi', 'Çalışan', 'Сотрудник', 'Worker'),
        width: 128,
        heading: true,
      ),
    ];
    final days = <Widget>[
      Row(
        children: [
          for (var day = 1; day <= dayCount; day++) cell('$day', heading: true),
          for (final status in AttendanceStatus.values)
            cell('Σ ${status.symbol}', heading: true),
          cell('Σ ·', heading: true),
        ],
      ),
    ];
    for (final worker in workers) {
      names.add(cell(worker.name, width: 128));
      days.add(
        Row(
          children: [
            for (var day = 1; day <= dayCount; day++)
              cell(worker.marks[day]?.symbol ?? '·'),
            for (final status in AttendanceStatus.values)
              cell(
                '${worker.marks.values.where((value) => value == status).length}',
              ),
            cell('${dayCount - worker.marks.length}'),
          ],
        ),
      );
    }
    return SingleChildScrollView(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(children: names),
          Expanded(
            child: Scrollbar(
              controller: horizontal,
              thumbVisibility: true,
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(
                  scrollbars: false,
                  dragDevices: {
                    ...ScrollConfiguration.of(context).dragDevices,
                    PointerDeviceKind.mouse,
                  },
                ),
                child: SingleChildScrollView(
                  controller: horizontal,
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: days,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget cell(String text, {double width = 40, bool heading = false}) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: width,
      height: 40,
      alignment: width == 128 ? Alignment.centerLeft : Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: heading ? colors.primary : colors.surface,
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Text(
        text,
        maxLines: width == 128 ? 2 : 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: heading
              ? colors.onPrimary
              : text == '+'
              ? colors.secondary
              : colors.onSurface,
          fontWeight: heading || text == '+' ? FontWeight.w700 : null,
        ),
      ),
    );
  }
}

class _FilterDialog extends StatefulWidget {
  const _FilterDialog({
    required this.store,
    required this.filter,
    required this.tr,
  });

  final Store store;
  final TimesheetFilter filter;
  final TimesheetTranslation tr;

  @override
  State<_FilterDialog> createState() => _FilterDialogState();
}

class _FilterDialogState extends State<_FilterDialog> {
  late final units = Future.wait(Unit.values.map(widget.store.units));
  late int? company = widget.filter.company;
  late int? site = widget.filter.site;
  late int? crew = widget.filter.crew;
  TimesheetTranslation get t => widget.tr;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(t('Filtrlar', 'Filtreler', 'Фильтры', 'Filters')),
    content: SizedBox(
      width: 360,
      child: FutureBuilder(
        future: units,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Text(
              t(
                'Tuzilma yuklanmadi',
                'Yapı yüklenemedi',
                'Структура не загружена',
                'Could not load organization',
              ),
            );
          }
          if (!snapshot.hasData) return const LinearProgressIndicator();
          final groups = snapshot.data!;
          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                dropdown(
                  t('Firma', 'Şirket', 'Компания', 'Company'),
                  groups[0],
                  company,
                  (value) {
                    company = value;
                    site = null;
                    crew = null;
                  },
                ),
                dropdown(
                  t('Obyekt', 'Şantiye', 'Объект', 'Site'),
                  groups[1].where((row) => row['company_id'] == company),
                  site,
                  (value) {
                    site = value;
                    crew = null;
                  },
                  enabled: company != null,
                ),
                dropdown(
                  t('Brigada', 'Ekip', 'Бригада', 'Crew'),
                  groups[2].where((row) => row['site_id'] == site),
                  crew,
                  (value) {
                    crew = value;
                  },
                  enabled: site != null,
                ),
              ],
            ),
          );
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(t('Bekor qilish', 'İptal', 'Отмена', 'Cancel')),
      ),
      FilledButton(
        onPressed: () =>
            Navigator.pop(context, (company: company, site: site, crew: crew)),
        child: Text(t('Qo‘llash', 'Uygula', 'Применить', 'Apply')),
      ),
    ],
  );

  Widget dropdown(
    String label,
    Iterable<RowData> values,
    int? selected,
    ValueChanged<int?> action, {
    bool enabled = true,
  }) => DropdownButtonFormField<int>(
    key: ValueKey((label, selected)),
    value: selected ?? 0,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      DropdownMenuItem(
        value: 0,
        child: Text(t('Barchasi', 'Tümü', 'Все', 'All')),
      ),
      for (final entry in values)
        DropdownMenuItem(
          value: entry['id'] as int,
          child: Text(entry['name'] as String, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: enabled
        ? (value) => setState(() => action(value == 0 ? null : value))
        : null,
  );
}
