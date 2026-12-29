import 'dart:async';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import '../models/credit_card_models.dart';
import '../models/expense_models.dart';
import '../models/reminder_models.dart';
import '../services/ai_card_prompt_service.dart';
import '../services/android_bridge_service.dart';
import '../services/expense_storage_service.dart';
import '../services/notification_service.dart';
import '../utils/backup_file_helper.dart';
import '../widgets/fintech_ui.dart';
import 'about_page.dart';

/// Full-screen Settings page with zero stacked popups:
/// 1. Expense Categories & Recurrence Rules
/// 2. My Credit Cards (Toggle / AI Prompt Import)
/// 3. Backup & Restore
/// 4. Reminders (opt-in local notifications)
/// 5. Appearance (Auto | Light | Dark) at the bottom
class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.storageService,
    required this.themeMode,
    required this.onThemeModeChanged,
    required this.onChanged,
    this.notificationService,
    this.androidBridgeService,
    this.initialDate,
  });

  final ExpenseStorageService storageService;
  final NotificationService? notificationService;
  final AndroidBridgeService? androidBridgeService;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final VoidCallback onChanged;
  final DateTime? initialDate;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late ThemeMode _themeMode;
  List<CategoryConfig> _template = [];
  List<CreditCardRuleConfig> _cards = [];
  ReminderSettings _reminders = const ReminderSettings();
  DateTime? _lastBackupAt;
  bool _loading = true;

  NotificationService get _notificationService =>
      widget.notificationService ?? LocalNotificationService.instance;

  AndroidBridgeService get _bridge =>
      widget.androidBridgeService ?? MethodChannelAndroidBridgeService.instance;

  void _syncRemindersInBackground() {
    unawaited(
      _notificationService.syncReminders(
        widget.storageService,
        referenceDate: widget.initialDate,
      ),
    );
  }

  void _syncWidgetInBackground() {
    unawaited(
      syncWidgetFromStorage(
        widget.storageService,
        _bridge,
        now: widget.initialDate,
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _themeMode = widget.themeMode;
    _loadAll();
  }

  Future<void> _loadAll() async {
    final template = await widget.storageService.loadExpenseTemplate();
    final cards = await widget.storageService.loadCreditCards();
    final reminders = await widget.storageService.loadReminderSettings();
    final lastBackupAt = await widget.storageService.loadLastBackupAt();
    if (!mounted) return;
    setState(() {
      _template = template;
      _cards = cards;
      _reminders = reminders;
      _lastBackupAt = lastBackupAt;
      _loading = false;
    });
  }

  Future<void> _saveReminders(
    ReminderSettings next, {
    bool requestPermission = false,
  }) async {
    if (requestPermission) {
      final granted = await _notificationService.requestPermission();
      if (!mounted) return;
      if (!granted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Notification permission denied. Enable it in Android Settings to use reminders.',
              ),
            ),
          );
        return;
      }
    }
    setState(() => _reminders = next);
    await widget.storageService.saveReminderSettings(next);
    _syncRemindersInBackground();
  }

  Future<void> _saveTemplate(
    List<CategoryConfig> next, {
    bool isAddition = false,
  }) async {
    setState(() => _template = next);
    await widget.storageService.saveExpenseTemplate(next);
    final refDate = widget.initialDate ?? DateTime.now();
    final syncedToCurrent =
        await widget.storageService.syncTemplateAdditionsToMonth(
      refDate.year,
      refDate.month,
      next,
    );
    widget.onChanged();
    _syncRemindersInBackground();
    _syncWidgetInBackground();
    final currentMonthSaved = await widget.storageService.hasSavedMonth(
      refDate.year,
      refDate.month,
    );
    if (!mounted || !currentMonthSaved || isAddition || syncedToCurrent) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'Changes apply to new months. Current saved month remains unchanged.',
          ),
        ),
      );
  }

  Future<void> _saveCards(List<CreditCardRuleConfig> next) async {
    setState(() => _cards = next);
    await widget.storageService.saveCreditCards(next);
    widget.onChanged();
  }

  Future<void> _openCategoryEditor({CategoryConfig? existing}) async {
    final saved = await Navigator.of(context).push<CategoryConfig>(
      MaterialPageRoute(
        builder: (_) => _CategoryEditorPage(existing: existing),
      ),
    );
    if (saved == null) return;

    final next = List<CategoryConfig>.from(_template);
    final idx = next.indexWhere((c) => c.id == saved.id);
    final isAddition = idx < 0;
    if (idx >= 0) {
      next[idx] = saved;
    } else {
      next.add(saved);
    }
    await _saveTemplate(next, isAddition: isAddition);
  }

  Future<void> _openAiCardImporter() async {
    final imported = await Navigator.of(context).push<CreditCardRuleConfig>(
      MaterialPageRoute(
        builder: (_) => const _AiCardImportPage(),
      ),
    );
    if (imported == null) return;

    final existingIds = _cards.map((c) => c.id).toSet();
    var uniqueId = imported.id.trim().isEmpty
        ? 'card_${DateTime.now().millisecondsSinceEpoch}'
        : imported.id.trim();
    if (existingIds.contains(uniqueId)) {
      var suffix = 2;
      while (existingIds.contains('${uniqueId}_$suffix')) {
        suffix += 1;
      }
      uniqueId = '${uniqueId}_$suffix';
    }

    final next = List<CreditCardRuleConfig>.from(_cards)
      ..add(imported.copyWith(id: uniqueId));
    await _saveCards(next);
  }

  Future<void> _confirmResetTemplate() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Categories?'),
        content: const Text(
          'This resets your category template to the default set for future months. Past saved months remain intact.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _saveTemplate(defaultExpenseTemplate());
  }

  void _deleteCategoryWithUndo(CategoryConfig cat) {
    final index = _template.indexWhere((c) => c.id == cat.id);
    if (index < 0) return;
    final previous = List<CategoryConfig>.from(_template);
    final next = _template.where((c) => c.id != cat.id).toList();
    setState(() => _template = next);
    widget.storageService.saveExpenseTemplate(next).then((_) {
      widget.onChanged();
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          duration: const Duration(seconds: 4),
          content: Text('Removed "${cat.label}" from future months.'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              if (!mounted) return;
              _saveTemplate(previous, isAddition: true);
            },
          ),
        ),
      );
  }

  void _removeCardWithUndo(CreditCardRuleConfig card) {
    final previous = List<CreditCardRuleConfig>.from(_cards);
    final next = _cards.where((c) => c.id != card.id).toList();
    _saveCards(next);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          duration: const Duration(seconds: 4),
          content: Text('Removed ${card.shortName}.'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              if (!mounted) return;
              _saveCards(previous);
            },
          ),
        ),
      );
  }

  Future<void> _openExportSheet() async {
    HapticFeedback.lightImpact();
    final backup = await widget.storageService.exportBackup();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ExportBackupSheet(
        backup: backup,
        storageService: widget.storageService,
        onBackupExported: (exportedAt) {
          if (mounted) {
            setState(() => _lastBackupAt = exportedAt);
          }
          _syncRemindersInBackground();
        },
      ),
    );
  }

  Future<void> _openImportSheet() async {
    HapticFeedback.lightImpact();
    final restored = await showModalBottomSheet<AppBackupData>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ImportBackupSheet(storageService: widget.storageService),
    );
    if (restored == null || !mounted) return;

    final persistedTheme = await widget.storageService.loadThemeMode();
    if (!mounted) return;
    widget.onThemeModeChanged(persistedTheme);
    widget.onChanged();
    setState(() => _themeMode = persistedTheme);
    await _loadAll();
    _syncRemindersInBackground();
    _syncWidgetInBackground();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Restored ${restored.monthlyRecords.length} months, '
          '${restored.expenseTemplate.length} categories & '
          '${restored.creditCards.length} cards.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Personalize App'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(0.8),
          child: Divider(
            height: 0.8,
            color: colorScheme.outlineVariant.withValues(alpha: 0.55),
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
              children: [
                // Section 1: Expense Categories
                const _SectionHeader(
                  title: 'Expense Categories',
                  subtitle:
                      'Changes apply to new months. Past saved months stay intact.',
                ),
                const SizedBox(height: 10),
                for (final cat in _template) ...[
                  Card(
                    child: ListTile(
                      onTap: () => _openCategoryEditor(existing: cat),
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: cat.color.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(cat.icon, color: cat.color, size: 20),
                      ),
                      title: Text(
                        cat.label,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        [
                          if (cat.isSavings) 'Savings',
                          if (cat.dueDayOfMonth != null)
                            'Due ${formatOrdinalDay(cat.dueDayOfMonth!)}',
                          if (cat.subcategories.isNotEmpty)
                            '${cat.subcategories.length} subcategories',
                          cat.recurrence.label,
                        ].join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Edit category',
                            icon: const Icon(Icons.chevron_right_rounded),
                            onPressed: () =>
                                _openCategoryEditor(existing: cat),
                          ),
                          if (_template.length > 1)
                            IconButton(
                              tooltip: 'Delete category',
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                size: 20,
                                color: colorScheme.error,
                              ),
                              onPressed: () => _deleteCategoryWithUndo(cat),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        key: const Key('add_category_btn'),
                        onPressed: () => _openCategoryEditor(),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Add Category'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton(
                      onPressed: _confirmResetTemplate,
                      child: const Text('Reset'),
                    ),
                  ],
                ),

                const SizedBox(height: 28),

                // Section 2: My Credit Cards
                const _SectionHeader(
                  title: 'My Credit Cards',
                  subtitle:
                      'Enable cards you own or import any card via AI prompt.',
                ),
                const SizedBox(height: 10),
                for (final card in _cards) ...[
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: FintechToggleRow(
                      leading: Container(
                        width: 40,
                        height: 28,
                        decoration: BoxDecoration(
                          color: card.accentColor,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(
                          Icons.credit_card_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                      title: card.name,
                      subtitle: card.isBuiltIn
                          ? 'Built-in • ${card.tagline}'
                          : card.tagline,
                      value: card.isEnabled,
                      onChanged: (enabled) {
                        final next = _cards
                            .map((c) => c.id == card.id
                                ? c.copyWith(isEnabled: enabled)
                                : c)
                            .toList();
                        _saveCards(next);
                      },
                    ),
                  ),
                  if (!card.isBuiltIn)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => _removeCardWithUndo(card),
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          size: 16,
                          color: colorScheme.error,
                        ),
                        label: Text(
                          'Remove ${card.shortName}',
                          style: TextStyle(color: colorScheme.error),
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 4),
                FilledButton.icon(
                  key: const Key('add_card_ai_btn'),
                  onPressed: _openAiCardImporter,
                  icon: const Icon(Icons.auto_awesome_rounded),
                  label: const Text('Add Card via AI Prompt'),
                ),

                const SizedBox(height: 28),

                // Section 3: Backup & Restore
                const _SectionHeader(
                  title: 'Backup & Restore',
                  subtitle:
                      'Export or import all historical expenses, categories, cards & theme.',
                ),
                const SizedBox(height: 10),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      ListTile(
                        key: const Key('export_backup_btn'),
                        onTap: _openExportSheet,
                        leading: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: colorScheme.primaryContainer
                                .withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.upload_file_rounded,
                            color: colorScheme.primary,
                            size: 20,
                          ),
                        ),
                        title: const Text(
                          'Export Backup',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          _lastBackupAt != null
                              ? 'Last backup: ${DateFormat('d MMM yyyy').format(_lastBackupAt!)}'
                              : 'Save or share a .json backup file',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                      ),
                      Divider(
                        height: 1,
                        indent: 16,
                        endIndent: 16,
                        color:
                            colorScheme.outlineVariant.withValues(alpha: 0.35),
                      ),
                      ListTile(
                        key: const Key('import_backup_btn'),
                        onTap: _openImportSheet,
                        leading: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: colorScheme.secondaryContainer
                                .withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.download_rounded,
                            color: colorScheme.secondary,
                            size: 20,
                          ),
                        ),
                        title: const Text(
                          'Import Backup',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: const Text(
                          'Restore from a .json file or pasted JSON',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 28),

                // Section 4: Reminders (opt-in local Android notifications)
                const _SectionHeader(
                  title: 'Reminders',
                  subtitle:
                      'Opt-in local notifications. Exact amounts stay hidden when Privacy Mode is on.',
                ),
                const SizedBox(height: 10),
                Card(
                  key: const Key('reminders_card'),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FintechToggleRow(
                        key: const Key('reminder_bills_switch'),
                        title: 'Bill Due Reminders',
                        subtitle:
                            'Notify before unpaid categories with a due day',
                        value: _reminders.billRemindersEnabled,
                        onChanged: (enabled) => _saveReminders(
                          _reminders.copyWith(billRemindersEnabled: enabled),
                          requestPermission: enabled,
                        ),
                      ),
                      if (_reminders.billRemindersEnabled)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final d in const [0, 1, 2, 3])
                                    FintechPill(
                                      label: d == 0
                                          ? 'On due day'
                                          : '${d}d before',
                                      compact: true,
                                      selected: _reminders.leadDays == d,
                                      onTap: () => _saveReminders(
                                        _reminders.copyWith(leadDays: d),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                key: const Key('reminder_time_btn'),
                                onPressed: () async {
                                  final picked = await showTimePicker(
                                    context: context,
                                    initialTime: TimeOfDay(
                                      hour: _reminders.hour,
                                      minute: _reminders.minute,
                                    ),
                                  );
                                  if (picked == null || !mounted) return;
                                  await _saveReminders(
                                    _reminders.copyWith(
                                      hour: picked.hour,
                                      minute: picked.minute,
                                    ),
                                  );
                                },
                                icon: const Icon(
                                  Icons.schedule_rounded,
                                  size: 17,
                                ),
                                label: Text(
                                  'Time: ${TimeOfDay(hour: _reminders.hour, minute: _reminders.minute).format(context)}',
                                ),
                              ),
                            ],
                          ),
                        ),
                      Divider(
                        height: 1,
                        indent: 16,
                        endIndent: 16,
                        color:
                            colorScheme.outlineVariant.withValues(alpha: 0.35),
                      ),
                      FintechToggleRow(
                        key: const Key('reminder_month_start_switch'),
                        title: 'Month-Start Rollover',
                        subtitle:
                            'Remind on the ${formatOrdinalDay(_reminders.monthStartDay)} to review carried-forward bills',
                        value: _reminders.monthStartEnabled,
                        onChanged: (enabled) => _saveReminders(
                          _reminders.copyWith(monthStartEnabled: enabled),
                          requestPermission: enabled,
                        ),
                      ),
                      if (_reminders.monthStartEnabled)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final day in const [1, 2, 5, 10])
                                FintechPill(
                                  label: formatOrdinalDay(day),
                                  compact: true,
                                  selected: _reminders.monthStartDay == day,
                                  onTap: () => _saveReminders(
                                    _reminders.copyWith(monthStartDay: day),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      Divider(
                        height: 1,
                        indent: 16,
                        endIndent: 16,
                        color:
                            colorScheme.outlineVariant.withValues(alpha: 0.35),
                      ),
                      FintechToggleRow(
                        key: const Key('reminder_backup_switch'),
                        title: 'Periodic Backup Reminder',
                        subtitle:
                            'Every ${_reminders.backupIntervalDays} days since your last backup',
                        value: _reminders.backupReminderEnabled,
                        onChanged: (enabled) => _saveReminders(
                          _reminders.copyWith(backupReminderEnabled: enabled),
                          requestPermission: enabled,
                        ),
                      ),
                      if (_reminders.backupReminderEnabled)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final interval in const [14, 30, 60])
                                FintechPill(
                                  label: '${interval}d',
                                  compact: true,
                                  selected:
                                      _reminders.backupIntervalDays == interval,
                                  onTap: () => _saveReminders(
                                    _reminders.copyWith(
                                      backupIntervalDays: interval,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),

                const SizedBox(height: 28),

                // Section 5 (Bottom): Appearance Theme Toggle
                const _SectionHeader(
                  title: 'Appearance',
                  subtitle: 'Choose Auto (system default), Light, or Dark mode.',
                ),
                const SizedBox(height: 10),
                FintechSegmentedControl<ThemeMode>(
                  key: const Key('theme_segmented_control'),
                  selected: _themeMode,
                  items: const [
                    (
                      value: ThemeMode.system,
                      label: 'Auto',
                      icon: Icons.brightness_auto_rounded,
                    ),
                    (
                      value: ThemeMode.light,
                      label: 'Light',
                      icon: Icons.light_mode_rounded,
                    ),
                    (
                      value: ThemeMode.dark,
                      label: 'Dark',
                      icon: Icons.dark_mode_rounded,
                    ),
                  ],
                  onChanged: (mode) {
                    setState(() => _themeMode = mode);
                    widget.onThemeModeChanged(mode);
                  },
                ),

                const SizedBox(height: 24),

                // Section 4: About Ortoni Wallet
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    key: const Key('open_about_page_btn'),
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer
                            .withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.info_outline_rounded,
                        color: colorScheme.onPrimaryContainer,
                      ),
                    ),
                    title: const Text(
                      'About Ortoni Wallet',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Text('Author, version & privacy info'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      HapticFeedback.lightImpact();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const AboutPage(),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.3,
                  ),
                ),
      ],
    );
  }
}

