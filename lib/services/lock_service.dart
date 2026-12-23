import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

/// Fingerprint / face / device PIN unlock.
class LockService {
  final _auth = LocalAuthentication();

  /// True if the phone has a screen lock or biometrics set up.
  Future<bool> isAvailable() async {
    try {
      return await _auth.isDeviceSupported();
    } on PlatformException {
      return false;
    }
  }

  /// Shows the system unlock prompt. Falls back to the phone's PIN/pattern.
  Future<bool> authenticate({String reason = 'Unlock Content Workspace'}) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(stickyAuth: true, biometricOnly: false),
      );
    } on PlatformException {
      return false;
    }
  }
}
