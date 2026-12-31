import 'package:flutter/material.dart';

/// A KPI card widget showing a caption, large value with tabular figures, and optional delta/status chip
class KpiCard extends StatelessWidget {
  final String caption;
  final String value;
  final String? unit;
  final Widget? delta;
  final VoidCallback? onTap;
  final bool isHighlighted;
  final Color? backgroundColor;

  const KpiCard({
    Key? key,
    required this.caption,
    required this.value,
    this.unit,
    this.delta,
    this.onTap,
    this.isHighlighted = false,
    this.backgroundColor,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: backgroundColor ?? theme.cardColor,
          border: Border.all(
            color:
                isHighlighted ? theme.colorScheme.primary : theme.dividerColor,
            width: isHighlighted ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              caption,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.textTheme.labelSmall?.color?.withOpacity(0.7),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    value,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            if (unit != null) ...[
              const SizedBox(height: 4),
              Text(
                unit!,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.textTheme.labelSmall?.color?.withOpacity(0.6),
                ),
              ),
            ],
            if (delta != null) ...[
              const SizedBox(height: 8),
              delta!,
            ],
          ],
        ),
      ),
    );
  }
}

/// A row of KPI cards that adapts to screen size
class KpiRow extends StatelessWidget {
  final List<KpiCard> cards;
  final EdgeInsets padding;
  final double spacing;

  const KpiRow({
    Key? key,
    required this.cards,
    this.padding = const EdgeInsets.all(16),
    this.spacing = 16,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = constraints.maxWidth;
        int columns = 4;

        if (screenWidth < 900) {
          columns = 2;
        } else if (screenWidth < 1200) {
          columns = 2;
        }

        return Padding(
          padding: padding,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: constraints.maxWidth - 32),
              child: Wrap(
                direction: Axis.vertical,
                spacing: spacing,
                runSpacing: spacing,
                children: List.generate(
                  (cards.length / columns).ceil(),
                  (rowIndex) {
                    final startIndex = rowIndex * columns;
                    final endIndex =
                        (startIndex + columns).clamp(0, cards.length);
                    final rowCards = cards.sublist(startIndex, endIndex);

                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(
                        columns,
                        (colIndex) => Flexible(
                          child: colIndex < rowCards.length
                              ? rowCards[colIndex]
                              : const SizedBox.shrink(),
                        ),
                      )
                          .expand((e) => [
                                e,
                                SizedBox(
                                    width:
                                        colIndex < columns - 1 ? spacing : 0),
                              ])
                          .toList()
                          .sublist(0, rowCards.length * 2 - 1),
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
