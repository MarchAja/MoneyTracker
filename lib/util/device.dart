import 'package:flutter/services.dart';

// Same native channel as notification capture. Without it (tests) every
// preference reads as unset.
const _channel = MethodChannel('money_tracker/capture');

Future<String?> getPref(String key) async {
  try {
    return await _channel.invokeMethod<String>('getPref', key);
  } on MissingPluginException {
    return null;
  }
}

Future<void> setPref(String key, String? value) =>
    _channel.invokeMethod('setPref', {'key': key, 'value': value});

/// Hides the screen from the recent apps list (and blocks screenshots).
Future<void> setSecureScreen(bool on) => _channel.invokeMethod('setSecure', on);

Future<void> openUrl(String url) => _channel.invokeMethod('openUrl', url);
