/// Resolves the selling price actually charged for a variant.
abstract final class PriceResolver {
  /// A price-list item overrides the variant's base selling price when the
  /// list is selected. Without a list (or without an item) the existing
  /// selling-price behaviour is preserved.
  static int resolve({
    required int baseSellingPriceMinor,
    int? listItemPriceMinor,
  }) =>
      listItemPriceMinor ?? baseSellingPriceMinor;
}
