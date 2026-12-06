import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

abstract final class RoundInterstitial {
  static const _channel = MethodChannel(
    'secret_word_society/round_interstitial',
  );

  static bool get enabled =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      appFlavor == 'internalAds';

  // The Android side returns immediately when it has no displayable ad.
  static Future<void> showIfReady() async {
    try {
      await _channel.invokeMethod<void>('showIfReady');
    } on PlatformException {
      // Play continues if the ad fails.
    } on MissingPluginException {
      // Play continues if the Android bridge is unavailable.
    }
  }
}
