import 'package:flutter/material.dart';

import 'attendance_status.dart';
import 'payroll.dart';
import 'store.dart';

class PayrollDialog extends StatefulWidget {
  const PayrollDialog({
    super.key,
    required this.store,
    required this.worker,
    required this.month,
    required this.tr,
  });

  final Store store;
  final RowData worker;
  final DateTime month;
  final String Function(String, String, String, String) tr;

  @override
  State<PayrollDialog> createState() => _PayrollDialogState();
}

class _PayrollDialogState extends State<PayrollDialog> {
  final rate = TextEditingController();
  final additions = TextEditingController(text: '0');
  final advances = TextEditingController(text: '0');
  final deductions = TextEditingController(text: '0');
  late final Future<List<AttendanceStatus>> marks = load();
  String currency = 'UZS';
  bool saving = false;
  String Function(String, String, String, String) get t => widget.tr;
  int get id => widget.worker['id'] as int;

  Future<List<AttendanceStatus>> load() async {
    final attendance = await widget.store.monthly(id, widget.month);
    final saved = await widget.store.payrollDraft(id, widget.month);
    if (mounted && saved != null) {
      currency = saved.currency;
      rate.text = formatMoney(saved.rate);
      additions.text = formatMoney(saved.additions);
      advances.text = formatMoney(saved.advances);
      deductions.text = formatMoney(saved.deductions);
    }
    return [
      for (final row in attendance) AttendanceStatus.read(row['status'])!,
    ];
  }

  @override
  void dispose() {
    rate.dispose();
    additions.dispose();
    advances.dispose();
    deductions.dispose();
    super.dispose();
  }

  Future<void> save(PayrollDraft draft) async {
    setState(() => saving = true);
    try {
      await widget.store.savePayrollDraft(id, widget.month, draft);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            t('Saqlanmadi', 'Kaydedilemedi', 'Не сохранено', 'Could not save'),
          ),
        ),
      );
    }
  }

  PayrollDraft? get draft {
    final r = parseMoney(rate.text);
    final a = parseMoney(additions.text);
    final v = parseMoney(advances.text);
    final d = parseMoney(deductions.text);
    if (r == null || r <= 0 || a == null || v == null || d == null) return null;
    return PayrollDraft(
      currency: currency,
      rate: r,
      additions: a,
      advances: v,
      deductions: d,
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: marks,
    builder: (context, snapshot) {
      final current = draft;
      final attendance = snapshot.data;
      return AlertDialog(
        title: Text(
          t(
            'Ish haqi loyihasi',
            'Ücret taslağı',
            'Черновик зарплаты',
            'Payroll draft',
          ),
        ),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: snapshot.hasError
                ? Text(
                    t(
                      'Ma’lumotlar yuklanmadi',
                      'Veriler yüklenemedi',
                      'Данные не загрузились',
                      'Could not load data',
                    ),
                  )
                : attendance == null
                ? const LinearProgressIndicator()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${widget.worker['name']} · ${MaterialLocalizations.of(context).formatMonthYear(widget.month)}',
                      ),
                      const SizedBox(height: 8),
                      Text(
                        t(
                          '+ to‘liq kun, Y yarim kun. Boshqa holatlar uchun summani qo‘lda kiriting.',
                          '+ tam gün, Y yarım gün. Diğer durumların tutarını elle girin.',
                          '+ полный день, Y полдня. Для других статусов введите сумму вручную.',
                          '+ full day, Y half day. Enter amounts for other statuses manually.',
                        ),
                      ),
                      DropdownButtonFormField<String>(
                        value: currency,
                        decoration: InputDecoration(
                          labelText: t(
                            'Valyuta',
                            'Para birimi',
                            'Валюта',
                            'Currency',
                          ),
                        ),
                        items: [
                          for (final code in payrollCurrencies)
                            DropdownMenuItem(value: code, child: Text(code)),
                        ],
                        onChanged: saving
                            ? null
                            : (value) {
                                if (value == null || currency == value) return;
                                setState(() {
                                  currency = value;
                                  rate.clear();
                                  additions.text = '0';
                                  advances.text = '0';
                                  deductions.text = '0';
                                });
                              },
                      ),
                      amount(
                        rate,
                        t(
                          'Kunlik stavka',
                          'Günlük ücret',
                          'Дневная ставка',
                          'Daily rate',
                        ),
                        positive: true,
                      ),
                      amount(
                        additions,
                        t(
                          'Mesai va ustamalar',
                          'Mesai ve ek ödemeler',
                          'Доплаты и сверхурочные',
                          'Overtime and additions',
                        ),
                      ),
                      amount(
                        advances,
                        t('Avanslar', 'Avanslar', 'Авансы', 'Advances'),
                      ),
                      amount(
                        deductions,
                        t(
                          'Ushlanmalar',
                          'Kesintiler',
                          'Удержания',
                          'Deductions',
                        ),
                      ),
                      if (current != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          '${t('Asosiy ish haqi', 'Temel ücret', 'Основная зарплата', 'Base pay')}  ${formatMoney(current.basicPay(attendance))} $currency',
                        ),
                        Text(
                          '${t('To‘lov qoldig‘i', 'Ödeme bakiyesi', 'Остаток к выплате', 'Balance')}  ${formatMoney(current.balance(attendance))} $currency',
                        ),
                      ],
                    ],
                  ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: saving ? null : () => Navigator.pop(context),
            child: Text(t('Yopish', 'Kapat', 'Закрыть', 'Close')),
          ),
          FilledButton(
            onPressed: !saving && current != null && attendance != null
                ? () => save(current)
                : null,
            child: Text(t('Saqlash', 'Kaydet', 'Сохранить', 'Save')),
          ),
        ],
      );
    },
  );

  Widget amount(
    TextEditingController controller,
    String label, {
    bool positive = false,
  }) {
    final parsed = parseMoney(controller.text);
    return TextField(
      controller: controller,
      enabled: !saving,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        labelText: label,
        errorText:
            controller.text.isNotEmpty &&
                (parsed == null || (positive && parsed == 0))
            ? t(
                'Summani tekshiring',
                'Tutarı kontrol edin',
                'Проверьте сумму',
                'Check amount',
              )
            : null,
      ),
    );
  }
}
