import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/biometric_auth_service.dart';
import 'fintech_ui.dart';

/// Always-on biometric lock gate protecting [child].
/// Locks on cold launch and when returning from background after [gracePeriod].
class AppLockGate extends StatefulWidget {
  const AppLockGate({
    super.key,
    required this.child,
    required this.authService,
    this.gracePeriod = const Duration(seconds: 30),
    this.clock,
  });

  final Widget child;
  final BiometricAuthService authService;
  final Duration gracePeriod;
  final DateTime Function()? clock;

  /// Whether the enclosing [AppLockGate] is currently locked.
  static bool isLockedOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_AppLockScope>()?.isLocked ??
      false;

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  bool _isLocked = true;
  bool _isAuthenticating = false;
  bool _authFailed = false;
  String? _authErrorMessage;
  int _unlockEpoch = 0;
  DateTime? _backgroundedAt;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _promptUnlock();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _backgroundedAt ??= _now();
    } else if (state == AppLifecycleState.resumed) {
      final bgAt = _backgroundedAt;
      _backgroundedAt = null;
      if (bgAt != null && _now().difference(bgAt) >= widget.gracePeriod) {
        if (!_isLocked) {
          setState(() {
            _isLocked = true;
            _authFailed = false;
            _authErrorMessage = null;
          });
        }
        _promptUnlock();
      }
    }
  }

  Future<void> _promptUnlock() async {
    if (_isAuthenticating || !_isLocked) return;
    setState(() {
      _isAuthenticating = true;
      _authFailed = false;
      _authErrorMessage = null;
    });

    var ok = false;
    try {
      ok = await widget.authService.authenticate();
    } catch (_) {
      ok = false;
    } finally {
      if (mounted) {
        final service = widget.authService;
        final errorDetail = (!ok && service is LocalBiometricAuthService)
            ? service.lastErrorMessage
            : null;
        setState(() {
          _isAuthenticating = false;
          _isLocked = !ok;
          _authFailed = !ok;
          _authErrorMessage = errorDetail;
          if (ok) _unlockEpoch += 1;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return _AppLockScope(
      isLocked: _isLocked,
      child: AnimatedSwitcher(
        duration: AppTokens.medium,
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: _isLocked
            ? _LockScreen(
                key: const Key('app_lock_screen'),
                isAuthenticating: _isAuthenticating,
                authFailed: _authFailed,
                authErrorMessage: _authErrorMessage,
                onUnlockTap: () {
                  HapticFeedback.lightImpact();
                  _promptUnlock();
                },
              )
            : KeyedSubtree(
                key: ValueKey('unlocked_app_$_unlockEpoch'),
                child: widget.child,
              ),
      ),
    );
  }
}

class _AppLockScope extends InheritedWidget {
  const _AppLockScope({
    required this.isLocked,
    required super.child,
  });

  final bool isLocked;

  @override
  bool updateShouldNotify(covariant _AppLockScope oldWidget) =>
      isLocked != oldWidget.isLocked;
}

class _LockScreen extends StatelessWidget {
  const _LockScreen({
    super.key,
    required this.isAuthenticating,
    required this.authFailed,
    this.authErrorMessage,
    required this.onUnlockTap,
  });

  final bool isAuthenticating;
  final bool authFailed;
  final String? authErrorMessage;
  final VoidCallback onUnlockTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: colorScheme.outlineVariant.withValues(alpha: 0.7),
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Image.asset(
                      'assets/icon/app_icon.png',
                      key: const Key('lock_screen_app_icon'),
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        color: colorScheme.primary,
                        child: Icon(
                          Icons.account_balance_wallet_rounded,
                          size: 40,
                          color: colorScheme.onPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  const FintechPill(
                    label: 'PRIVATE VAULT',
                    icon: Icons.shield_outlined,
                    compact: true,
                    selected: true,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Ortoni Wallet',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    authFailed
                        ? (authErrorMessage ??
                            'Authentication cancelled or failed. Try again to unlock.')
                        : 'Protected on-device with biometrics or device PIN.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: authFailed
                          ? colorScheme.error
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: const Key('unlock_biometric_btn'),
                      onPressed: isAuthenticating ? null : onUnlockTap,
                      icon: isAuthenticating
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colorScheme.onPrimary,
                              ),
                            )
                          : const Icon(Icons.lock_open_rounded),
                      label: Text(
                        isAuthenticating
                            ? 'Verifying...'
                            : 'Unlock Ortoni Wallet',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
