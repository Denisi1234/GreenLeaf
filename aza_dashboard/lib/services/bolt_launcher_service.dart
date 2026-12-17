import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

enum BoltLaunchStatus {
  openedBoltApp,
  openedStoreOrWeb,
  copiedDetailsOnly,
}

class BoltLaunchResult {
  const BoltLaunchResult({
    required this.status,
    required this.summaryText,
  });

  final BoltLaunchStatus status;
  final String summaryText;
}

/// Launches the external Bolt mobile application (or Play Store / web fallback)
/// and copies structured pickup + drop-off details to the clipboard.
class BoltLauncherService {
  static final Uri _nativeBoltUri = Uri.parse('bolt://');
  static final Uri _boltWebUri = Uri.parse('https://bolt.eu/en-tz/');
  static final Uri _playStoreBoltUri =
      Uri.parse('https://play.google.com/store/apps/details?id=ee.mtakso.client');

  Future<BoltLaunchResult> openBoltForDelivery({
    required String shopName,
    required String shopAddress,
    required String dropoffAddress,
    String? orderId,
  }) async {
    final summary = <String>[
      if (orderId != null && orderId.isNotEmpty) 'Order: $orderId',
      'Pickup: $shopName ($shopAddress)',
      'Drop-off: $dropoffAddress',
    ].join('\n');

    await Clipboard.setData(ClipboardData(text: summary));

    try {
      if (await canLaunchUrl(_nativeBoltUri)) {
        final launched = await launchUrl(
          _nativeBoltUri,
          mode: LaunchMode.externalApplication,
        );
        if (launched) {
          return BoltLaunchResult(
            status: BoltLaunchStatus.openedBoltApp,
            summaryText: summary,
          );
        }
      }
    } catch (_) {}

    // Fallback to Google Play listing / Bolt Tanzania web page
    for (final uri in <Uri>[_playStoreBoltUri, _boltWebUri]) {
      try {
        final launched = await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
        if (launched) {
          return BoltLaunchResult(
            status: BoltLaunchStatus.openedStoreOrWeb,
            summaryText: summary,
          );
        }
      } catch (_) {}
    }

    return BoltLaunchResult(
      status: BoltLaunchStatus.copiedDetailsOnly,
      summaryText: summary,
    );
  }
}
