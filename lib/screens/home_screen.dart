import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/expense_storage_service.dart';
import '../widgets/fintech_ui.dart';
import 'expenses_tab.dart';
import 'rewards_tab.dart';
import 'settings_page.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.storageService,
    required this.themeMode,
    required this.onThemeModeChanged,
    this.initialDate,
  });

  final ExpenseStorageService storageService;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final DateTime? initialDate;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  int _settingsVersion = 0;

  void _openSettings() {
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.lightImpact();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsPage(
          storageService: widget.storageService,
          themeMode: widget.themeMode,
          onThemeModeChanged: widget.onThemeModeChanged,
          initialDate: widget.initialDate,
          onChanged: () {
            setState(() => _settingsVersion += 1);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activePage = _selectedIndex == 0
        ? ExpensesTab(
            key: const ValueKey('expenses_tab'),
            storageService: widget.storageService,
            initialDate: widget.initialDate,
            settingsVersion: _settingsVersion,
          )
        : RewardsTab(
            key: const ValueKey('rewards_tab'),
            storageService: widget.storageService,
            settingsVersion: _settingsVersion,
          );

    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: Theme.of(context)
                      .colorScheme
                      .outlineVariant
                      .withValues(alpha: 0.7),
                  width: 0.8,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.asset(
                'assets/icon/app_icon.png',
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: Theme.of(context).colorScheme.primary,
                  child: Icon(
                    Icons.account_balance_wallet_rounded,
                    size: 16,
                    color: Theme.of(context).colorScheme.onPrimary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Ortoni Wallet',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
            ),
          ],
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
      body: AnimatedSwitcher(
        duration: AppTokens.medium,
        switchInCurve: AppTokens.curve,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          final offset = Tween<Offset>(
            begin: const Offset(0.0, 0.02),
            end: Offset.zero,
          ).animate(animation);
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(position: offset, child: child),
          );
        },
        child: activePage,
      ),
      bottomNavigationBar: FloatingPillNavBar(
        selectedIndex: _selectedIndex,
        onSelected: (index) {
          if (index == _selectedIndex) return;
          FocusManager.instance.primaryFocus?.unfocus();
          HapticFeedback.selectionClick();
          setState(() => _selectedIndex = index);
        },
      ),
    );
  }
}
