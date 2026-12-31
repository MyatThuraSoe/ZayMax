import 'package:material_ui/material_ui.dart';

import '../../domain/services/expiry_status.dart';

/// Compact expiry badge shown on products and inventory rows.
class ExpiryStatusChip extends StatelessWidget {
  const ExpiryStatusChip({
    required this.status,
    this.expiryDate,
    super.key,
  });

  final ExpiryStatus status;
  final DateTime? expiryDate;

  @override
  Widget build(BuildContext context) {
    if (status == ExpiryStatus.none) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final expired = status == ExpiryStatus.expired;
    final days = ExpiryRules.daysUntil(expiryDate);
    final label = switch (status) {
      ExpiryStatus.expired => 'Expired',
      ExpiryStatus.expiring =>
        days == null ? 'Expiring soon' : 'Expires in $days d',
      ExpiryStatus.ok => 'Expiry OK',
      ExpiryStatus.none => '',
    };
    return Chip(
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      backgroundColor: expired ? scheme.errorContainer : Colors.orange.shade100,
      avatar: Icon(
        expired ? Icons.error_outline : Icons.event_busy_outlined,
        size: 14,
        color: expired ? scheme.onErrorContainer : Colors.orange.shade900,
      ),
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          color: expired ? scheme.onErrorContainer : Colors.orange.shade900,
        ),
      ),
    );
  }
}
