import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/credit_card_models.dart';
import '../models/expense_models.dart';
import '../services/ai_card_prompt_service.dart';
import '../services/expense_storage_service.dart';
import '../widgets/fintech_ui.dart';

/// Full-screen Settings page with zero stacked popups:
/// 1. Expense Categories & Recurrence Rules
/// 2. My Credit Cards (Toggle / AI Prompt Import)
/// 3. Appearance (Auto | Light | Dark) at the bottom
class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.storageService,
    required this.themeMode,
    required this.onThemeModeChanged,
    required this.onChanged,
  });

  final ExpenseStorageService storageService;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final VoidCallback onChanged;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late ThemeMode _themeMode;
  List<CategoryConfig> _template = [];
  List<CreditCardRuleConfig> _cards = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _themeMode = widget.themeMode;
    _loadAll();
  }

  Future<void> _loadAll() async {
    final template = await widget.storageService.loadExpenseTemplate();
    final cards = await widget.storageService.loadCreditCards();
    if (!mounted) return;
    setState(() {
      _template = template;
      _cards = cards;
      _loading = false;
    });
  }

  Future<void> _saveTemplate(List<CategoryConfig> next) async {
    setState(() => _template = next);
    await widget.storageService.saveExpenseTemplate(next);
    widget.onChanged();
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
    if (idx >= 0) {
      next[idx] = saved;
    } else {
      next.add(saved);
    }
    await _saveTemplate(next);
  }

  Future<void> _openAiCardImporter() async {
    final imported = await Navigator.of(context).push<CreditCardRuleConfig>(
      MaterialPageRoute(
        builder: (_) => const _AiCardImportPage(),
      ),
    );
    if (imported == null) return;

    final next = List<CreditCardRuleConfig>.from(_cards)..add(imported);
    await _saveCards(next);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Personalize App'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
              children: [
                // Section 1: Expense Categories
                _SectionHeader(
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
                        cat.subcategories.isEmpty
                            ? cat.recurrence.label
                            : '${cat.subcategories.length} subcategories • ${cat.recurrence.label}',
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
                              onPressed: () {
                                final next = _template
                                    .where((c) => c.id != cat.id)
                                    .toList();
                                _saveTemplate(next);
                              },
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
                      onPressed: () => _saveTemplate(defaultExpenseTemplate()),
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
                        onPressed: () {
                          final next =
                              _cards.where((c) => c.id != card.id).toList();
                          _saveCards(next);
                        },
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

                // Section 3 (Bottom): Appearance Theme Toggle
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
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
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
    final id = text.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
    setState(() {
      _subcategories.add(
        SubcategoryConfig(id: id, label: text, recurrence: _newSubRecurrence),
      );
      _newSubCtrl.clear();
    });
  }

  void _save() {
    final label = _labelCtrl.text.trim();
    if (label.isEmpty) return;
    final id = widget.existing?.id ??
        '${label.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}_${DateTime.now().millisecondsSinceEpoch}';
    Navigator.of(context).pop(
      CategoryConfig(
        id: id,
        label: label,
        subtitle: _subtitleCtrl.text.trim(),
        iconKey: _iconKey,
        colorValue: _colorValue,
        recurrence: _recurrence,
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
                    for (final sub in _subcategories)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          sub.label,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(sub.recurrence.label),
                        trailing: IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            setState(() {
                              _subcategories.removeWhere((s) => s.id == sub.id);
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
