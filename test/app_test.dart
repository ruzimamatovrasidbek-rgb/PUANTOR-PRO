import 'package:puantor_pro/attendance_status.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puantor_pro/main.dart';
import 'package:puantor_pro/store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  testWidgets('Ishchi kartochkasi, plus belgisi, oylik tabel va til', (
    tester,
  ) async {
    final store = await Store.open(
      databaseFactoryFfiNoIsolate,
      inMemoryDatabasePath,
    );
    addTearDown(store.db.close);
    await store.addUnit(Unit.company, 'Firma', null);
    await store.addUnit(Unit.site, 'Obyekt', 1);
    await store.addUnit(Unit.crew, 'Brigada', 1);

    await tester.pumpWidget(PuantorApp(store: store));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('PUANTOR PRO'), findsWidgets);
    expect(
      tester.widget<Image>(find.byType(Image)).image,
      const AssetImage('assets/puantor_logo.png'),
    );

    await tester.tap(find.text('Ishchi qo‘shish'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), 'Ali Valiyev');
    await tester.tap(find.text('Brigada'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Firma / Obyekt / Brigada').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saqlash'));
    await tester.pumpAndSettle();
    expect(find.text('Ali Valiyev'), findsOneWidget);

    await tester.tap(find.text('+ Bor'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '+ Bor'))
          .selected,
      isTrue,
    );
    await tester.tap(find.text('Oylik tabel'));
    await tester.pumpAndSettle();
    expect(find.textContaining('+ 1'), findsOneWidget);

    await tester.tap(find.text('Ish haqi'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Kunlik stavka'),
      '100,50',
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('100.50 UZS'), findsNWidgets(2));
    await tester.tap(find.text('Saqlash'));
    await tester.pumpAndSettle();
    expect(await store.payrollDraft(1, DateTime.now()), isNotNull);

    await tester.tap(find.text('Yopish'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Til'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('Monthly timesheet'), findsOneWidget);
  });

  testWidgets('Telefon ekranida yig‘ma tabel, filtr va mahkamlangan ism', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = await Store.open(
      databaseFactoryFfiNoIsolate,
      inMemoryDatabasePath,
    );
    addTearDown(store.db.close);
    await store.addUnit(Unit.company, 'Bir firma', null);
    await store.addUnit(Unit.company, 'Ikki firma', null);
    await store.addUnit(Unit.site, 'Birinchi obyekt', 1);
    await store.addUnit(Unit.site, 'Ikkinchi obyekt', 2);
    await store.addUnit(Unit.crew, 'Birinchi brigada', 1);
    await store.addUnit(Unit.crew, 'Ikkinchi brigada', 2);
    await store.saveWorker(
      crew: 1,
      name: 'Ali Valiyev',
      phone: '',
      position: '',
    );
    await store.saveWorker(
      crew: 2,
      name: 'Vali Aliyev',
      phone: '',
      position: '',
    );
    final now = DateTime.now();
    await store.mark(
      1,
      DateTime(now.year, now.month),
      AttendanceStatus.present,
    );

    await tester.pumpWidget(PuantorApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yig‘ma tabel'));
    await tester.pumpAndSettle();
    expect(find.text('+'), findsOneWidget);
    expect(find.text('Vali Aliyev'), findsOneWidget);

    final name = find.text('Ali Valiyev');
    final before = tester.getTopLeft(name);
    final horizontal = find.byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.right,
    );
    await tester.drag(horizontal, const Offset(-180, 0));
    await tester.pumpAndSettle();
    expect(
      tester.state<ScrollableState>(horizontal).position.pixels,
      greaterThan(0),
    );
    expect(tester.getTopLeft(name), before);

    await tester.tap(find.text('Filtrlar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<int>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ikki firma').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Qo‘llash'));
    await tester.pumpAndSettle();
    expect(name, findsNothing);
    expect(find.text('Vali Aliyev'), findsOneWidget);
  });
}
