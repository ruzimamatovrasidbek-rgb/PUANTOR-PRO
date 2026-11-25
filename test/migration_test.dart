import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:puantor_pro/attendance_status.dart';
import 'package:puantor_pro/payroll.dart';
import 'package:puantor_pro/store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test(
    'SQLite v1 yozuvlari migratsiyada, ish haqi qayta ochilganda saqlanadi',
    () async {
      sqfliteFfiInit();
      final directory = await Directory.systemTemp.createTemp('puantor-test-');
      addTearDown(() => directory.delete(recursive: true));
      final factory = databaseFactoryFfiNoIsolate;
      final original = await factory.openDatabase(
        path.join(directory.path, 'puantor.sqlite'),
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) async {
            await db.execute('CREATE TABLE workers (id INTEGER PRIMARY KEY)');
            await db.execute('''
          CREATE TABLE attendance (
            worker_id INTEGER NOT NULL REFERENCES workers(id),
            day TEXT NOT NULL,
            present INTEGER NOT NULL CHECK(present IN (0, 1)),
            PRIMARY KEY(worker_id, day)
          )
        ''');
            await db.execute('INSERT INTO workers VALUES (1)');
            await db.execute(
              "INSERT INTO attendance VALUES (1, '2024-02-01', 1), (1, '2024-02-02', 0)",
            );
          },
        ),
      );
      await original.close();

      var store = await Store.open(factory, directory.path);
      addTearDown(() async {
        if (store.db.isOpen) await store.db.close();
      });
      final month = DateTime(2024, 2);
      expect((await store.monthly(1, month)).map((row) => row['status']), [
        'present',
        'absent',
      ]);
      await store.mark(1, DateTime(2024, 2, 29), AttendanceStatus.halfDay);
      await store.mark(1, DateTime(2024, 2, 29), AttendanceStatus.sick);
      expect((await store.monthly(1, month)).map((row) => row['status']), [
        'present',
        'absent',
        'sick',
      ]);
      expect(await store.db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      await store.savePayrollDraft(
        1,
        month,
        const PayrollDraft(
          currency: 'USD',
          rate: 10001,
          additions: 250,
          advances: 550,
          deductions: 125,
        ),
      );
      await store.db.close();
      store = await Store.open(factory, directory.path);

      final draft = (await store.payrollDraft(1, month))!;
      final monthly = await store.monthly(1, month);
      expect(draft.currency, 'USD');
      expect(
        draft.balance(
          monthly.map((row) => AttendanceStatus.read(row['status'])!),
        ),
        9576,
      );
      expect(monthly.length, 3);
    },
  );
}
