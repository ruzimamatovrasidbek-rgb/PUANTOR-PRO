import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' as sqlite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase/supabase.dart';

import 'attendance_status.dart';
import 'cloud_account.dart';
import 'dashboard.dart';
import 'payroll_dialog.dart';
import 'store.dart';
import 'timesheet.dart';
import 'worker_qr.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    if (Platform.isWindows) sqfliteFfiInit();
    final directory = await getApplicationSupportDirectory();
    await directory.create(recursive: true);
    final store = await Store.open(
      Platform.isWindows ? databaseFactoryFfi : sqlite.databaseFactory,
      directory.path,
    );
    const url = String.fromEnvironment('SUPABASE_URL');
    const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
    final endpoint = Uri.tryParse(url);
    final cloud =
        endpoint?.scheme == 'https' &&
            endpoint!.host.endsWith('.supabase.co') &&
            key.startsWith('sb_publishable_')
        ? SupabaseClient(url, key)
        : null;
    runApp(PuantorApp(store: store, cloud: cloud));
  } catch (_) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text(
              'Mahalliy bazani ochib bo‘lmadi. Dasturga qayta kiring.',
            ),
          ),
        ),
      ),
    );
  }
}

const navy = Color(0xff102a43);
const gold = Color(0xfff4c45c);
const green = Color(0xff18704a);

class PuantorApp extends StatefulWidget {
  const PuantorApp({super.key, required this.store, this.cloud});
  final SupabaseClient? cloud;
  final Store store;

  @override
  State<PuantorApp> createState() => _PuantorAppState();
}

class _PuantorAppState extends State<PuantorApp> {
  String language = 'uz';

  String tr(String uz, String tr, String ru, String en) => switch (language) {
    'tr' => tr,
    'ru' => ru,
    'en' => en,
    _ => uz,
  };

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'PUANTOR PRO',
    locale: Locale(language),
    supportedLocales: const [
      Locale('uz'),
      Locale('tr'),
      Locale('ru'),
      Locale('en'),
    ],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: navy,
      ).copyWith(primary: navy, secondary: green, tertiary: gold),
      scaffoldBackgroundColor: const Color(0xfff5f7fa),
      appBarTheme: const AppBarTheme(
        backgroundColor: navy,
        foregroundColor: Colors.white,
      ),
    ),
    home: Home(
      cloud: widget.cloud,
      store: widget.store,
      tr: tr,
      language: language,
      onLanguage: (value) => setState(() => language = value),
    ),
  );
}

typedef Translate = String Function(String uz, String tr, String ru, String en);

class Home extends StatefulWidget {
  const Home({
    super.key,
    this.cloud,
    required this.store,
    required this.tr,
    required this.language,
    required this.onLanguage,
  });
  final SupabaseClient? cloud;
  final Store store;
  final Translate tr;
  final String language;
  final ValueChanged<String> onLanguage;

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int section = 0;
  int page = 0;
  String search = '';
  DateTime date = DateTime.now();
  late Future<List<RowData>> workerRows = store.workers(search, page, date);
  late Future<List<List<RowData>>> unitRows = Future.wait(
    Unit.values.map((unit) => store.units(unit)),
  );
  Store get store => widget.store;
  Translate get t => widget.tr;

  void refresh() => setState(() {
    workerRows = store.workers(search, page, date);
    unitRows = Future.wait(Unit.values.map((unit) => store.units(unit)));
  });

