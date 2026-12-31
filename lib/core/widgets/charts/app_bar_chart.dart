import 'package:flutter/material.dart';
import 'package:zaymax/core/theme/chart_colors.dart';

/// Data point for bar chart
class BarDataPoint {
  final String label;
  final double value;
  final double? secondaryValue;
  final Color? color;

  BarDataPoint({
    required this.label,
    required this.value,
    this.secondaryValue,
    this.color,
  });
}

/// A bar chart widget with optional grouping
/// NOTE: This is a placeholder widget. When fl_chart is available, replace with actual fl_chart implementation.
class AppBarChart extends StatelessWidget {
  final List<BarDataPoint> data;
  final String title;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback? onRetry;
  final bool isGrouped;
  final String? yAxisLabel;
  final String Function(double)? yAxisFormatter;

  const AppBarChart({
    Key? key,
    required this.data,
    required this.title,
    this.isLoading = false,
    this.errorMessage,
    this.onRetry,
    this.isGrouped = false,
    this.yAxisLabel,
    this.yAxisFormatter,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chartColors = theme.extension<ChartColors>()!;

    if (isLoading) {
      return _buildSkeleton();
    }

    if (errorMessage != null) {
      return _buildError(context);
    }

    if (data.isEmpty) {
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
            height: 250,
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
          if (errorMessage != null)
            Text(
              errorMessage!,
              style: Theme.of(context).textTheme.labelSmall,
              textAlign: TextAlign.center,
            ),
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: onRetry,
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
          const Icon(Icons.bar_chart, size: 48, color: Colors.grey),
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

    if (data.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            height: 250,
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
        ],
      ),
    );
  }
}
