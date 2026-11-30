import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'services/biometric_auth_service.dart';
import 'services/expense_storage_service.dart';
import 'theme/app_theme.dart';
import 'widgets/app_lock_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storageService = ExpenseStorageService();
  final initialThemeMode = await storageService.loadThemeMode();
  runApp(
    SaveOnExpenseApp(
      storageService: storageService,
      initialThemeMode: initialThemeMode,
    ),
  );
}

class SaveOnExpenseApp extends StatefulWidget {
  const SaveOnExpenseApp({
    super.key,
    required this.storageService,
    this.authService,
    this.initialThemeMode = ThemeMode.system,
    this.initialDate,
  });

  final ExpenseStorageService storageService;
  final BiometricAuthService? authService;
  final ThemeMode initialThemeMode;
  final DateTime? initialDate;

  @override
  State<SaveOnExpenseApp> createState() => _SaveOnExpenseAppState();
}

class _SaveOnExpenseAppState extends State<SaveOnExpenseApp> {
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
      title: 'Know Your Expense',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: _themeMode,
      home: AppLockGate(
        authService: _authService,
        child: HomeScreen(
          storageService: widget.storageService,
          themeMode: _themeMode,
          onThemeModeChanged: _updateThemeMode,
          initialDate: widget.initialDate,
        ),
      ),
    );
  }
}