  void error() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          t(
            'Amal bajarilmadi. Ma’lumotlarni tekshirib qayta urining.',
            'İşlem başarısız. Bilgileri kontrol edip tekrar deneyin.',
            'Операция не выполнена. Проверьте данные и повторите.',
            'The operation failed. Check the data and try again.',
          ),
        ),
      ),
    );
  }

  String unitLabel(Unit unit) => switch (unit) {
    Unit.company => t('Firma', 'Şirket', 'Компания', 'Company'),
    Unit.site => t('Obyekt', 'Şantiye', 'Объект', 'Site'),
    Unit.crew => t('Brigada', 'Ekip', 'Бригада', 'Crew'),
  };

  String get save => t('Saqlash', 'Kaydet', 'Сохранить', 'Save');
  String get cancel => t('Bekor qilish', 'İptal', 'Отмена', 'Cancel');
  String get nameLabel => t('Nomi', 'Ad', 'Название', 'Name');

  Future<void> addUnit(Unit unit, List<RowData> parents) async {
    final parentUnit = switch (unit) {
      Unit.company => null,
      Unit.site => Unit.company,
      Unit.crew => Unit.site,
    };
    if (parentUnit != null && parents.isEmpty) return;
    final result = await showDialog<FormResult>(
      context: context,
      builder: (_) => EntryDialog(
        title: unitLabel(unit),
        nameLabel: nameLabel,
        save: save,
        cancel: cancel,
        choices: parents,
        choiceLabel: parentUnit == null ? null : unitLabel(parentUnit),
      ),
    );
    if (result == null) return;
    await change(() => store.addUnit(unit, result.name, result.choice));
  }

  Future<void> worker([RowData? row]) async {
    try {
      final crews = await store.crewChoices();
      if (!mounted) return;
      if (crews.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Avval firma, obyekt va brigada yarating.',
                'Önce şirket, şantiye ve ekip oluşturun.',
                'Сначала создайте компанию, объект и бригаду.',
                'Create a company, site and crew first.',
              ),
            ),
          ),
        );
        return;
      }
      final result = await showDialog<FormResult>(
        context: context,
        builder: (_) => EntryDialog(
          title: t(
            'Ishchi kartochkasi',
            'Çalışan kartı',
            'Карточка сотрудника',
            'Worker profile',
          ),
          nameLabel: t(
            'Ism va familiya',
            'Ad ve soyad',
            'Имя и фамилия',
            'Full name',
          ),
          phoneLabel: t('Telefon', 'Telefon', 'Телефон', 'Phone'),
          positionLabel: t('Lavozim', 'Görev', 'Должность', 'Position'),
          save: save,
          cancel: cancel,
          choices: crews,
          choiceLabel: unitLabel(Unit.crew),
          row: row,
        ),
      );
      if (result == null) return;
      await change(
        () => store.saveWorker(
          id: row?['id'] as int?,
          crew: result.choice!,
          name: result.name,
          phone: result.phone,
          position: result.position,
        ),
      );
    } catch (_) {
      error();
    }
  }

  Future<void> change(Future<void> Function() action) async {
    try {
      await action();
      if (mounted) refresh();
    } catch (_) {
      error();
    }
  }

  Future<void> selectDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
    );
    if (selected == null || !mounted) return;
    date = selected;
    refresh();
  }

  Future<void> scanWorkerQr() async {
    final token = await Navigator.of(
      context,
    ).push<String>(MaterialPageRoute(builder: (_) => WorkerQrScanner(tr: t)));
    if (!mounted || token == null) return;
    try {
      final row = await store.findWorkerQr(token);
      if (!mounted) return;
      if (row == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Bu QR kod ushbu qurilmada topilmadi.',
                'Bu QR kodu bu cihazda bulunamadı.',
                'Этот QR-код не найден на устройстве.',
                'This QR code was not found on this device.',
              ),
            ),
          ),
        );
      } else {
        await worker(row);
      }
    } catch (_) {
      error();
    }
  }

  Future<void> monthly(RowData row) => showDialog<void>(
    context: context,
    builder: (_) =>
        MonthlyDialog(store: store, worker: row, initialDate: date, tr: t),
  );

  @override
  Widget build(BuildContext context) {
    final workersLabel = t('Ishchilar', 'Çalışanlar', 'Сотрудники', 'Workers');
    final structureLabel = t('Tuzilma', 'Yapı', 'Структура', 'Organization');
    return Scaffold(
      appBar: AppBar(
        title: const Text('PUANTOR PRO'),
        actions: [
          if (Platform.isAndroid)
            IconButton(
              tooltip: t(
                'Ishchi QR kodini skanerlash',
                'Çalışan QR kodunu tara',
                'Сканировать QR-код сотрудника',
                'Scan worker QR code',
              ),
              icon: const Icon(Icons.qr_code_scanner),
              onPressed: scanWorkerQr,
            ),
          if (widget.cloud case final client?)
            IconButton(
              tooltip: t(
                'Server akkaunti',
                'Sunucu hesabı',
                'Аккаунт сервера',
                'Server account',
              ),
              icon: const Icon(Icons.cloud_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => CloudAccount(client: client),
                ),
              ),
            ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.language),
            tooltip: t('Til', 'Dil', 'Язык', 'Language'),
            initialValue: widget.language,
            onSelected: widget.onLanguage,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'uz', child: Text('O‘zbek')),
              PopupMenuItem(value: 'tr', child: Text('Türkçe')),
              PopupMenuItem(value: 'ru', child: Text('Русский')),
              PopupMenuItem(value: 'en', child: Text('English')),
            ],
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Column(
              children: [
                if (section == 0) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: navy,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        ClipOval(
                          child: Image.asset(
                            'assets/puantor_logo.png',
                            width: 72,
                            height: 72,
                            semanticLabel: 'PUANTOR PRO',
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'PLUS QO‘YISH BIZDAN, ISHLASH SIZDAN!',
                            style: TextStyle(
                              color: gold,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: selectDate,
                        icon: const Icon(Icons.calendar_today),
                        label: Text(dayKey(date)),
                      ),
                      FilledButton.icon(
                        onPressed: worker,
                        icon: const Icon(Icons.person_add),
                        label: Text(
                          t(
                            'Ishchi qo‘shish',
                            'Çalışan ekle',
                            'Добавить сотрудника',
                            'Add worker',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    initialValue: search,
                    onChanged: (value) {
                      search = value;
                      page = 0;
                      refresh();
                    },
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      labelText: t(
                        'Ism bo‘yicha qidirish',
                        'Ada göre ara',
                        'Поиск по имени',
                        'Search by name',
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(child: workersList()),
                ] else if (section == 1)
                  Expanded(child: organization())
                else if (section == 2)
                  Expanded(
                    child: Timesheet(store: store, initialDate: date, tr: t),
                  )
                else
                  Expanded(
                    child: Dashboard(store: store, date: date, tr: t),
                  ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: section,
        onDestinationSelected: (value) => setState(() => section = value),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.groups),
            label: workersLabel,
          ),
          NavigationDestination(
            icon: const Icon(Icons.account_tree),
            label: structureLabel,
          ),
          NavigationDestination(
            icon: const Icon(Icons.table_chart_outlined),
            label: t(
              'Yig‘ma tabel',
              'Toplu puantaj',
              'Общий табель',
              'Timesheet',
            ),
          ),
          NavigationDestination(
            icon: const Icon(Icons.dashboard_outlined),
            label: t('Boshqaruv', 'Panel', 'Сводка', 'Dashboard'),
          ),
        ],
      ),
    );
  }

  Widget workersList() => FutureBuilder(
    future: workerRows,
    builder: (context, snapshot) {
      if (snapshot.hasError) return loadError();
      if (snapshot.connectionState != ConnectionState.done ||
          !snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final rows = snapshot.data!;
      if (rows.isEmpty) {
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
          Expanded(
            child: ListView.builder(
              key: ValueKey((page, search)),
              itemCount: rows.length.clamp(0, Store.pageSize),
              itemBuilder: (context, index) {
                final row = rows[index];
                final recorded = AttendanceStatus.read(row['status']);
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(row['name'] as String),
                          subtitle: Text(
                            "${row['company']} / ${row['site']} / ${row['crew']}",
                          ),
                          onTap: () => worker(row),
                          trailing: const Icon(Icons.edit_outlined),
                        ),
                        Wrap(
                          spacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            ChoiceChip(
                              label: Text(
                                t(
                                  '+ Bor',
                                  '+ Var',
                                  '+ Присутствует',
                                  '+ Present',
                                ),
                              ),
                              selectedColor: const Color(0xffb9e5cc),
                              selected: recorded == AttendanceStatus.present,
                              onSelected: (value) => change(
                                () => store.mark(
                                  row['id'] as int,
                                  date,
                                  value ? AttendanceStatus.present : null,
                                ),
                              ),
                            ),
                            ChoiceChip(
                              label: Text(
                                t(
                                  '− Yo‘q',
                                  '− Yok',
                                  '− Отсутствует',
                                  '− Absent',
                                ),
                              ),
                              selected: recorded == AttendanceStatus.absent,
                              onSelected: (value) => change(
                                () => store.mark(
                                  row['id'] as int,
                                  date,
                                  value ? AttendanceStatus.absent : null,
                                ),
                              ),
                            ),
                            PopupMenuButton<AttendanceStatus>(
                              tooltip: t(
                                'Yo‘qlama holati',
                                'Puantaj durumu',
                                'Статус посещения',
                                'Attendance status',
                              ),
                              initialValue: recorded,
                              onSelected: (status) => change(
                                () => store.mark(
                                  row['id'] as int,
                                  date,
                                  status == recorded ? null : status,
                                ),
                              ),
                              itemBuilder: (_) => [
                                for (final status
                                    in AttendanceStatus.values.skip(2))
                                  PopupMenuItem(
                                    value: status,
                                    child: Text(
                                      '${status.symbol}  ${t(status.uz, status.tr, status.ru, status.en)}',
                                    ),
                                  ),
                              ],
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                child: Text(
                                  recorded != null &&
                                          AttendanceStatus.values
                                              .skip(2)
                                              .contains(recorded)
                                      ? '${recorded.symbol}  ${t(recorded.uz, recorded.tr, recorded.ru, recorded.en)}'
                                      : t(
                                          'Boshqa holat',
                                          'Diğer durum',
                                          'Другой статус',
                                          'Other status',
                                        ),
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: t(
                                'Ishchi QR kodi',
                                'Çalışan QR kodu',
                                'QR-код сотрудника',
                                'Worker QR code',
                              ),
                              icon: const Icon(Icons.qr_code),
                              onPressed: () => showDialog<void>(
                                context: context,
                                builder: (_) => WorkerQrDialog(
                                  store: store,
                                  worker: row,
                                  tr: t,
                                ),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () => monthly(row),
                              icon: const Icon(Icons.table_chart_outlined),
                              label: Text(
                                t(
                                  'Oylik tabel',
                                  'Aylık puantaj',
                                  'Табель',
                                  'Monthly timesheet',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: page == 0
                    ? null
                    : () {
                        page--;
                        refresh();
                      },
                tooltip: t(
                  'Oldingi sahifa',
                  'Önceki sayfa',
                  'Предыдущая страница',
                  'Previous page',
                ),
                icon: const Icon(Icons.chevron_left),
              ),
              Text('${page + 1}'),
              IconButton(
                onPressed: rows.length <= Store.pageSize
                    ? null
                    : () {
                        page++;
                        refresh();
                      },
                tooltip: t(
                  'Keyingi sahifa',
                  'Sonraki sayfa',
                  'Следующая страница',
                  'Next page',
                ),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ],
      );
    },
  );

  Widget loadError() => Center(
    child: OutlinedButton.icon(
      onPressed: refresh,
      icon: const Icon(Icons.refresh),
      label: Text(
        t(
          'Yuklanmadi. Qayta urinish',
          'Yüklenemedi. Tekrar dene',
          'Ошибка загрузки. Повторить',
          'Loading failed. Retry',
        ),
      ),
    ),
  );

  Widget organization() => FutureBuilder(
    future: unitRows,
    builder: (context, snapshot) {
      if (snapshot.hasError) return loadError();
      if (snapshot.connectionState != ConnectionState.done ||
          !snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final groups = snapshot.data!;
      return ListView(
        children: [
          for (final unit in Unit.values)
            Card(
              child: Column(
                children: [
                  ListTile(
                    title: Text(unitLabel(unit)),
                    trailing: IconButton(
                      tooltip: t('Qo‘shish', 'Ekle', 'Добавить', 'Add'),
                      onPressed:
                          unit.index > 0 && groups[unit.index - 1].isEmpty
                          ? null
                          : () => addUnit(
                              unit,
                              unit.index == 0 ? [] : groups[unit.index - 1],
                            ),
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ),
                  for (final row in groups[unit.index])
                    ListTile(
                      dense: true,
                      title: Text(row['name'] as String),
                      subtitle: unit.index == 0
                          ? null
                          : Text(
                              groups[unit.index - 1].firstWhere(
                                    (parent) =>
                                        parent['id'] == row[unit.parentColumn],
                                    orElse: () => {'name': ''},
                                  )['name']
                                  as String,
                            ),
                    ),
                ],
              ),
            ),
        ],
      );
    },
  );
}

class FormResult {
  const FormResult(this.name, this.choice, this.phone, this.position);
  final String name;
  final int? choice;
  final String phone;
  final String position;
}

class EntryDialog extends StatefulWidget {
  const EntryDialog({
    super.key,
    required this.title,
    required this.nameLabel,
    required this.save,
    required this.cancel,
    required this.choices,
    this.choiceLabel,
    this.phoneLabel,
    this.positionLabel,
    this.row,
  });
  final String title, nameLabel, save, cancel;
  final String? choiceLabel, phoneLabel, positionLabel;
  final List<RowData> choices;
  final RowData? row;

  @override
  State<EntryDialog> createState() => _EntryDialogState();
}

class _EntryDialogState extends State<EntryDialog> {
  late final name = TextEditingController(text: widget.row?['name'] as String?);
  late final phone = TextEditingController(
    text: widget.row?['phone'] as String?,
  );
  late final position = TextEditingController(
    text: widget.row?['position'] as String?,
  );
  late int? choice = widget.row?['crew_id'] as int?;

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    position.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: name,
            maxLength: 120,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: widget.nameLabel),
          ),
          if (widget.choiceLabel case final label?)
            DropdownButtonFormField<int>(
              value: choice,
              isExpanded: true,
              decoration: InputDecoration(labelText: label),
              items: [
                for (final row in widget.choices)
                  DropdownMenuItem(
                    value: row['id'] as int,
                    child: Text(
                      row['name'] as String,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) => setState(() => choice = value),
            ),
          if (widget.phoneLabel case final label?)
            TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              maxLength: 40,
              decoration: InputDecoration(labelText: label),
            ),
          if (widget.positionLabel case final label?)
            TextField(
              controller: position,
              maxLength: 100,
              decoration: InputDecoration(labelText: label),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(widget.cancel),
      ),
      FilledButton(
        onPressed:
            name.text.trim().isEmpty ||
                (widget.choiceLabel != null && choice == null)
            ? null
            : () => Navigator.pop(
                context,
                FormResult(name.text, choice, phone.text, position.text),
              ),
        child: Text(widget.save),
      ),
    ],
  );
}

class MonthlyDialog extends StatefulWidget {
  const MonthlyDialog({
    super.key,
    required this.store,
    required this.worker,
    required this.initialDate,
    required this.tr,
  });
  final Store store;
  final RowData worker;
  final DateTime initialDate;
  final Translate tr;

  @override
  State<MonthlyDialog> createState() => _MonthlyDialogState();
}

class _MonthlyDialogState extends State<MonthlyDialog> {
  late DateTime month = DateTime(
    widget.initialDate.year,
    widget.initialDate.month,
  );
  late Future<List<RowData>> rows = widget.store.monthly(
    widget.worker['id'] as int,
    month,
  );
  Translate get t => widget.tr;

  void move(int offset) => setState(() {
    month = DateTime(month.year, month.month + offset);
    rows = widget.store.monthly(widget.worker['id'] as int, month);
  });

  @override
  Widget build(BuildContext context) {
    final previous = t(
      'Oldingi oy',
      'Önceki ay',
      'Предыдущий месяц',
      'Previous month',
    );
    final next = t('Keyingi oy', 'Sonraki ay', 'Следующий месяц', 'Next month');
    return AlertDialog(
      title: Text(widget.worker['name'] as String),
      content: SizedBox(
        width: 440,
        height: 420,
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  onPressed: month.year == 2000 && month.month == 1
                      ? null
                      : () => move(-1),
                  tooltip: previous,
                  icon: const Icon(Icons.chevron_left),
                ),
                Text(MaterialLocalizations.of(context).formatMonthYear(month)),
                IconButton(
                  onPressed: month.year == 2100 && month.month == 12
                      ? null
                      : () => move(1),
                  tooltip: next,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            Expanded(
              child: FutureBuilder(
                future: rows,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(
                      child: Text(
                        t(
                          'Tabel yuklanmadi',
                          'Puantaj yüklenemedi',
                          'Табель не загружен',
                          'Timesheet could not load',
                        ),
                      ),
                    );
                  }
                  if (snapshot.connectionState != ConnectionState.done ||
                      !snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final marks = {
                    for (final row in snapshot.data!)
                      row['day']: AttendanceStatus.read(row['status'])!,
                  };
                  final days = DateTime(month.year, month.month + 1, 0).day;
                  return Column(
                    children: [
                      Text(
                        [
                          for (final status in AttendanceStatus.values)
                            if (status.index < 2 || marks.containsValue(status))
                              '${status.symbol} ${marks.values.where((value) => value == status).length}',
                          '· ${days - marks.length}',
                        ].join('   '),
                      ),
                      Expanded(
                        child: ListView.builder(
                          itemCount: days,
                          itemBuilder: (context, index) {
                            final key = dayKey(
                              DateTime(month.year, month.month, index + 1),
                            );
                            final status = marks[key];
                            return ListTile(
                              dense: true,
                              title: Text(key),
                              trailing: Text(status?.symbol ?? '·'),
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => PayrollDialog(
              store: widget.store,
              worker: widget.worker,
              month: month,
              tr: t,
            ),
          ),
          child: Text(t('Ish haqi', 'Ücret', 'Зарплата', 'Payroll')),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t('Yopish', 'Kapat', 'Закрыть', 'Close')),
        ),
      ],
    );
  }
}
