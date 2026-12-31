import 'package:material_ui/material_ui.dart';

/// A KPI card widget showing a caption, large value with tabular figures, and
/// optional delta/status chip.
class KpiCard extends StatelessWidget {
  final String caption;
  final String value;
  final String? unit;
  final Widget? delta;
  final VoidCallback? onTap;
  final bool isHighlighted;
  final Color? backgroundColor;

  const KpiCard({
    super.key,
    required this.caption,
    required this.value,
    this.unit,
    this.delta,
    this.onTap,
    this.isHighlighted = false,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final borderColor = isHighlighted
        ? (theme.brightness == Brightness.dark
            ? const Color(0xFF81C784)
            : const Color(0xFF2E7D32))
        : theme.dividerColor;
    final captionColor = theme.textTheme.labelSmall?.color ?? theme.hintColor;

    return Semantics(
      button: onTap != null,
      label: '$caption: $value${unit == null ? '' : ' $unit'}',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: backgroundColor ?? theme.cardColor,
            border: Border.all(
              color: borderColor,
              width: isHighlighted ? 2 : 1,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                caption,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: captionColor.withValues(alpha: 0.8),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                ),
              ),
              if (unit != null) ...[
                const SizedBox(height: 4),
                Text(
                  unit!,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: captionColor.withValues(alpha: 0.65),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              if (delta != null) ...[
                const SizedBox(height: 8),
                delta!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A row of KPI cards that adapts to screen size:
/// 4 columns at >=1200px, 2 columns at 900-1200px, stacked below 900px.
class KpiRow extends StatelessWidget {
  final List<KpiCard> cards;
  final EdgeInsets padding;
  final double spacing;

  const KpiRow({
    super.key,
    required this.cards,
    this.padding = const EdgeInsets.all(16),
    this.spacing = 16,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 1200 ? 4 : (width >= 900 ? 2 : 1);
        final rows = <Widget>[];
        for (var start = 0; start < cards.length; start += columns) {
          final end = (start + columns).clamp(0, cards.length);
          final rowCards = cards.sublist(start, end);
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < columns; i++) ...[
                    if (i > 0) SizedBox(width: spacing),
                    Expanded(
                      child: i < rowCards.length
                          ? rowCards[i]
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          );
        }

        return Padding(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) SizedBox(height: spacing),
                rows[i],
              ],
            ],
          ),
        );
      },
    );
  }
}
