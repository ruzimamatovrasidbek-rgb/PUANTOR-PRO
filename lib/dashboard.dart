import 'package:flutter/material.dart';

import 'attendance_status.dart';
import 'store.dart';

class Dashboard extends StatefulWidget {
  const Dashboard({
    super.key,
    required this.store,
    required this.date,
    required this.tr,
  });

  final Store store;
  final DateTime date;
  final String Function(String, String, String, String) tr;

  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  late var snapshot = widget.store.dashboard(widget.date);
  String Function(String, String, String, String) get t => widget.tr;

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: snapshot,
    builder: (context, result) {
      if (result.hasError) {
        return Center(
          child: OutlinedButton(
            onPressed: () =>
                setState(() => snapshot = widget.store.dashboard(widget.date)),
            child: Text(
              t('Qayta urinish', 'Tekrar dene', 'Повторить', 'Retry'),
            ),
          ),
        );
      }
      final data = result.data;
      if (data == null) return const Center(child: CircularProgressIndicator());

      final unmarked =
          data.workers -
          data.marks.values.fold<int>(0, (sum, count) => sum + count);
      return ListView(
        children: [
          Text(
            MaterialLocalizations.of(context).formatFullDate(widget.date),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                metric(
                  t('Ishchilar', 'Çalışanlar', 'Сотрудники', 'Workers'),
                  data.workers,
                ),
                metric(
                  t('Firmalar', 'Şirketler', 'Компании', 'Companies'),
                  data.companies,
                ),
                metric(
                  t('Obyektlar', 'Şantiyeler', 'Объекты', 'Sites'),
                  data.sites,
                ),
                metric(
                  t('Brigadalar', 'Ekipler', 'Бригады', 'Crews'),
                  data.crews,
                ),
              ],
            ),
          ),
          Card(
            child: Column(
              children: [
                for (final status in AttendanceStatus.values)
                  metric(
                    '${status.symbol}  ${t(status.uz, status.tr, status.ru, status.en)}',
                    data.marks[status] ?? 0,
                  ),
                metric(
                  t(
                    'Belgilanmagan',
                    'İşaretlenmedi',
                    'Без отметки',
                    'Unmarked',
                  ),
                  unmarked,
                ),
              ],
            ),
          ),
        ],
      );
    },
  );

  Widget metric(String label, int count) =>
      ListTile(dense: true, title: Text(label), trailing: Text('$count'));
}
