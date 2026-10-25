import 'package:local_auth/local_auth.dart';

/// Fingerprint / face / device PIN prompt used for app and profile locks.
class AuthService {
  final _auth = LocalAuthentication();

  Future<bool> get isSupported async {
    try {
      return await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(localizedReason: reason, persistAcrossBackgrounding: true);
    } catch (_) {
      return false;
    }
  }
}
