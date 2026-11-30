import 'package:flutter/services.dart';
import 'package:local_auth/error_codes.dart' as auth_error;
import 'package:local_auth/local_auth.dart';

/// Abstraction for biometric / device credential authentication.
abstract class BiometricAuthService {
  Future<bool> authenticate();
}

/// Default implementation backed by `local_auth`.
/// Supports fingerprint / biometrics with automatic device PIN / Pattern fallback.
class LocalBiometricAuthService implements BiometricAuthService {
  LocalBiometricAuthService({LocalAuthentication? localAuth})
      : _localAuth = localAuth ?? LocalAuthentication();

  final LocalAuthentication _localAuth;

  @override
  Future<bool> authenticate() async {
    try {
      final isSupported = await _localAuth.isDeviceSupported();
      if (!isSupported) {
        // Device has no lock screen / biometric hardware configured.
        return true;
      }

      return await _localAuth.authenticate(
        localizedReason:
            'Unlock Know Your Expense with fingerprint or device PIN',
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false,
        ),
      );
    } on PlatformException catch (e) {
      // Allow access if device has no screen lock / biometrics enrolled.
      if (e.code == auth_error.notAvailable ||
          e.code == auth_error.notEnrolled ||
          e.code == auth_error.passcodeNotSet) {
        return true;
      }
      return false;
    }
  }
}
