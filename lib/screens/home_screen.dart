import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/android_bridge_service.dart';
import '../services/expense_storage_service.dart';
import '../services/notification_service.dart';
import '../widgets/app_lock_gate.dart';
import '../widgets/fintech_ui.dart';
import 'expenses_tab.dart';
import 'insights_tab.dart';
import 'rewards_tab.dart';
import 'settings_page.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.storageService,
    required this.themeMode,
    required this.onThemeModeChanged,
    this.notificationService,
    this.androidBridgeService,
    this.initialDate,
  });

  final ExpenseStorageService storageService;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final NotificationService? notificationService;
  final AndroidBridgeService? androidBridgeService;
  final DateTime? initialDate;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GlobalKey<ExpensesTabState> _expensesTabKey =
      GlobalKey<ExpensesTabState>();
  final GlobalKey<InsightsTabState> _insightsTabKey =
      GlobalKey<InsightsTabState>();
  StreamSubscription<String>? _launchActionSub;
  int _selectedIndex = 0;
  int _settingsVersion = 0;

  AndroidBridgeService get _bridge =>
      widget.androidBridgeService ?? MethodChannelAndroidBridgeService.instance;

  @override
  void initState() {
    super.initState();
    _initLaunchActions();
  }

  Future<void> _initLaunchActions() async {
    final initial = await _bridge.consumeInitialLaunchAction();
    if (mounted && initial != null && initial.isNotEmpty) {
      await _handleLaunchAction(initial, fromStream: false);
    }
    _launchActionSub = _bridge.launchActions.listen(
      (action) => _handleLaunchAction(action, fromStream: true),
    );
  }

  Future<void> _handleLaunchAction(
    String action, {
    required bool fromStream,
  }) async {
    if (!mounted) return;
    if (fromStream) {
      // Wait a frame so AppLockGate.didChangeAppLifecycleState(resumed) can
      // re-lock before any sensitive action executes.
      final frameCompleter = Completer<void>();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!frameCompleter.isCompleted) frameCompleter.complete();
      });
      WidgetsBinding.instance.ensureVisualUpdate();
      await frameCompleter.future;
      if (!mounted || AppLockGate.isLockedOf(context)) return;
      await _bridge.consumeInitialLaunchAction();
      if (!mounted || AppLockGate.isLockedOf(context)) return;
    }

    switch (action) {
      case 'toggle_privacy':
        final current = await widget.storageService.loadHideSummary();
        await widget.storageService.saveHideSummary(!current);
        if (!mounted) return;
        await _expensesTabKey.currentState?.reloadHideSummary();
        await _insightsTabKey.currentState?.reload();
        unawaited(
          syncWidgetFromStorage(
            widget.storageService,
            _bridge,
            now: widget.initialDate,
          ),
        );
      case 'expenses_pending':
        _expensesTabKey.currentState?.setPendingOnly(true);
        await _selectTab(0);
      case 'expenses':
        await _selectTab(0);
      case 'insights':
        await _selectTab(1);
      case 'rewards':
        await _selectTab(2);
    }
  }

  @override
  void dispose() {
    _launchActionSub?.cancel();
    super.dispose();
  }

  Future<void> _openSettings() async {
    FocusManager.instance.primaryFocus?.unfocus();
    await _expensesTabKey.currentState?.flushPendingSalarySave();
    if (!mounted) return;
    HapticFeedback.lightImpact();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsPage(
          storageService: widget.storageService,
          notificationService: widget.notificationService,
          androidBridgeService: widget.androidBridgeService,
          themeMode: widget.themeMode,
          onThemeModeChanged: widget.onThemeModeChanged,
          initialDate: _expensesTabKey.currentState?.selectedDate ??
              widget.initialDate,
          onChanged: () {
            setState(() => _settingsVersion += 1);
          },
        ),
      ),
    );
  }

  Future<void> _selectTab(int index) async {
    if (index == _selectedIndex) return;
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.selectionClick();
    if (index == 1) {
      await _expensesTabKey.currentState?.flushPendingSalarySave();
      await _insightsTabKey.currentState?.reload();
    } else if (index == 0) {
      await _expensesTabKey.currentState?.reloadHideSummary();
    }
    if (!mounted) return;
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        title: const Text(
          'Ortoni Wallet',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(0.8),
          child: Divider(
            height: 0.8,
            color: Theme.of(context)
                .colorScheme
                .outlineVariant
                .withValues(alpha: 0.55),
          ),
        ),
        actions: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: IconButton(
                  key: const Key('open_settings_btn'),
                  tooltip: 'Personalize App',
                  onPressed: _openSettings,
                  icon: const Icon(Icons.tune_rounded),
                ),
              ),
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          ExpensesTab(
            key: _expensesTabKey,
            storageService: widget.storageService,
            notificationService: widget.notificationService,
            androidBridgeService: widget.androidBridgeService,
            initialDate: widget.initialDate,
            settingsVersion: _settingsVersion,
          ),
          InsightsTab(
            key: _insightsTabKey,
            storageService: widget.storageService,
            androidBridgeService: widget.androidBridgeService,
            referenceDate: widget.initialDate,
            settingsVersion: _settingsVersion,
          ),
          RewardsTab(
            key: const ValueKey('rewards_tab'),
            storageService: widget.storageService,
            settingsVersion: _settingsVersion,
          ),
        ],
      ),
      bottomNavigationBar: FloatingPillNavBar(
        selectedIndex: _selectedIndex,
        onSelected: _selectTab,
      ),
    );
  }
}
