import '../entities/delivery_entities.dart';

/// Pure delivery status rules. A failed delivery can be dispatched again so
/// a second attempt keeps the same delivery number and item snapshot.
abstract final class DeliveryRules {
  static bool canTransition(DeliveryStatus from, DeliveryStatus to) =>
      switch (from) {
        DeliveryStatus.pending => to == DeliveryStatus.dispatched,
        DeliveryStatus.dispatched =>
          to == DeliveryStatus.delivered || to == DeliveryStatus.failed,
        DeliveryStatus.failed => to == DeliveryStatus.dispatched,
        DeliveryStatus.delivered => false,
      };

  static List<DeliveryStatus> nextStatuses(DeliveryStatus from) => [
        for (final status in DeliveryStatus.values)
          if (canTransition(from, status)) status,
      ];
}
