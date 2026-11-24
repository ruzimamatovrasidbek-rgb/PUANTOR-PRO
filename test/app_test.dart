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

    await tester.tap(find.text('Yopish'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Til'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('Monthly timesheet'), findsOneWidget);
  });
}
