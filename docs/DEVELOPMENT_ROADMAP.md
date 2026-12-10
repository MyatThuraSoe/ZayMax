# Development Roadmap

## Completed

### Phase 0

- Flutter application bootstrap
- Riverpod and GoRouter
- Drift/SQLite database and migrations
- Theme, responsive Windows shell, logging and reusable widgets

### Phase 1

- Local owner registration and login
- Organizations, branches and memberships
- Seeded roles and permissions
- Persistent active session and business selection
- Local device identity

### Phase 2

- Categories, brands and units
- Simple and variant products
- Integer cost, selling and wholesale prices
- SKUs, barcode records and catalogue search
- Permission-aware product actions

### Phase 3

- Inventory records by branch and sellable product variant
- Append-only stock movement history with resulting balances
- Transactional physical-count stock adjustments
- Low-stock thresholds, filters and dashboard alert
- Inventory search by product, variant, SKU or barcode
- Atomic branch-to-branch stock transfers
- Stock value at cost for authorized users
- Router and application-layer inventory permission enforcement
- Pure stock-rule tests plus in-memory Drift transaction tests

### Phase 4

- Cashier-focused POS interface with product, SKU and barcode search
- Cart quantity controls with current-stock limits
- Optional customer selection foundation
- Permission-aware fixed and percentage sale discounts
- Integer subtotal, discount, total, cash and change calculations
- Atomic sale, sale items, cash payment, discount and stock deduction
- Idempotent checkout to prevent duplicate sales on retry
- Sales history and stored receipt data
- Real daily transaction/revenue dashboard figures
- Pure sale-rule tests and in-memory Drift checkout integrity tests

### Phase 5

- Supplier directory
- Purchase creation, line-level detail and receiving
- Purchase payment recording with balance validation
- Atomic `purchase_received` stock movements
- Supplier returns with remaining-quantity caps and `supplier_return` movements
- Customer returns, cash refunds and optional stock restoration
- Restockable and non-restockable return rules
- Idempotent purchase, sale-return and supplier-return operations
- Dedicated `view_inventory` permission separate from `manage_inventory`
- Branch access enforcement via owner status, `manage_branches` or `member_branches`
- Active branch selection in the application shell
- Branch settings for creating, renaming, activating/deactivating and assigning employees
- Tests for purchase rules, receiving, payments, supplier returns, customer returns and cross-branch sale/purchase rejection

## Verification gate before Phase 5 merge

Run on a Windows machine with the Flutter toolchain:

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
dart format .
flutter analyze
flutter test -x database
flutter test --tags database
flutter run -d windows
```

The Phase 5 pull request remains a draft until this gate passes.

## Next: Phase 6

- Complete customer management and transaction history
- Online/social order recording
- Order status and payment status
- Delivery records, items and documents

## Later phases

- Phase 7: reports and accounting
- Phase 8: printing, backup and restore
- Phase 9: synchronization contracts and cloud readiness
