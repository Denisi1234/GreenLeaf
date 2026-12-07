import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../square_pos/checkout/square_barcode_sheet.dart';

/// Scans barcodes via Android ML Kit Code Scanner when available, falling back
/// cleanly to a USB/Bluetooth HID keyboard scanner & manual entry dialog.
class BarcodeScanService {
  BarcodeScanService({Future<String?> Function()? scanOverride})
    : _scanOverride = scanOverride;

  static const MethodChannel _channel = MethodChannel(
    'trackmauzo/barcode_scanner',
  );

  static BarcodeScanService instance = BarcodeScanService();

  final Future<String?> Function()? _scanOverride;

  static void setTestOverride(Future<String?> Function()? handler) {
    instance = BarcodeScanService(scanOverride: handler);
  }

  static void resetForTests() {
    instance = BarcodeScanService();
  }

  Future<String?> scan(BuildContext context) async {
    final override = _scanOverride;
    if (override != null) {
      final result = await override();
      final trimmed = result?.trim();
      return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    }

    try {
      final result = await _channel.invokeMethod<String>('scanBarcode');
      final trimmed = result?.trim();
      return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    } on MissingPluginException {
      if (!context.mounted) return null;
      return SquareBarcodeSheet.show(context);
    } on PlatformException catch (error) {
      if (error.code == 'scan_unavailable' && context.mounted) {
        return SquareBarcodeSheet.show(context);
      }
      return null;
    }
  }
}
