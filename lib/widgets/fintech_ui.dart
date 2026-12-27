import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

/// Shared design tokens for consistent radii, spacing, and sleek motion.
class AppTokens {
  AppTokens._();

  static const double cardRadius = 18.0;
  static const double sheetRadius = 24.0;
  static const double pillRadius = 12.0;

  static const Duration fast = Duration(milliseconds: 200);
  static const Duration medium = Duration(milliseconds: 340);
  static const Duration chart = Duration(milliseconds: 520);

  static const Curve curve = Curves.easeOutExpo;
}

/// Ensures custom card/category accent colors remain readable as text or icons
/// against light or dark surfaces.
Color readableAccentColor(Color accent, Brightness brightness) {
  final hsl = HSLColor.fromColor(accent);
  if (brightness == Brightness.light && accent.computeLuminance() > 0.45) {
    return hsl.withLightness((hsl.lightness * 0.55).clamp(0.18, 0.42)).toColor();
  }
  if (brightness == Brightness.dark && accent.computeLuminance() < 0.16) {
    return hsl.withLightness(0.68).toColor();
  }
  return accent;
}

/// Returns dark ink or white foreground depending on background luminance.
Color contrastForegroundFor(Color background) {
  return background.computeLuminance() > 0.5
      ? const Color(0xFF0E1116)
      : Colors.white;
}

/// Subtle spring press-down wrapper for tactile cards and pills.
class FintechScaleTap extends StatefulWidget {
  const FintechScaleTap({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.97,
    this.semanticLabel,
    this.selected,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final String? semanticLabel;
  final bool? selected;

  @override
  State<FintechScaleTap> createState() => _FintechScaleTapState();
}

class _FintechScaleTapState extends State<FintechScaleTap> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null) return widget.child;

    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? widget.pressedScale : 1.0,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOutCubic,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Unified stadium pill used for selections, quick-adds, and status badges.
class FintechPill extends StatelessWidget {
  const FintechPill({
    super.key,
    required this.label,
    this.icon,
    this.selected = false,
    this.compact = false,
    this.accentColor,
    this.onTap,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final bool compact;
  final Color? accentColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final activeColor = readableAccentColor(
      accentColor ?? colorScheme.primary,
      theme.brightness,
    );

    final bgColor = selected
        ? activeColor.withValues(alpha: isDark ? 0.18 : 0.11)
        : theme.cardTheme.color ?? colorScheme.surface;
    final borderColor = selected
        ? activeColor.withValues(alpha: isDark ? 0.6 : 0.45)
        : colorScheme.outlineVariant.withValues(alpha: isDark ? 0.55 : 0.75);
    final fgColor = selected ? activeColor : colorScheme.onSurface;

    final pill = AnimatedContainer(
      duration: AppTokens.fast,
      curve: AppTokens.curve,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 14,
        vertical: compact ? 5 : 8,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor, width: selected ? 1.2 : 0.9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: compact ? 13 : 15,
              color: selected ? activeColor : colorScheme.onSurfaceVariant,
            ),
            SizedBox(width: compact ? 4 : 6),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: (compact
                      ? theme.textTheme.labelSmall
                      : theme.textTheme.labelMedium)
                  ?.copyWith(
                color: fgColor,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                letterSpacing: -0.1,
              ),
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return pill;
    return FintechScaleTap(
      selected: selected,
      semanticLabel: label,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap!();
      },
      child: pill,
    );
  }
}

/// Sleek custom animated pill switch replacing outdated Material switches.
class FintechSwitch extends StatelessWidget {
  const FintechSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.activeColor,
    this.semanticLabel,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final Color? activeColor;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final trackActive = activeColor ?? colorScheme.primary;
    final thumbColor = value ? contrastForegroundFor(trackActive) : Colors.white;

    return Semantics(
      toggled: value,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onChanged(!value);
        },
        child: AnimatedContainer(
          duration: AppTokens.fast,
          curve: AppTokens.curve,
          width: 48,
          height: 28,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: value
                ? trackActive
                : colorScheme.surfaceContainerHighest.withValues(alpha: 0.85),
            border: Border.all(
              color: value
                  ? trackActive
                  : colorScheme.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          child: AnimatedAlign(
            duration: AppTokens.fast,
            curve: AppTokens.curve,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: thumbColor,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.16),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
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

/// Clean toggle row pairing a title/subtitle with [FintechSwitch].
class FintechToggleRow extends StatelessWidget {
  const FintechToggleRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onChanged(!value);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            if (leading != null) ...[
              leading!,
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            FintechSwitch(
              value: value,
              onChanged: onChanged,
              semanticLabel: title,
            ),
          ],
        ),
      ),
    );
  }
}

/// Sliding animated segmented control for Theme (Auto | Light | Dark) and Settings tabs.
class FintechSegmentedControl<T> extends StatelessWidget {
  const FintechSegmentedControl({
    super.key,
    required this.items,
    required this.selected,
    required this.onChanged,
  });

