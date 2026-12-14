import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class Panel extends StatelessWidget {
  const Panel({super.key, this.title, this.subtitle, this.trailing, required this.child, this.padding = 20});
  final String? title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;
  final double padding;

  @override
  Widget build(BuildContext context) {
    final s = context.surfaces;
    return Container(
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: s.card,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: s.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null) ...[
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title!, style: context.text.titleSmall),
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(subtitle!, style: context.text.bodySmall),
                    ),
                ]),
              ),
              ?trailing,
            ]),
            const SizedBox(height: 16),
          ],
          child,
        ],
      ),
    );
  }
}

/// KPI tile with a count-up animation.
class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.format,
    this.icon,
    this.delta,
    this.deltaLabel,
    this.highlight = false,
  });

  final String label;
  final double? value;
  final String Function(double) format;
  final IconData? icon;

  /// Signed change vs previous period, pre-formatted in [deltaLabel].
  final double? delta;
  final String? deltaLabel;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final s = context.surfaces;
    final fg = highlight ? Colors.white : null;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: highlight ? null : s.card,
        gradient: highlight ? AppColors.brandGradient : null,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: highlight ? null : Border.all(color: s.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [
            Expanded(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(
                      color: highlight ? Colors.white.withValues(alpha: .85) : null)),
            ),
            if (icon != null)
              Icon(icon, size: 16, color: highlight ? Colors.white : s.muted),
          ]),
          const SizedBox(height: 10),
          value == null
              ? Text('—', style: context.text.headlineSmall?.copyWith(color: fg))
              : TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: value!),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) => Text(format(v),
                      style: context.text.headlineSmall?.copyWith(
                          color: fg,
                          fontFeatures: const [FontFeature.tabularFigures()])),
                ),
          const SizedBox(height: 6),
          if (deltaLabel != null)
            Row(children: [
              if (delta != null && delta != 0)
                Icon(delta! > 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                    size: 13,
                    color: highlight
                        ? Colors.white
                        : (delta! > 0 ? s.positive : s.negative)),
              const SizedBox(width: 3),
              Flexible(
                child: Text(deltaLabel!,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.labelSmall?.copyWith(
                        color: highlight
                            ? Colors.white
                            : (delta == null || delta == 0
                                ? s.muted
                                : (delta! > 0 ? s.positive : s.negative)))),
              ),
            ])
          else
            const SizedBox(height: 14),
        ],
      ),
    );
  }
}

/// KPI tile showing actual vs target.
class TargetCard extends StatelessWidget {
  const TargetCard({super.key, required this.label, required this.value, required this.format,
      this.target, this.hint = '', this.previous});
  final String label;
  final double? value;
  final double? target;
  final double? previous;
  final String Function(double) format;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final s = context.surfaces;
    final hit = value != null && target != null && value! >= target!;
    final color = target == null ? AppColors.sky : (hit ? s.positive : AppColors.amber);
    final progress = (value == null || target == null) ? null : (value! / target!).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: s.card,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: hit ? s.positive.withValues(alpha: .45) : s.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(child: Text(label, style: context.text.bodySmall, overflow: TextOverflow.ellipsis)),
          if (target != null) Pill(hit ? 'On target' : 'Below target', color: color),
        ]),
        const SizedBox(height: 10),
        value == null
            ? Text('—', style: context.text.headlineSmall)
            : TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: value!),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => Text(format(v),
                    style: context.text.headlineSmall?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
              ),
        const SizedBox(height: 4),
        Text(
          [
            if (target != null) 'Target ${format(target!)}',
            if (hint.isNotEmpty) hint,
            if (previous != null) 'was ${format(previous!)}',
          ].join(' · '),
          style: context.text.labelSmall,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(value: progress ?? 0, minHeight: 6, color: color),
        ),
      ]),
    );
  }
}

class PageHeader extends StatelessWidget {
  const PageHeader(this.title, this.subtitle, {super.key, this.actions = const []});
  final String title;
  final String subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 12,
          spacing: 12,
          children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: context.text.headlineMedium),
              const SizedBox(height: 4),
              Text(subtitle, style: context.text.bodyMedium?.copyWith(color: context.surfaces.muted)),
            ]),
            Wrap(spacing: 8, runSpacing: 8, children: actions),
          ],
        ),
      );
}

class Pill extends StatelessWidget {
  const Pill(this.label, {super.key, this.color, this.icon});
  final String label;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.colors.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.withValues(alpha: .3)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 12, color: c), const SizedBox(width: 4)],
        Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: c)),
      ]),
    );
  }
}

/// Lays children out in a responsive grid of equal-width columns.
class ResponsiveGrid extends StatelessWidget {
  const ResponsiveGrid({super.key, required this.children, this.minWidth = 220, this.spacing = 16});
  final List<Widget> children;
  final double minWidth;
  final double spacing;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final cols = (c.maxWidth / minWidth).floor().clamp(1, children.length);
        final w = (c.maxWidth - spacing * (cols - 1)) / cols;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [for (final ch in children) SizedBox(width: w, child: ch)],
        );
      });
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.message, {super.key, this.icon = Icons.insights_rounded});
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 32, color: context.surfaces.muted),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center, style: context.text.bodySmall),
          ]),
        ),
      );
}
