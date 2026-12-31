import 'package:flutter/material.dart';

/// Chart colors theme extension for light and dark modes
class ChartColors extends ThemeExtension<ChartColors> {
  final List<Color> seriesPalette;
  final Color stockInPositive;
  final Color stockOutNegative;
  final Color sellingPrice;
  final Color costPrice;
  final Color profitLine;
  final Color heatmapEmpty;
  final Color heatmapFull;
  final List<Color> calendarScale;
  final Color gridAxis;

  const ChartColors({
    required this.seriesPalette,
    required this.stockInPositive,
    required this.stockOutNegative,
    required this.sellingPrice,
    required this.costPrice,
    required this.profitLine,
    required this.heatmapEmpty,
    required this.heatmapFull,
    required this.calendarScale,
    required this.gridAxis,
  });

  factory ChartColors.light() => ChartColors(
        seriesPalette: const [
          Color(0xFF1976D2), // blue
          Color(0xFF2E7D32), // green
          Color(0xFFED6C02), // orange
          Color(0xFF9C27B0), // purple
          Color(0xFFD32F2F), // red
          Color(0xFF00838F), // cyan
          Color(0xFF6D4C41), // brown
          Color(0xFF455A64), // blue-grey
        ],
        stockInPositive: const Color(0xFF2E7D32),
        stockOutNegative: const Color(0xFFC62828),
        sellingPrice: const Color(0xFF1976D2),
        costPrice: const Color(0xFFF57C00),
        profitLine: const Color(0xFF2E7D32),
        heatmapEmpty: const Color(0xFFF5F5F5),
        heatmapFull: const Color(0xFF0D47A1),
        calendarScale: const [
          Color(0xFFF0F4F8),
          Color(0xFFBBDEFB),
          Color(0xFF64B5F6),
          Color(0xFF1E88E5),
          Color(0xFF0D47A1),
        ],
        gridAxis: const Color(0xFFBDBDBD), // divider at 50% alpha
      );

  factory ChartColors.dark() => ChartColors(
        seriesPalette: const [
          Color(0xFF64B5F6), // light blue
          Color(0xFF81C784), // light green
          Color(0xFFFFB74D), // light orange
          Color(0xFFCE93D8), // light purple
          Color(0xFFE57373), // light red
          Color(0xFF4DD0E1), // light cyan
          Color(0xFFA1887F), // light brown
          Color(0xFF90A4AE), // light blue-grey
        ],
        stockInPositive: const Color(0xFF81C784),
        stockOutNegative: const Color(0xFFE57373),
        sellingPrice: const Color(0xFF64B5F6),
        costPrice: const Color(0xFFFFB74D),
        profitLine: const Color(0xFF81C784),
        heatmapEmpty: const Color(0xFF2A2F33),
        heatmapFull: const Color(0xFF42A5F5),
        calendarScale: const [
          Color(0xFF2A2F33),
          Color(0xFF123A5C),
          Color(0xFF155A8A),
          Color(0xFF1976D2),
          Color(0xFF42A5F5),
        ],
        gridAxis: const Color(0xFF666666), // divider at 50% alpha
      );

  @override
  ChartColors copyWith({
    List<Color>? seriesPalette,
    Color? stockInPositive,
    Color? stockOutNegative,
    Color? sellingPrice,
    Color? costPrice,
    Color? profitLine,
    Color? heatmapEmpty,
    Color? heatmapFull,
    List<Color>? calendarScale,
    Color? gridAxis,
  }) =>
      ChartColors(
        seriesPalette: seriesPalette ?? this.seriesPalette,
        stockInPositive: stockInPositive ?? this.stockInPositive,
        stockOutNegative: stockOutNegative ?? this.stockOutNegative,
        sellingPrice: sellingPrice ?? this.sellingPrice,
        costPrice: costPrice ?? this.costPrice,
        profitLine: profitLine ?? this.profitLine,
        heatmapEmpty: heatmapEmpty ?? this.heatmapEmpty,
        heatmapFull: heatmapFull ?? this.heatmapFull,
        calendarScale: calendarScale ?? this.calendarScale,
        gridAxis: gridAxis ?? this.gridAxis,
      );

  @override
  ChartColors lerp(ThemeExtension<ChartColors>? other, double t) {
    if (other is! ChartColors) return this;
    return ChartColors(
      seriesPalette: List.generate(
        seriesPalette.length,
        (i) => Color.lerp(
          seriesPalette[i],
          other.seriesPalette[i],
          t,
        )!,
      ),
      stockInPositive: Color.lerp(stockInPositive, other.stockInPositive, t)!,
      stockOutNegative:
          Color.lerp(stockOutNegative, other.stockOutNegative, t)!,
      sellingPrice: Color.lerp(sellingPrice, other.sellingPrice, t)!,
      costPrice: Color.lerp(costPrice, other.costPrice, t)!,
      profitLine: Color.lerp(profitLine, other.profitLine, t)!,
      heatmapEmpty: Color.lerp(heatmapEmpty, other.heatmapEmpty, t)!,
      heatmapFull: Color.lerp(heatmapFull, other.heatmapFull, t)!,
      calendarScale: List.generate(
        calendarScale.length,
        (i) => Color.lerp(
          calendarScale[i],
          other.calendarScale[i],
          t,
        )!,
      ),
      gridAxis: Color.lerp(gridAxis, other.gridAxis, t)!,
    );
  }
}