  final List<({T value, String label, IconData? icon})> items;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final selectedIndex = items.indexWhere((i) => i.value == selected);
    final safeIndex = selectedIndex < 0 ? 0 : selectedIndex;

    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(999),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segmentWidth = constraints.maxWidth / items.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: AppTokens.medium,
                curve: AppTokens.curve,
                left: safeIndex * segmentWidth,
                top: 0,
                bottom: 0,
                width: segmentWidth,
                child: Container(
                  decoration: BoxDecoration(
                    color: theme.cardTheme.color ?? colorScheme.surface,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: items.map((item) {
                  final isActive = item.value == selected;
                  return Expanded(
                    child: Semantics(
                      button: true,
                      selected: isActive,
                      label: item.label,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (isActive) return;
                          HapticFeedback.selectionClick();
                          onChanged(item.value);
                        },
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (item.icon != null) ...[
                                  Icon(
                                    item.icon,
                                    size: 15,
                                    color: isActive
                                        ? colorScheme.primary
                                        : colorScheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 5),
                                ],
                                Flexible(
                                  child: Text(
                                    item.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelMedium?.copyWith(
                                      fontWeight: isActive
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: isActive
                                          ? colorScheme.onSurface
                                          : colorScheme.onSurfaceVariant,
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
                }).toList(),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Floating capsule bottom navigation bar with a sliding animated pill indicator.
class FloatingPillNavBar extends StatelessWidget {
  const FloatingPillNavBar({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  static const _destinations = [
    (label: 'Expenses', icon: Icons.checklist_rounded),
    (label: 'Insights', icon: Icons.insights_rounded),
    (label: 'Rewards', icon: Icons.credit_score_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              height: 58,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: (isDark ? const Color(0xFF13161C) : Colors.white)
                    .withValues(alpha: isDark ? 0.88 : 0.9),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: colorScheme.outlineVariant.withValues(
                    alpha: isDark ? 0.55 : 0.8,
                  ),
                  width: 0.9,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.32 : 0.06),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final itemWidth = constraints.maxWidth / _destinations.length;
                  return Stack(
                    children: [
                      AnimatedPositioned(
                        duration: AppTokens.medium,
                        curve: AppTokens.curve,
                        left: selectedIndex * itemWidth,
                        top: 0,
                        bottom: 0,
                        width: itemWidth,
                        child: Container(
                          decoration: BoxDecoration(
                            color: colorScheme.primary,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      Row(
                        children: List.generate(_destinations.length, (index) {
                          final dest = _destinations[index];
                          final isSelected = index == selectedIndex;
                          return Expanded(
                            child: Semantics(
                              button: true,
                              selected: isSelected,
                              label: dest.label,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => onSelected(index),
                                child: Center(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          dest.icon,
                                          size: 18,
                                          color: isSelected
                                              ? colorScheme.onPrimary
                                              : colorScheme.onSurfaceVariant,
                                        ),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            dest.label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.labelMedium
                                                ?.copyWith(
                                              color: isSelected
                                                  ? colorScheme.onPrimary
                                                  : colorScheme
                                                      .onSurfaceVariant,
                                              fontWeight: isSelected
                                                  ? FontWeight.w700
                                                  : FontWeight.w600,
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
                        }),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Smoothly animates currency values with tabular figures to prevent layout jitter.
class AnimatedCurrencyText extends StatelessWidget {
  const AnimatedCurrencyText({
    super.key,
    required this.value,
    this.style,
    this.decimalDigits = 0,
    this.prefix = '',
    this.suffix = '',
  });

  final double value;
  final TextStyle? style;
  final int decimalDigits;
  final String prefix;
  final String suffix;

  static final Map<int, NumberFormat> _formatCache = {};

  static NumberFormat _formatterFor(int decimalDigits) {
    return _formatCache.putIfAbsent(
      decimalDigits,
      () => NumberFormat.currency(
        locale: 'en_IN',
        symbol: '₹',
        decimalDigits: decimalDigits,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final formatter = _formatterFor(decimalDigits);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: value),
      duration: AppTokens.medium,
      curve: AppTokens.curve,
      builder: (context, animatedValue, _) {
        final effectiveStyle = (style ?? const TextStyle()).copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
        );
        return Text(
          '$prefix${formatter.format(animatedValue)}$suffix',
          style: effectiveStyle,
        );
      },
    );
  }
}

/// Tactile, animated circular check indicator with light haptic feedback.
class AnimatedCheckCircle extends StatelessWidget {
  const AnimatedCheckCircle({
    super.key,
    required this.isChecked,
    required this.accentColor,
    required this.onTap,
    this.semanticLabel,
  });

  final bool isChecked;
  final Color accentColor;
  final VoidCallback onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final checkColor = contrastForegroundFor(accentColor);

    return Semantics(
      button: true,
      checked: isChecked,
      label: semanticLabel ?? (isChecked ? 'Mark as pending' : 'Mark as paid'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: AnimatedScale(
            scale: isChecked ? 1.06 : 1.0,
            duration: AppTokens.fast,
            curve: Curves.easeOutBack,
            child: AnimatedContainer(
              duration: AppTokens.fast,
              curve: AppTokens.curve,
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isChecked ? accentColor : Colors.transparent,
                border: Border.all(
                  color: isChecked
                      ? accentColor
                      : colorScheme.outline.withValues(alpha: 0.55),
                  width: 2,
                ),
              ),
              child: AnimatedOpacity(
                opacity: isChecked ? 1.0 : 0.0,
                duration: AppTokens.fast,
                child: Icon(
                  Icons.check_rounded,
                  size: 15,
                  color: checkColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Consistent rounded bottom-sheet frame used across all modals & editors.
class FintechBottomSheetFrame extends StatelessWidget {
  const FintechBottomSheetFrame({
    super.key,
    required this.title,
    this.subtitle,
    required this.child,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;

    return SafeArea(
      top: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 10),
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 14, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                          if (subtitle != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              subtitle!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (trailing != null) trailing!,
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Divider(
                height: 1,
                color: colorScheme.outlineVariant.withValues(alpha: 0.55),
              ),
              Flexible(child: child),
            ],
          ),
        ),
      ),
    );
  }
}