/// Full-screen Category Editor with inline subcategory creation (zero popups).
class _CategoryEditorPage extends StatefulWidget {
  const _CategoryEditorPage({this.existing});

  final CategoryConfig? existing;

  @override
  State<_CategoryEditorPage> createState() => _CategoryEditorPageState();
}

class _CategoryEditorPageState extends State<_CategoryEditorPage> {
  late final TextEditingController _labelCtrl;
  late final TextEditingController _subtitleCtrl;
  final TextEditingController _newSubCtrl = TextEditingController();
  late String _iconKey;
  late int _colorValue;
  late RecurrenceRule _recurrence;
  late CategoryType _categoryType;
  int? _dueDayOfMonth;
  RecurrenceRule _newSubRecurrence = RecurrenceRule.monthly;
  late List<SubcategoryConfig> _subcategories;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _labelCtrl = TextEditingController(text: e?.label ?? '');
    _subtitleCtrl = TextEditingController(text: e?.subtitle ?? '');
    _iconKey = e?.iconKey ?? 'others';
    _colorValue = e?.colorValue ?? expenseColorPalette.first;
    _recurrence = e?.recurrence ?? RecurrenceRule.monthly;
    _categoryType = e?.categoryType ?? CategoryType.expense;
    _dueDayOfMonth = e?.dueDayOfMonth;
    _subcategories = List<SubcategoryConfig>.from(e?.subcategories ?? []);
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _subtitleCtrl.dispose();
    _newSubCtrl.dispose();
    super.dispose();
  }

  void _addSubcategoryInline() {
    final text = _newSubCtrl.text.trim();
    if (text.isEmpty) return;
    HapticFeedback.lightImpact();
    final sanitized = text
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final baseId = sanitized.isEmpty ? 'sub' : sanitized;
    final existingIds = _subcategories.map((s) => s.id).toSet();
    var uniqueId = baseId;
    if (existingIds.contains(uniqueId)) {
      var suffix = 2;
      while (existingIds.contains('${baseId}_$suffix')) {
        suffix += 1;
      }
      uniqueId = '${baseId}_$suffix';
    }
    setState(() {
      _subcategories.add(
        SubcategoryConfig(
          id: uniqueId,
          label: text,
          recurrence: _newSubRecurrence,
        ),
      );
      _newSubCtrl.clear();
    });
  }

  void _save() {
    final label = _labelCtrl.text.trim();
    if (label.isEmpty) return;
    final sanitized = label
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final id = widget.existing?.id ??
        '${sanitized.isEmpty ? 'category' : sanitized}_${DateTime.now().millisecondsSinceEpoch}';
    Navigator.of(context).pop(
      CategoryConfig(
        id: id,
        label: label,
        subtitle: _subtitleCtrl.text.trim(),
        iconKey: _iconKey,
        colorValue: _colorValue,
        recurrence: _recurrence,
        categoryType: _categoryType,
        dueDayOfMonth: _dueDayOfMonth,
        subcategories: _subcategories,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEdit = widget.existing != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Category' : 'New Category'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              key: const Key('cat_save_btn'),
              onPressed: _save,
              child: const Text('Save'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    key: const Key('cat_label_input'),
                    controller: _labelCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Category Name'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _subtitleCtrl,
                    decoration: const InputDecoration(labelText: 'Description'),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Category Type',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  FintechSegmentedControl<CategoryType>(
                    key: const Key('cat_type_segmented_control'),
                    selected: _categoryType,
                    items: const [
                      (
                        value: CategoryType.expense,
                        label: 'Expense',
                        icon: Icons.receipt_long_rounded,
                      ),
                      (
                        value: CategoryType.savings,
                        label: 'Savings',
                        icon: Icons.savings_rounded,
                      ),
                    ],
                    onChanged: (type) => setState(() => _categoryType = type),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Carry Forward Rule',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: RecurrenceRule.values.map((rule) {
                      return FintechPill(
                        label: rule.label,
                        selected: rule == _recurrence,
                        onTap: () => setState(() => _recurrence = rule),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Due Day of Month (Optional)',
                      isDense: true,
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<int?>(
                        key: const Key('cat_due_day_dropdown'),
                        isExpanded: true,
                        isDense: true,
                        value: _dueDayOfMonth,
                        items: [
                          const DropdownMenuItem<int?>(
                            value: null,
                            child: Text('None'),
                          ),
                          for (var day = 1; day <= 31; day++)
                            DropdownMenuItem<int?>(
                              value: day,
                              child: Text(formatOrdinalDay(day)),
                            ),
                        ],
                        onChanged: (value) =>
                            setState(() => _dueDayOfMonth = value),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Icon',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: expenseIconRegistry.entries.map((entry) {
                      final selected = entry.key == _iconKey;
                      return Semantics(
                        button: true,
                        selected: selected,
                        label: entry.key,
                        child: InkWell(
                          key: Key('cat_icon_${entry.key}'),
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => setState(() => _iconKey = entry.key),
                          child: AnimatedContainer(
                            duration: AppTokens.fast,
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: selected
                                  ? Color(_colorValue).withValues(alpha: 0.18)
                                  : theme.colorScheme.surfaceContainerHighest
                                      .withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: selected
                                    ? Color(_colorValue)
                                    : Colors.transparent,
                                width: 1.6,
                              ),
                            ),
                            child: Icon(
                              entry.value,
                              size: 20,
                              color: selected
                                  ? readableAccentColor(
                                      Color(_colorValue),
                                      theme.brightness,
                                    )
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Color',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: expenseColorPalette.map((colorVal) {
                      final selected = colorVal == _colorValue;
                      return GestureDetector(
                        onTap: () => setState(() => _colorValue = colorVal),
                        child: AnimatedContainer(
                          duration: AppTokens.fast,
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: Color(colorVal),
                            shape: BoxShape.circle,
                            border: selected
                                ? Border.all(
                                    color: theme.colorScheme.onSurface,
                                    width: 2.5,
                                  )
                                : null,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          const _SectionHeader(
            title: 'Subcategories',
            subtitle: 'Add optional split items with their own carry-forward rule.',
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _newSubCtrl,
                          decoration: const InputDecoration(
                            hintText: 'e.g. Broadband',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonal(
                        onPressed: _addSubcategoryInline,
                        child: const Text('Add'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: RecurrenceRule.values.map((rule) {
                      return FintechPill(
                        label: rule.label,
                        compact: true,
                        selected: rule == _newSubRecurrence,
                        onTap: () => setState(() => _newSubRecurrence = rule),
                      );
                    }).toList(),
                  ),
                  if (_subcategories.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Divider(),
                    for (var i = 0; i < _subcategories.length; i++)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          _subcategories[i].label,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(_subcategories[i].recurrence.label),
                        trailing: IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            setState(() {
                              _subcategories.removeAt(i);
                            });
                          },
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Full-screen AI Card Importer page (zero popups).
class _AiCardImportPage extends StatefulWidget {
  const _AiCardImportPage();

  @override
  State<_AiCardImportPage> createState() => _AiCardImportPageState();
}

class _AiCardImportPageState extends State<_AiCardImportPage> {
  final TextEditingController _cardNameCtrl = TextEditingController();
  final TextEditingController _jsonCtrl = TextEditingController();
  String? _generatedPrompt;
  String? _error;
  bool _copied = false;

  @override
  void dispose() {
    _cardNameCtrl.dispose();
    _jsonCtrl.dispose();
    super.dispose();
  }

  Future<void> _generateAndCopy() async {
    final name = _cardNameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter your credit card name first.');
      return;
    }
    final prompt = AiCardPromptService.buildPrompt(name);
    await Clipboard.setData(ClipboardData(text: prompt));
    if (!mounted) return;
    setState(() {
      _generatedPrompt = prompt;
      _error = null;
      _copied = true;
    });
  }

  void _importJson() {
    try {
      final parsed = AiCardPromptService.parseCardJson(_jsonCtrl.text);
      Navigator.of(context).pop(parsed);
    } catch (e) {
      setState(() => _error = 'Invalid JSON: ${e.toString()}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Card via AI Prompt'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '1. Enter your card name & copy the prompt to Gemini or ChatGPT',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const Key('ai_card_name_input'),
                    controller: _cardNameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Credit Card Name',
                      hintText: 'e.g. SBI Cashback, HDFC Millennia',
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.tonalIcon(
                    key: const Key('copy_ai_prompt_btn'),
                    onPressed: _generateAndCopy,
                    icon: Icon(
                      _copied ? Icons.check_rounded : Icons.copy_rounded,
                      size: 18,
                    ),
                    label: Text(
                      _copied ? 'Prompt Copied!' : 'Generate & Copy AI Prompt',
                    ),
                  ),
                  if (_generatedPrompt != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _generatedPrompt!,
                        maxLines: 5,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '2. Paste the JSON response from AI below',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const Key('ai_json_input'),
                    controller: _jsonCtrl,
                    maxLines: 6,
                    decoration: const InputDecoration(
                      hintText: '{ "name": "...", "rewardType": ... }',
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _error!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  FilledButton(
                    key: const Key('import_ai_card_btn'),
                    onPressed: _importJson,
                    child: const Text('Import Card'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExportBackupSheet extends StatelessWidget {
  const _ExportBackupSheet({
    required this.backup,
    required this.storageService,
    required this.onBackupExported,
  });

  final AppBackupData backup;
  final ExpenseStorageService storageService;
  final ValueChanged<DateTime> onBackupExported;

  String get _fileName {
    final dateTag = DateFormat('yyyy-MM-dd').format(backup.exportedAt);
    return 'ortoni_wallet_backup_$dateTag.json';
  }

  Future<void> _recordExport() async {
    final now = DateTime.now();
    await storageService.saveLastBackupAt(now);
    onBackupExported(now);
  }

  Future<void> _saveFile(BuildContext context) async {
    try {
      final bytes = Uint8List.fromList(utf8.encode(backup.toPrettyJsonString()));
      final savedUri = await FilePicker.saveFile(
        fileName: _fileName,
        bytes: bytes,
        mimeType: 'application/json',
        dialogTitle: 'Save Ortoni Wallet Backup',
      );
      if (savedUri == null) return;
      await _recordExport();
      if (!context.mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Backup saved as $_fileName')),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to save backup file. Try Share or Copy JSON.'),
        ),
      );
    }
  }

  Future<void> _shareFile(BuildContext context) async {
    try {
      final dateTag = DateFormat('yyyy-MM-dd').format(backup.exportedAt);
      final bytes = Uint8List.fromList(utf8.encode(backup.toPrettyJsonString()));
      final file = await createOrtoniBackupXFile(_fileName, bytes);
      await SharePlus.instance.share(
        ShareParams(
          files: [file],
          subject: 'Ortoni Wallet Backup ($dateTag)',
        ),
      );
      await _recordExport();
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to share backup file. Try Copy JSON instead.'),
        ),
      );
    }
  }

  Future<void> _copyJson(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: backup.toPrettyJsonString()));
    await _recordExport();
    if (!context.mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Backup JSON copied to clipboard')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return FintechBottomSheetFrame(
      title: 'Export Backup',
      subtitle: 'Expenses, categories, goals, card rules & settings',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color:
                    colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FintechPill(
                        label: '${backup.monthlyRecords.length} months',
                        compact: true,
                        selected: true,
                      ),
                      FintechPill(
                        label: '${backup.expenseTemplate.length} categories',
                        compact: true,
                      ),
                      FintechPill(
                        label: '${backup.creditCards.length} cards',
                        compact: true,
                      ),
                      if (backup.savingsGoals.isNotEmpty)
                        FintechPill(
                          label: '${backup.savingsGoals.length} goals',
                          compact: true,
                        ),
                    ],
                  ),
                  if (backup.skippedCorruptCount > 0) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Note: ${backup.skippedCorruptCount} corrupted month record(s) were skipped.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('save_backup_file_btn'),
              onPressed: () => _saveFile(context),
              icon: const Icon(Icons.save_alt_rounded),
              label: const Text('Save .json File'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const Key('share_backup_file_btn'),
              onPressed: () => _shareFile(context),
              icon: const Icon(Icons.ios_share_rounded),
              label: const Text('Share .json File'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const Key('copy_backup_json_btn'),
              onPressed: () => _copyJson(context),
              icon: const Icon(Icons.copy_rounded),
              label: const Text('Copy JSON to Clipboard'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ImportBackupSheet extends StatefulWidget {
  const _ImportBackupSheet({required this.storageService});

  final ExpenseStorageService storageService;

  @override
  State<_ImportBackupSheet> createState() => _ImportBackupSheetState();
}

class _ImportBackupSheetState extends State<_ImportBackupSheet> {
  final TextEditingController _jsonCtrl = TextEditingController();
  AppBackupData? _parsed;
  BackupImportMode _mode = BackupImportMode.merge;
  String? _error;
  bool _restoring = false;

  @override
  void dispose() {
    _jsonCtrl.dispose();
    super.dispose();
  }

  void _tryParse(String raw) {
    try {
      final parsed = AppBackupData.parseJsonString(raw);
      setState(() {
        _parsed = parsed;
        _error = null;
      });
    } on FormatException catch (e) {
      setState(() {
        _parsed = null;
        _error = e.message;
      });
    }
  }

  Future<void> _pickFile() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (files.isEmpty) return;

      final picked = files.single;
      final raw = await picked.xFile.readAsString();
      _jsonCtrl.text = raw;
      _tryParse(raw);
    } catch (_) {
      setState(() {
        _error = 'Unable to read the selected file.';
      });
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    if (text.trim().isEmpty) return;
    _jsonCtrl.text = text;
    _tryParse(text);
  }

  Future<void> _confirmRestore() async {
    final backup = _parsed;
    if (backup == null || _restoring) return;

    setState(() => _restoring = true);
    await widget.storageService.importBackup(backup, mode: _mode);
    if (!mounted) return;
    Navigator.of(context).pop(backup);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final parsed = _parsed;

    return FintechBottomSheetFrame(
      title: 'Import Backup',
      subtitle: 'Load a .json backup file or paste backup JSON',
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (parsed == null) ...[
              FilledButton.icon(
                key: const Key('pick_backup_file_btn'),
                onPressed: _pickFile,
                icon: const Icon(Icons.folder_open_rounded),
                label: const Text('Choose .json File'),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Or paste backup JSON',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    key: const Key('paste_backup_json_btn'),
                    onPressed: _pasteFromClipboard,
                    icon: const Icon(Icons.content_paste_rounded, size: 16),
                    label: const Text('Paste'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              TextField(
                key: const Key('import_backup_json_input'),
                controller: _jsonCtrl,
                maxLines: 5,
                decoration: const InputDecoration(
                  hintText: '{ "app": "ortoni_wallet", ... }',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.error,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              OutlinedButton(
                key: const Key('preview_backup_btn'),
                onPressed: () => _tryParse(_jsonCtrl.text),
                child: const Text('Preview Backup'),
              ),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Backup Ready (${DateFormat('dd MMM yyyy, hh:mm a').format(parsed.exportedAt)})',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FintechPill(
                          label: '${parsed.monthlyRecords.length} months',
                          compact: true,
                          selected: true,
                        ),
                        FintechPill(
                          label: '${parsed.expenseTemplate.length} categories',
                          compact: true,
                        ),
                        FintechPill(
                          label: '${parsed.creditCards.length} cards',
                          compact: true,
                        ),
                        if (parsed.savingsGoals.isNotEmpty)
                          FintechPill(
                            label: '${parsed.savingsGoals.length} goals',
                            compact: true,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Restore Mode',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              FintechSegmentedControl<BackupImportMode>(
                selected: _mode,
                items: const [
                  (
                    value: BackupImportMode.merge,
                    label: 'Merge',
                    icon: Icons.merge_rounded,
                  ),
                  (
                    value: BackupImportMode.replaceAll,
                    label: 'Replace All',
                    icon: Icons.restart_alt_rounded,
                  ),
                ],
                onChanged: (mode) => setState(() => _mode = mode),
              ),
              const SizedBox(height: 8),
              Text(
                _mode == BackupImportMode.merge
                    ? 'Updates matching months/cards and keeps other local data.'
                    : 'Clears existing monthly history and replaces all settings & cards.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _restoring
                          ? null
                          : () => setState(() => _parsed = null),
                      child: const Text('Back'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      key: const Key('confirm_restore_backup_btn'),
                      onPressed: _restoring ? null : _confirmRestore,
                      child: Text(_restoring ? 'Restoring...' : 'Restore Backup'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
