import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

/// Fingerprint / face / device PIN prompt used for app and profile locks.
class AuthService {
  final _auth = LocalAuthentication();
  static const _window = MethodChannel('docvault/window');

  /// Keeps document pages out of the app switcher while something is locked (MainActivity).
  Future<void> hidePreview(bool hide) async {
    try {
      await _window.invokeMethod<void>('hidePreview', hide);
    } on MissingPluginException {
      // Only Android has the channel.
    }
  }

  Future<bool> get isSupported async {
    try {
      return await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  /// True while our own prompt is up. The PIN screen hides the app; that must not count as "left the app".
  bool busy = false;

  Future<bool> authenticate(String reason) async {
    busy = true;
    try {
      return await _auth.authenticate(localizedReason: reason, persistAcrossBackgrounding: true);
    } catch (_) {
      return false;
    } finally {
      busy = false;
    }
  }
}
