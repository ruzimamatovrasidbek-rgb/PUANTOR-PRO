import 'package:puantor_pro/attendance_status.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puantor_pro/store.dart';
import 'package:puantor_pro/payroll.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  late Store store;
  late int crew;
  final day = DateTime(2025, 12, 31);

  setUp(() async {
    store = await Store.open(databaseFactoryFfi, inMemoryDatabasePath);
    await store.addUnit(Unit.company, 'Firma', null);
    final company = (await store.units(Unit.company)).single['id'] as int;
    await store.addUnit(Unit.site, 'Obyekt', company);
    final site = (await store.units(Unit.site)).single['id'] as int;
    await store.addUnit(Unit.crew, 'Brigada', site);
    crew = (await store.units(Unit.crew)).single['id'] as int;
  });

  tearDown(() => store.db.close());

  test(
    'Kartochka, yo‘qlamani yangilash, oyni ajratish va belgini o‘chirish',
    () async {
      await store.saveWorker(
        crew: crew,
        name: 'Ali',
        phone: '123',
        position: 'Usta',
      );
      final worker = (await store.workers('al', 0, day)).single;
      final id = worker['id'] as int;
      expect(worker['company'], 'Firma');
      expect(worker['status'], isNull);
      await store.saveWorker(
        id: id,
        crew: crew,
        name: 'Alisher',
        phone: '456',
        position: 'Usta',
      );
      await store.mark(id, day, AttendanceStatus.present);
      expect(
        (await store.workers('Alish', 0, day)).single['status'],
        'present',
      );
      await store.mark(id, day, AttendanceStatus.absent);
      await store.mark(id, DateTime(2026, 1, 1), AttendanceStatus.present);
      expect((await store.monthly(id, day)).single['status'], 'absent');
      await store.mark(id, day, null);
      expect(await store.monthly(id, day), isEmpty);
      expect(
        (await store.monthly(id, DateTime(2026, 1))).single['status'],
        'present',
      );
    },
  );

  test(
    '10 001 ishchi sahifalanadi va qidiruv maxsus belgilarni ajratadi',
    () async {
      final batch = store.db.batch();
      for (var index = 0; index < 10001; index++) {
        batch.insert('workers', {
          'name': 'Ishchi ${index.toString().padLeft(5, '0')}',
          'crew_id': crew,
          'phone': '',
          'position': '',
        });
      }
      await batch.commit(noResult: true);
      final first = await store.workers('', 0, day);
      final second = await store.workers('', 1, day);
      expect(first.length, Store.pageSize + 1);
      expect(first.last['id'], second.first['id']);
      expect(
        (await store.workers('', 200, day)).single['name'],
        'Ishchi 10000',
      );
      expect(
        (await store.workers('Ishchi 10000', 0, day)).single['name'],
        'Ishchi 10000',
      );
      expect(await store.workers('%', 0, day), isEmpty);
      expect(await store.workers('_', 0, day), isEmpty);
      final report = await store.timesheet(day, 200, (
        company: null,
        site: null,
        crew: null,
      ));
      expect(report.single.name, 'Ishchi 10000');
      final exported = await store.exportTimesheet(day, (
        company: null,
        site: null,
        crew: null,
      ));
      expect(exported.length, 10001);
      expect(exported.last.name, 'Ishchi 10000');
    },
  );

  test('Yig‘ma tabel oy, firma, obyekt, brigada va sahifa bo‘yicha', () async {
    await store.addUnit(Unit.company, 'Boshqa firma', null);
    final company = (await store.units(Unit.company)).first['id'] as int;
    await store.addUnit(Unit.site, 'Boshqa obyekt', company);
    final site =
        (await store.units(Unit.site, parent: company)).single['id'] as int;
    await store.addUnit(Unit.crew, 'Boshqa brigada', site);
    final otherCrew =
        (await store.units(Unit.crew, parent: site)).single['id'] as int;
    await store.saveWorker(crew: crew, name: 'Ali', phone: '', position: '');
    await store.saveWorker(
      crew: otherCrew,
      name: 'Vali',
      phone: '',
      position: '',
    );

    final february = DateTime(2024, 2);
    final ali = (await store.workers('Ali', 0, february)).single['id'] as int;
    await store.mark(ali, DateTime(2024, 1, 31), AttendanceStatus.present);
    await store.mark(ali, february, AttendanceStatus.absent);
    await store.mark(ali, DateTime(2024, 2, 29), AttendanceStatus.present);
    await store.mark(ali, DateTime(2024, 3, 1), AttendanceStatus.absent);

    final all = await store.timesheet(february, 0, (
      company: null,
      site: null,
      crew: null,
    ));
    expect(all.map((row) => row.name), ['Ali', 'Vali']);
    expect(all.first.marks, {
      1: AttendanceStatus.absent,
      29: AttendanceStatus.present,
    });
    expect(all.last.marks, isEmpty);
    for (final filter in <TimesheetFilter>[
      (company: company, site: null, crew: null),
      (company: company, site: site, crew: null),
      (company: company, site: site, crew: otherCrew),
    ]) {
      expect((await store.timesheet(february, 0, filter)).single.name, 'Vali');
    }
    expect(
      await store.timesheet(february, 1, (
        company: null,
        site: null,
        crew: null,
      )),
      isEmpty,
    );
  });
  test('Boshqaruv faqat tanlangan kunning holatlarini hisoblaydi', () async {
    await store.saveWorker(
      crew: crew,
      name: 'Sinov 1',
      phone: '',
      position: '',
    );
    await store.saveWorker(
      crew: crew,
      name: 'Sinov 2',
      phone: '',
      position: '',
    );
    await store.mark(1, day, AttendanceStatus.halfDay);
    await store.mark(2, DateTime(2026, 1, 1), AttendanceStatus.present);
    final summary = await store.dashboard(day);
    expect(summary.workers, 2);
    expect(summary.companies, 1);
    expect(summary.sites, 1);
    expect(summary.crews, 1);
    expect(summary.marks, {AttendanceStatus.halfDay: 1});
  });
  test(
    'QR token shaxsiy ma’lumot bermaydi va yangilanganda eskisi bekor bo‘ladi',
    () async {
      await store.saveWorker(
        crew: crew,
        name: 'Sinov ishchi',
        phone: '',
        position: '',
      );
      final first = await store.workerQr(1);
      expect(first, matches(r'^puantor:[0-9a-f]{48}$'));
      expect(await store.workerQr(1), first);
      expect((await store.findWorkerQr(first))?['name'], 'Sinov ishchi');
      final second = await store.workerQr(1, rotate: true);
      expect(second, isNot(first));
      expect(await store.findWorkerQr(first), isNull);
      expect((await store.findWorkerQr(second))?['id'], 1);
    },
  );
  test('Ish haqi loyihasi ishchi va oy bo‘yicha alohida saqlanadi', () async {
    await store.saveWorker(crew: crew, name: 'Xodim', phone: '', position: '');
    const draft = PayrollDraft(
      currency: 'TRY',
      rate: 1200,
      additions: 30,
      advances: 50,
      deductions: 40,
    );
    await store.savePayrollDraft(1, day, draft);
    final loaded = await store.payrollDraft(1, DateTime(day.year, day.month));
    expect(loaded?.currency, 'TRY');
    expect(loaded?.rate, 1200);
    expect(loaded?.additions, 30);
    expect(loaded?.advances, 50);
    expect(loaded?.deductions, 40);
    expect(await store.payrollDraft(1, DateTime(2026, 1)), isNull);
  });
}
