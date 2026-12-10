enum AttendanceStatus {
  present('+', 'Bor', 'Var', 'Присутствует', 'Present'),
  absent('−', 'Yo‘q', 'Yok', 'Отсутствует', 'Absent'),
  halfDay('Y', 'Yarim kun', 'Yarım gün', 'Полдня', 'Half day'),
  permitted('İ', 'Ruxsatli', 'İzinli', 'Разрешённое отсутствие', 'Excused'),
  sick('R', 'Kasallik', 'Raporlu', 'Больничный', 'Sick'),
  rest('T', 'Dam olish', 'Dinlenme', 'Выходной', 'Rest day'),
  leave(
    'Yİ',
    'Yillik ta’til',
    'Yıllık izin',
    'Ежегодный отпуск',
    'Annual leave',
  ),
  holiday('B', 'Bayram', 'Bayram', 'Праздник', 'Holiday'),
  late('G', 'Kechikdi', 'Geç kaldı', 'Опоздание', 'Late'),
  overtime('M', 'Mesai', 'Fazla mesai', 'Сверхурочные', 'Overtime');

  const AttendanceStatus(this.symbol, this.uz, this.tr, this.ru, this.en);
  final String symbol, uz, tr, ru, en;

  static AttendanceStatus? read(Object? value) =>
      value == null ? null : values.byName(value as String);
}
