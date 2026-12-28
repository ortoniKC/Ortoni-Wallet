import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:local_auth/error_codes.dart' as auth_error;
import 'package:local_auth/local_auth.dart';

/// Abstraction for biometric / device credential authentication.
abstract class BiometricAuthService {
  Future<bool> authenticate();
}

/// Default implementation backed by `local_auth`.
/// Supports fingerprint / biometrics with automatic device PIN / Pattern fallback.
/// Automatically bypasses on Web (Chrome) where `local_auth` is unsupported.
class LocalBiometricAuthService implements BiometricAuthService {
  LocalBiometricAuthService({LocalAuthentication? localAuth})
      : _localAuth = localAuth ?? LocalAuthentication();

  final LocalAuthentication _localAuth;

  /// Human-readable reason for the most recent authentication failure, if any.
  String? lastErrorMessage;

  @override
  Future<bool> authenticate() async {
    lastErrorMessage = null;
    if (kIsWeb) {
      return true;
    }

    try {
      final isSupported = await _localAuth.isDeviceSupported();
      if (!isSupported) {
        // Device has no lock screen / biometric hardware configured.
        return true;
      }

      return await _localAuth.authenticate(
        localizedReason:
            'Unlock Ortoni Wallet with biometrics or device PIN',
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
      if (e.code == auth_error.lockedOut) {
        lastErrorMessage =
            'Too many failed attempts. Wait briefly or unlock using your device PIN.';
      } else if (e.code == auth_error.permanentlyLockedOut) {
        lastErrorMessage =
            'Biometrics are locked. Unlock your device with PIN/Pattern and try again.';
      }
      return false;
    } on MissingPluginException {
      return true;
    } on UnimplementedError {
      return true;
    }
  }
}
