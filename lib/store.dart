import 'dart:math';

import 'package:path/path.dart' as path;
import 'package:sqflite_common/sqlite_api.dart';

import 'attendance_status.dart';
import 'payroll.dart';

typedef RowData = Map<String, Object?>;

String dayKey(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

enum Unit {
  company('companies', null),
  site('sites', 'company_id'),
  crew('crews', 'site_id');

  const Unit(this.table, this.parentColumn);
  final String table;
  final String? parentColumn;
}

typedef TimesheetFilter = ({int? company, int? site, int? crew});

class TimesheetRow {
  TimesheetRow({required this.id, required this.name});

  final int id;

  final String name;
  final marks = <int, AttendanceStatus>{};
}

class Store {
  Store._(this.db);
  final Database db;
  static const pageSize = 50;

  static const _payrollSchema = """
    CREATE TABLE payroll_drafts (
      worker_id INTEGER NOT NULL REFERENCES workers(id),
      month TEXT NOT NULL,
      currency TEXT NOT NULL CHECK(currency IN ('UZS','TRY','USD','EUR','RUB')),
      rate INTEGER NOT NULL CHECK(rate > 0),
      additions INTEGER NOT NULL CHECK(additions >= 0),
      advances INTEGER NOT NULL CHECK(advances >= 0),
      deductions INTEGER NOT NULL CHECK(deductions >= 0),
      PRIMARY KEY(worker_id, month)
    )
    """;

  static const _qrSchema = """
    CREATE TABLE worker_qr (
      worker_id INTEGER PRIMARY KEY REFERENCES workers(id),
      token TEXT NOT NULL UNIQUE
    )
    """;

  static const _attendanceDayIndex =
      'CREATE INDEX attendance_day_status ON attendance(day, status)';

  static String _attendanceSchema(String table) =>
      """
    CREATE TABLE $table (
      worker_id INTEGER NOT NULL REFERENCES workers(id),
      day TEXT NOT NULL,
      status TEXT NOT NULL CHECK(status IN (${AttendanceStatus.values.map((status) => "'${status.name}'").join(', ')})),
      PRIMARY KEY(worker_id, day)
    )
    """;

  static Future<Store> open(DatabaseFactory factory, String directory) async {
    final databasePath = directory == inMemoryDatabasePath
        ? directory
        : path.join(directory, 'puantor.sqlite');
    return Store._(
      await factory.openDatabase(
        databasePath,
        options: OpenDatabaseOptions(
          version: 5,
          onUpgrade: (db, oldVersion, _) async {
            if (oldVersion == 1) {
              await db.execute(_attendanceSchema('attendance_v2'));
              await db.execute("""
                INSERT INTO attendance_v2 (worker_id, day, status)
                SELECT worker_id, day, CASE present WHEN 1 THEN 'present' ELSE 'absent' END
                FROM attendance
              """);
              await db.execute('DROP TABLE attendance');
              await db.execute(
                'ALTER TABLE attendance_v2 RENAME TO attendance',
              );
            }
            if (oldVersion < 3) await db.execute(_attendanceDayIndex);
            if (oldVersion < 4) await db.execute(_qrSchema);
            await db.execute(_payrollSchema);
          },
          onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
          onCreate: (db, _) async {
            final batch = db.batch();
            batch.execute(
              'CREATE TABLE companies (id INTEGER PRIMARY KEY, name TEXT NOT NULL COLLATE NOCASE UNIQUE)',
            );
            batch.execute(
              'CREATE TABLE sites (id INTEGER PRIMARY KEY, company_id INTEGER NOT NULL REFERENCES companies(id), name TEXT NOT NULL COLLATE NOCASE, UNIQUE(company_id, name))',
            );
            batch.execute(
              'CREATE TABLE crews (id INTEGER PRIMARY KEY, site_id INTEGER NOT NULL REFERENCES sites(id), name TEXT NOT NULL COLLATE NOCASE, UNIQUE(site_id, name))',
            );
            batch.execute(
              'CREATE TABLE workers (id INTEGER PRIMARY KEY, crew_id INTEGER NOT NULL REFERENCES crews(id), name TEXT NOT NULL COLLATE NOCASE, phone TEXT NOT NULL, position TEXT NOT NULL)',
            );
            batch.execute('CREATE INDEX workers_name ON workers(name, id)');
            batch.execute('CREATE INDEX workers_crew ON workers(crew_id)');
            batch.execute(_attendanceSchema('attendance'));
            batch.execute(_attendanceDayIndex);
            batch.execute(_qrSchema);
            batch.execute(_payrollSchema);
            await batch.commit(noResult: true);
          },
        ),
      ),
    );
  }

  Future<void> addUnit(Unit unit, String name, int? parent) async {
    await db.insert(unit.table, {
      'name': name.trim(),
      if (unit.parentColumn case final column?) column: parent,
    });
  }

  Future<List<RowData>> units(Unit unit, {int? parent}) => db.query(
    unit.table,
    where: parent == null ? null : '${unit.parentColumn} = ?',
    whereArgs: parent == null ? null : [parent],
    orderBy: 'name, id',
  );

  Future<
    ({
      int workers,
      int companies,
      int sites,
      int crews,
      Map<AttendanceStatus, int> marks,
    })
  >
  dashboard(DateTime day) => db.transaction((txn) async {
    final totals = (await txn.rawQuery("""
      SELECT (SELECT count(*) FROM workers) AS workers,
             (SELECT count(*) FROM companies) AS companies,
             (SELECT count(*) FROM sites) AS sites,
             (SELECT count(*) FROM crews) AS crews
      """)).single;
    final statuses = await txn.rawQuery(
      'SELECT status, count(*) AS total FROM attendance WHERE day = ? GROUP BY status',
      [dayKey(day)],
    );
    return (
      workers: totals['workers'] as int,
      companies: totals['companies'] as int,
      sites: totals['sites'] as int,
      crews: totals['crews'] as int,
      marks: {
        for (final row in statuses)
          AttendanceStatus.read(row['status'])!: row['total'] as int,
      },
    );
  });

  Future<List<RowData>> crewChoices() => db.rawQuery('''
    SELECT c.id, f.name || ' / ' || s.name || ' / ' || c.name AS name
    FROM crews c JOIN sites s ON c.site_id = s.id
    JOIN companies f ON s.company_id = f.id
    ORDER BY f.name, s.name, c.name, c.id
  ''');

  Future<void> saveWorker({
    int? id,
    required int crew,
    required String name,
    required String phone,
    required String position,
  }) async {
    final values = {
      'crew_id': crew,
      'name': name.trim(),
      'phone': phone.trim(),
      'position': position.trim(),
    };
    if (id == null) {
      await db.insert('workers', values);
    } else {
      await db.update('workers', values, where: 'id = ?', whereArgs: [id]);
    }
  }

  Future<PayrollDraft?> payrollDraft(int worker, DateTime month) async {
    final rows = await db.query(
      'payroll_drafts',
      where: 'worker_id = ? AND month = ?',
      whereArgs: [worker, dayKey(DateTime(month.year, month.month))],
    );
    final row = rows.singleOrNull;
    if (row == null) return null;
    return PayrollDraft(
      currency: row['currency'] as String,
      rate: row['rate'] as int,
      additions: row['additions'] as int,
      advances: row['advances'] as int,
      deductions: row['deductions'] as int,
    );
  }

  Future<void> savePayrollDraft(
    int worker,
    DateTime month,
    PayrollDraft draft,
  ) async {
    await db.insert('payroll_drafts', {
      'worker_id': worker,
      'month': dayKey(DateTime(month.year, month.month)),
      'currency': draft.currency,
      'rate': draft.rate,
      'additions': draft.additions,
      'advances': draft.advances,
      'deductions': draft.deductions,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String> workerQr(int worker, {bool rotate = false}) =>
      db.transaction((txn) async {
        final existing = await txn.query(
          'worker_qr',
          columns: ['token'],
          where: 'worker_id = ?',
          whereArgs: [worker],
        );
        if (!rotate && existing.isNotEmpty) {
          return existing.single['token'] as String;
        }

        final random = Random.secure();
        final identifier = List.generate(
          24,
          (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
        ).join();
        final token = 'puantor:$identifier';
        if (existing.isEmpty) {
          await txn.insert('worker_qr', {'worker_id': worker, 'token': token});
        } else {
          await txn.update(
            'worker_qr',
            {'token': token},
            where: 'worker_id = ?',
            whereArgs: [worker],
          );
        }
        return token;
      });

  Future<RowData?> findWorkerQr(String token) async {
    final matches = await db.rawQuery(
      """
      SELECT w.* FROM worker_qr q JOIN workers w ON w.id = q.worker_id
      WHERE q.token = ?
    """,
      [token],
    );
    return matches.singleOrNull;
  }

  Future<List<RowData>> workers(String search, int page, DateTime date) {
    final prefix = search
        .trim()
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
    return db.rawQuery(
      '''
      SELECT w.*, c.name AS crew, s.name AS site, f.name AS company, a.status
      FROM workers w JOIN crews c ON w.crew_id = c.id
      JOIN sites s ON c.site_id = s.id JOIN companies f ON s.company_id = f.id
      LEFT JOIN attendance a ON a.worker_id = w.id AND a.day = ?
      WHERE w.name LIKE ? ESCAPE '\\'
      ORDER BY w.name, w.id LIMIT ? OFFSET ?
    ''',
      [dayKey(date), '$prefix%', pageSize + 1, page * pageSize],
    );
  }

  Future<List<TimesheetRow>> timesheet(
    DateTime month,
    int page,
    TimesheetFilter filter,
  ) => _queryTimesheet(month, filter, page: page);

  Future<List<TimesheetRow>> exportTimesheet(
    DateTime month,
    TimesheetFilter filter,
  ) => _queryTimesheet(month, filter);

  Future<List<TimesheetRow>> _queryTimesheet(
    DateTime month,
    TimesheetFilter filter, {
    int? page,
  }) async {
    final filters = [
      if (filter.company != null) 's.company_id = ?',
      if (filter.site != null) 'c.site_id = ?',
      if (filter.crew != null) 'w.crew_id = ?',
    ];
    final rows = await db.rawQuery(
      '''
      WITH roster AS (
        SELECT w.id, w.name
        FROM workers w JOIN crews c ON c.id = w.crew_id
        JOIN sites s ON s.id = c.site_id
        ${filters.isEmpty ? '' : 'WHERE ${filters.join(' AND ')}'}
        ORDER BY w.name COLLATE NOCASE, w.id
        ${page == null ? '' : 'LIMIT ? OFFSET ?'}
      )
      SELECT r.id, r.name, a.day, a.status
      FROM roster r LEFT JOIN attendance a
        ON a.worker_id = r.id AND a.day >= ? AND a.day < ?
      ORDER BY r.name COLLATE NOCASE, r.id, a.day
      ''',
      [
        if (filter.company case final company?) company,
        if (filter.site case final site?) site,
        if (filter.crew case final crew?) crew,
        if (page != null) ...[pageSize + 1, page * pageSize],
        dayKey(DateTime(month.year, month.month)),
        dayKey(DateTime(month.year, month.month + 1)),
      ],
    );
    final roster = <int, TimesheetRow>{};
    for (final row in rows) {
      final worker = roster.putIfAbsent(
        row['id'] as int,
        () => TimesheetRow(id: row['id'] as int, name: row['name'] as String),
      );
      if (row['day'] case final String day) {
        worker.marks[int.parse(day.substring(8))] = AttendanceStatus.read(
          row['status'],
        )!;
      }
    }
    return roster.values.toList(growable: false);
  }

  Future<void> mark(int worker, DateTime day, AttendanceStatus? status) async {
    if (status == null) {
      await db.delete(
        'attendance',
        where: 'worker_id = ? AND day = ?',
        whereArgs: [worker, dayKey(day)],
      );
    } else {
      await db.insert('attendance', {
        'worker_id': worker,
        'day': dayKey(day),
        'status': status.name,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  Future<List<RowData>> monthly(int worker, DateTime month) => db.query(
    'attendance',
    where: 'worker_id = ? AND day >= ? AND day < ?',
    whereArgs: [
      worker,
      dayKey(DateTime(month.year, month.month)),
      dayKey(DateTime(month.year, month.month + 1)),
    ],
    orderBy: 'day',
  );
}
