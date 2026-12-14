# Development Roadmap

## Completed

### Phase 0 — Foundation

- Flutter bootstrap, Windows target, Riverpod, GoRouter and Drift/SQLite
- Theme, responsive desktop shell, logging and reusable widgets

### Phase 1 — Shop and user foundation

- Offline owner registration/login, businesses, branches and memberships
- Roles, permissions, session restoration and local device identity

### Phase 2 — Product management

- Categories, brands, units, simple/variant products, SKUs and barcodes
- Integer cost/selling prices, product search and permission-aware actions

### Phase 3 — Inventory

- Branch inventory balances and append-only stock movement ledger
- Adjustments, low-stock alerts, history and atomic branch transfers

### Phase 4 — POS and sales

- POS cart, customer selection, discounts, cash checkout and receipts
- Atomic sale/payment/inventory write and idempotent checkout

### Phase 5 — Purchases and returns

- Suppliers, purchases, receiving, payments and supplier returns
- Customer returns, refunds and restock rules
- Branch-level access enforcement and `view_inventory` permission split

### Phase 6 — Customers, orders and delivery

- Customer contact management and account activity
- Facebook/Messenger/phone order recording
- Order confirmation allocates stock; cancellation releases it
- Delivery creation, dispatch, delivery/failure and retry flow
- Completing a fully paid order creates one sale, preserving a single revenue source

### Phase 7 — Reports and accounting

- Expense categories and branch expenses
- Append-only financial transaction ledger for cash inflows/outflows
- Date-range revenue, sales returns, COGS, gross-profit and net-profit reports
- Expense breakdown, cash-flow summary and top-product report
- Inventory valuation by active branch
- Multi-branch performance comparison
- `manage_expenses` and `view_accounting` permissions with v9 role backfill

## Verification gate

Before merging Phase 7, run on Windows:

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
dart format .
flutter analyze
flutter test -x database
flutter test --tags database
flutter run -d windows
```

The pull request remains a draft until this gate passes.

## Next phases

### Phase 8 — Printing and backup (implemented)

- Receipt, barcode and product-label printing interfaces
- Printer configuration and paper sizes
- Database backup, restore and migration verification

### Phase 9 — Cloud readiness (implemented)

- Sync outbox and metadata
- Device operation identity
- Conflict policy and API contracts
- No live Go backend until explicitly requested
