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
- SKUs, barcode records and catalog search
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

## Next: Phase 5

- Supplier directory
- Purchase orders and receiving
- Purchase payments
- Purchase-received stock movements
- Sales returns and refund records
- Restockable and non-restockable return rules
- Permission checks and atomic rollback tests

## Later phases

- Phase 6: customers, orders and delivery
- Phase 7: reports and accounting
- Phase 8: printing, backup and restore
- Phase 9: synchronization contracts and cloud readiness
