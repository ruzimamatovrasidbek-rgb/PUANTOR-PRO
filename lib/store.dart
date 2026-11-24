import 'package:path/path.dart' as path;
import 'package:sqflite_common/sqlite_api.dart';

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
  TimesheetRow({required this.name});

  final String name;
  final marks = <int, bool>{};
}

class Store {
  Store._(this.db);
  final Database db;
  static const pageSize = 50;

  static Future<Store> open(DatabaseFactory factory, String directory) async {
    final databasePath = directory == inMemoryDatabasePath
        ? directory
        : path.join(directory, 'puantor.sqlite');
    return Store._(
      await factory.openDatabase(
        databasePath,
        options: OpenDatabaseOptions(
          version: 1,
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
            batch.execute(
              'CREATE TABLE attendance (worker_id INTEGER NOT NULL REFERENCES workers(id), day TEXT NOT NULL, present INTEGER NOT NULL CHECK(present IN (0, 1)), PRIMARY KEY(worker_id, day))',
            );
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

  Future<List<RowData>> workers(String search, int page, DateTime date) {
    final prefix = search
        .trim()
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
    return db.rawQuery(
      '''
      SELECT w.*, c.name AS crew, s.name AS site, f.name AS company, a.present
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
  ) async {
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
        LIMIT ? OFFSET ?
      )
      SELECT r.id, r.name, a.day, a.present
      FROM roster r LEFT JOIN attendance a
        ON a.worker_id = r.id AND a.day >= ? AND a.day < ?
      ORDER BY r.name COLLATE NOCASE, r.id, a.day
      ''',
      [
        if (filter.company case final company?) company,
        if (filter.site case final site?) site,
        if (filter.crew case final crew?) crew,
        pageSize + 1,
        page * pageSize,
        dayKey(DateTime(month.year, month.month)),
        dayKey(DateTime(month.year, month.month + 1)),
      ],
    );
    final roster = <int, TimesheetRow>{};
    for (final row in rows) {
      final worker = roster.putIfAbsent(
        row['id'] as int,
        () => TimesheetRow(name: row['name'] as String),
      );
      if (row['day'] case final String day) {
        worker.marks[int.parse(day.substring(8))] = row['present'] == 1;
      }
    }
    return roster.values.toList(growable: false);
  }

  Future<void> mark(int worker, DateTime day, bool? present) async {
    if (present == null) {
      await db.delete(
        'attendance',
        where: 'worker_id = ? AND day = ?',
        whereArgs: [worker, dayKey(day)],
      );
    } else {
      await db.insert('attendance', {
        'worker_id': worker,
        'day': dayKey(day),
        'present': present ? 1 : 0,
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
