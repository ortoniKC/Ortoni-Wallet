import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'services/android_bridge_service.dart';
import 'services/biometric_auth_service.dart';
import 'services/expense_storage_service.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';
import 'widgets/app_lock_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storageService = ExpenseStorageService();
  final initialThemeMode = await storageService.loadThemeMode();
  runApp(
    OrtoniWalletApp(
      storageService: storageService,
      initialThemeMode: initialThemeMode,
    ),
  );
}

class OrtoniWalletApp extends StatefulWidget {
  const OrtoniWalletApp({
    super.key,
    required this.storageService,
    this.authService,
    this.notificationService,
    this.androidBridgeService,
    this.initialThemeMode = ThemeMode.system,
    this.initialDate,
    this.lockClock,
  });

  final ExpenseStorageService storageService;
  final BiometricAuthService? authService;
  final NotificationService? notificationService;
  final AndroidBridgeService? androidBridgeService;
  final ThemeMode initialThemeMode;
  final DateTime? initialDate;
  final DateTime Function()? lockClock;

  @override
  State<OrtoniWalletApp> createState() => _OrtoniWalletAppState();
}

class _OrtoniWalletAppState extends State<OrtoniWalletApp> {
  late ThemeMode _themeMode;
  late final BiometricAuthService _authService;

  @override
  void initState() {
    super.initState();
    _themeMode = widget.initialThemeMode;
    _authService = widget.authService ?? LocalBiometricAuthService();
  }

  Future<void> _updateThemeMode(ThemeMode mode) async {
    setState(() => _themeMode = mode);
    await widget.storageService.saveThemeMode(mode);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ortoni Wallet',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: _themeMode,
      home: AppLockGate(
        authService: _authService,
        clock: widget.lockClock,
        child: HomeScreen(
          storageService: widget.storageService,
          notificationService: widget.notificationService,
          androidBridgeService: widget.androidBridgeService,
          themeMode: _themeMode,
          onThemeModeChanged: _updateThemeMode,
          initialDate: widget.initialDate,
        ),
      ),
    );
  }
}
