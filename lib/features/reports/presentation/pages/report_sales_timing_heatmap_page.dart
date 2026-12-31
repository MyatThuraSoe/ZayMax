import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/widgets/charts/charts.dart';

class SalesTimingHeatmapReportPage extends ConsumerWidget {
  const SalesTimingHeatmapReportPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Sales Timing Heatmap',
          subtitle: 'Store-wide day × hour sales distribution',
          onBack: () => Navigator.of(context).pop(),
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ZxCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sales by Day and Hour',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Heatmap visualization shows sales intensity by day of week and hour of day',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Day × Hour Heatmap (placeholder - requires fl_chart)',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            Wrap(
                              spacing: 2,
                              runSpacing: 2,
                              children: List.generate(
                                7 * 24,
                                (index) => Container(
                                  width: 20,
                                  height: 20,
                                  decoration: BoxDecoration(
                                    color: Color.lerp(
                                      Colors.grey[100],
                                      Theme.of(context).colorScheme.primary,
                                      (index % 24) / 24,
                                    ),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                _ExportCsvButton(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ExportCsvButton extends StatelessWidget {
  const _ExportCsvButton();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: FilledButton.icon(
        onPressed: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('CSV export (requires fl_csv implementation)')),
          );
        },
        icon: const Icon(Icons.download),
        label: const Text('Export CSV'),
      ),
    );
  }
}
