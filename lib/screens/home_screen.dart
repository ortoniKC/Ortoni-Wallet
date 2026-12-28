import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/expense_storage_service.dart';
import '../services/notification_service.dart';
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
    this.initialDate,
  });

  final ExpenseStorageService storageService;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final NotificationService? notificationService;
  final DateTime? initialDate;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GlobalKey<ExpensesTabState> _expensesTabKey =
      GlobalKey<ExpensesTabState>();
  final GlobalKey<InsightsTabState> _insightsTabKey =
      GlobalKey<InsightsTabState>();
  int _selectedIndex = 0;
  int _settingsVersion = 0;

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
            initialDate: widget.initialDate,
            settingsVersion: _settingsVersion,
          ),
          InsightsTab(
            key: _insightsTabKey,
            storageService: widget.storageService,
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
