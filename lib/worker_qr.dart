import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'store.dart';

typedef QrTranslation = String Function(String, String, String, String);

class WorkerQrDialog extends StatefulWidget {
  const WorkerQrDialog({
    super.key,
    required this.store,
    required this.worker,
    required this.tr,
  });
  final Store store;
  final RowData worker;
  final QrTranslation tr;

  @override
  State<WorkerQrDialog> createState() => _WorkerQrDialogState();
}

class _WorkerQrDialogState extends State<WorkerQrDialog> {
  late Future<String> token = widget.store.workerQr(id);
  int get id => widget.worker['id'] as int;
  QrTranslation get t => widget.tr;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.worker['name'] as String),
    content: FutureBuilder(
      future: token,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const LinearProgressIndicator();
        }
        if (snapshot.hasError) {
          return TextButton(
            onPressed: () => setState(() => token = widget.store.workerQr(id)),
            child: Text(
              t('Qayta urinish', 'Tekrar dene', 'Повторить', 'Retry'),
            ),
          );
        }
        return SizedBox(
          width: 240,
          child: QrImageView(
            data: snapshot.data!,
            backgroundColor: Colors.white,
            size: 240,
          ),
        );
      },
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(t('Yopish', 'Kapat', 'Закрыть', 'Close')),
      ),
      FutureBuilder(
        future: token,
        builder: (context, snapshot) => TextButton(
          onPressed:
              snapshot.connectionState == ConnectionState.done &&
                  snapshot.hasData
              ? () => setState(
                  () => token = widget.store.workerQr(id, rotate: true),
                )
              : null,
          child: Text(
            t(
              'QR kodni yangilash',
              'QR kodunu yenile',
              'Обновить QR-код',
              'Regenerate QR code',
            ),
          ),
        ),
      ),
    ],
  );
}

class WorkerQrScanner extends StatefulWidget {
  const WorkerQrScanner({super.key, required this.tr});
  final QrTranslation tr;

  @override
  State<WorkerQrScanner> createState() => _WorkerQrScannerState();
}

class _WorkerQrScannerState extends State<WorkerQrScanner> {
  final controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  final workerCode = RegExp(r'^puantor:[0-9a-f]{48}$');
  bool accepted = false;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.tr(
          'QR kodni skanerlash',
          'QR kodu tara',
          'Сканировать QR-код',
          'Scan QR code',
        ),
      ),
    ),
    body: MobileScanner(
      controller: controller,
      errorBuilder: (context, error) => Center(
        child: Text(
          widget.tr(
            'Kamera ochilmadi. Kamera ruxsatini tekshiring.',
            'Kamera açılamadı. Kamera iznini kontrol edin.',
            'Камера недоступна. Проверьте разрешение.',
            'Could not open the camera. Check camera permission.',
          ),
        ),
      ),
      onDetect: (capture) {
        if (accepted) return;
        for (final barcode in capture.barcodes) {
          final code = barcode.rawValue;
          if (code != null && workerCode.hasMatch(code)) {
            accepted = true;
            Navigator.of(context).pop(code);
            return;
          }
        }
      },
    ),
  );
}
