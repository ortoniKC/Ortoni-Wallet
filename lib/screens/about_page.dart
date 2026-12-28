import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../widgets/fintech_ui.dart';

/// Full-screen About & Donation page displaying app overview, author details,
/// and voluntary support options (UPI, Buy Me a Coffee, PayPal).
class AboutPage extends StatefulWidget {
  const AboutPage({super.key});

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  static const String _authorName = 'Koushik Chatterjee';
  static const String _authorEmail = 'koushik350@gmail.com';
  static const String _repoUrl = 'https://github.com/ortoniKC/ortoni-wallet';
  static const String _fallbackVersion = '1.0.0';

  static const String _upiId = 'ortoni@axl';
  static const String _buyMeCoffeeUrl = 'https://buymeacoffee.com/letcode';
  static const String _paypalUrl =
      'https://paypal.me/koushik1677?country.x=IN&locale.x=en_GB';

  int _tabIndex = 0; // 0 = About, 1 = Donate
  String _version = _fallbackVersion;

  @override
  void initState() {
    super.initState();
    _loadPackageVersion();
  }

  Future<void> _loadPackageVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted || info.version.trim().isEmpty) return;
      setState(() => _version = info.version.trim());
    } catch (_) {
      // Keep fallback version when platform metadata is unavailable (e.g. unit tests).
    }
  }

  Future<void> _copyToClipboard(
    BuildContext context,
    String label,
    String value,
  ) async {
    HapticFeedback.selectionClick();
    await Clipboard.setData(ClipboardData(text: value));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copied to clipboard'),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('About Ortoni Wallet'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(0.8),
          child: Divider(
            height: 0.8,
            color: colorScheme.outlineVariant.withValues(alpha: 0.55),
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: FintechSegmentedControl<int>(
              key: const Key('about_donate_segmented'),
              selected: _tabIndex,
              items: const [
                (
                  value: 0,
                  label: 'About',
                  icon: Icons.info_outline_rounded,
                ),
                (
                  value: 1,
                  label: 'Donate',
                  icon: Icons.favorite_outline_rounded,
                ),
              ],
              onChanged: (idx) => setState(() => _tabIndex = idx),
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: AppTokens.fast,
              switchInCurve: AppTokens.curve,
              child: _tabIndex == 0
                  ? _buildAboutTab(theme, colorScheme)
                  : _buildDonateTab(theme, colorScheme),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAboutTab(ThemeData theme, ColorScheme colorScheme) {
    return ListView(
      key: const ValueKey('about_tab_content'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
      children: [
        // App Identity Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: colorScheme.outlineVariant.withValues(alpha: 0.7),
                      width: 0.9,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.asset(
                    'assets/icon/app_icon.png',
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: colorScheme.primary,
                      child: const Icon(
                        Icons.account_balance_wallet_rounded,
                        color: Colors.white,
                        size: 40,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Ortoni Wallet',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 8),
                FintechPill(
                  label: 'Version $_version',
                  compact: true,
                  selected: true,
                ),
                const SizedBox(height: 12),
                Text(
                  'An offline-first personal expense tracker with smart carry-forward rules and credit card reward optimization.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 18),

        // Author Details
        Text(
          'Author',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 8),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              ListTile(
                leading: CircleAvatar(
                  backgroundColor:
                      colorScheme.primaryContainer.withValues(alpha: 0.7),
                  child: Icon(
                    Icons.person_rounded,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
                title: const Text(
                  _authorName,
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('Creator & Developer'),
              ),
              Divider(
                height: 1,
                color: colorScheme.outlineVariant.withValues(alpha: 0.35),
              ),
              ListTile(
                key: const Key('about_copy_email'),
                leading: Icon(
                  Icons.email_outlined,
                  color: colorScheme.primary,
                ),
                title: const Text(_authorEmail),
                subtitle: const Text('Tap to copy email'),
                trailing: const Icon(Icons.copy_rounded, size: 18),
                onTap: () => _copyToClipboard(context, 'Email', _authorEmail),
              ),
              Divider(
                height: 1,
                color: colorScheme.outlineVariant.withValues(alpha: 0.35),
              ),
              ListTile(
                key: const Key('about_copy_github'),
                leading: Icon(
                  Icons.code_rounded,
                  color: colorScheme.primary,
                ),
                title: const Text('GitHub Repository'),
                subtitle: const Text(
                  _repoUrl,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.copy_rounded, size: 18),
                onTap: () =>
                    _copyToClipboard(context, 'GitHub URL', _repoUrl),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // Privacy & Highlights
        Text(
          'Built For Privacy',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 8),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              children: [
                _HighlightRow(
                  icon: Icons.lock_rounded,
                  text: 'Protected by fingerprint & device PIN lock',
                ),
                SizedBox(height: 10),
                _HighlightRow(
                  icon: Icons.storage_rounded,
                  text: '100% local storage — zero servers, zero ads',
                ),
                SizedBox(height: 10),
                _HighlightRow(
                  icon: Icons.calculate_rounded,
                  text: 'Supports inline + and − math in every amount field',
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDonateTab(ThemeData theme, ColorScheme colorScheme) {
    return ListView(
      key: const ValueKey('donate_tab_content'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: colorScheme.secondaryContainer.withValues(alpha: 0.7),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.volunteer_activism_rounded,
                    size: 28,
                    color: colorScheme.secondary,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Support Ortoni Wallet',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Ortoni Wallet is free, ad-free, and 100% offline. If it helps you save, consider supporting its development!',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 16),

        // UPI Card
        Text(
          'UPI (India)',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 8),
        Card(
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            key: const Key('donate_copy_upi'),
            leading: CircleAvatar(
              backgroundColor:
                  colorScheme.primaryContainer.withValues(alpha: 0.7),
              child: Icon(
                Icons.qr_code_2_rounded,
                color: colorScheme.onPrimaryContainer,
              ),
            ),
            title: const Text(
              _upiId,
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: const Text('$_authorName • Tap to copy UPI ID'),
            trailing: const FintechPill(
              label: 'Copy',
              icon: Icons.copy_rounded,
              compact: true,
              selected: true,
            ),
            onTap: () => _copyToClipboard(context, 'UPI ID', _upiId),
          ),
        ),

        const SizedBox(height: 18),

        // International / Online Links
        Text(
          'Online Support',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 8),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              ListTile(
                key: const Key('donate_copy_bmc'),
                leading: CircleAvatar(
                  backgroundColor:
                      colorScheme.secondaryContainer.withValues(alpha: 0.7),
                  child: Icon(
                    Icons.local_cafe_rounded,
                    color: colorScheme.secondary,
                  ),
                ),
                title: const Text(
                  'Buy Me a Coffee',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text(
                  _buyMeCoffeeUrl,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.copy_rounded, size: 18),
                onTap: () => _copyToClipboard(
                  context,
                  'Buy Me a Coffee link',
                  _buyMeCoffeeUrl,
                ),
              ),
              Divider(
                height: 1,
                color: colorScheme.outlineVariant.withValues(alpha: 0.35),
              ),
              ListTile(
                key: const Key('donate_copy_paypal'),
                leading: CircleAvatar(
                  backgroundColor:
                      colorScheme.primaryContainer.withValues(alpha: 0.7),
                  child: Icon(
                    Icons.payments_rounded,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
                title: const Text(
                  'PayPal',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text(
                  _paypalUrl,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.copy_rounded, size: 18),
                onTap: () =>
                    _copyToClipboard(context, 'PayPal link', _paypalUrl),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HighlightRow extends StatelessWidget {
  const _HighlightRow({
    required this.icon,
    required this.text,
  });

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 18, color: colorScheme.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
          ),
        ),
      ],
    );
  }
}
