import 'package:material_ui/material_ui.dart';
import 'package:zaymax/core/theme/chart_colors.dart';

/// Data point for donut chart
class DonutDataPoint {
  final String label;
  final double value;
  final Color? color;

  DonutDataPoint({
    required this.label,
    required this.value,
    this.color,
  });
}

/// A donut chart widget with center label and legend
/// NOTE: This is a placeholder widget. When fl_chart is available, replace with actual fl_chart implementation.
class AppDonutChart extends StatefulWidget {
  final List<DonutDataPoint> data;
  final String title;
  final String? centerLabel;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback? onRetry;
  final String Function(double)? valueFormatter;

  const AppDonutChart({
    super.key,
    required this.data,
    required this.title,
    this.centerLabel,
    this.isLoading = false,
    this.errorMessage,
    this.onRetry,
    this.valueFormatter,
  });

  @override
  State<AppDonutChart> createState() => _AppDonutChartState();
}

class _AppDonutChartState extends State<AppDonutChart> {
  int? touchedIndex;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chartColors = theme.extension<ChartColors>()!;

    if (widget.isLoading) {
      return _buildSkeleton();
    }

    if (widget.errorMessage != null) {
      return _buildError(context);
    }

    if (widget.data.isEmpty) {
      return _buildEmptyState(context);
    }

    return _buildChart(context, chartColors);
  }

  Widget _buildSkeleton() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Container(
            height: 200,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, size: 48, color: Colors.red),
          const SizedBox(height: 16),
          Text(
            'Failed to load chart',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (widget.errorMessage != null)
            Text(
              widget.errorMessage!,
              style: Theme.of(context).textTheme.labelSmall,
              textAlign: TextAlign.center,
            ),
          if (widget.onRetry != null) ...[
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: widget.onRetry,
              child: const Text('Retry'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.pie_chart, size: 48, color: Colors.grey),
          const SizedBox(height: 16),
          Text(
            'No data available',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  Widget _buildChart(BuildContext context, ChartColors chartColors) {
    final theme = Theme.of(context);
    final total = widget.data.fold(0.0, (sum, item) => sum + item.value);
    final colorPalette = widget.data
        .asMap()
        .entries
        .map(
          (entry) =>
              entry.value.color ??
              chartColors
                  .seriesPalette[entry.key % chartColors.seriesPalette.length],
        )
        .toList();

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 24),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 1,
                child: Container(
                  height: 200,
                  decoration: BoxDecoration(
                    border: Border.all(color: theme.dividerColor),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Center(
                    child: Text(
                      'Chart visualization (requires fl_chart)',
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                flex: 1,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: List.generate(
                    widget.data.length,
                    (index) {
                      final data = widget.data[index];
                      final percentage = (data.value / total) * 100;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: colorPalette[index],
                                borderRadius: BorderRadius.circular(2),
                              ),
                              margin: const EdgeInsets.only(top: 3),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    data.label,
                                    style: theme.textTheme.labelSmall,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${widget.valueFormatter?.call(data.value) ?? data.value.toStringAsFixed(0)} (${percentage.toStringAsFixed(1)}%)',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: theme.textTheme.labelSmall?.color
                                          ?.withValues(alpha: 0.7),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
          if (widget.centerLabel != null) ...[
            const SizedBox(height: 16),
            Center(
              child: Text(
                widget.centerLabel!,
                style: theme.textTheme.labelSmall,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
