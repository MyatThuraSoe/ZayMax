# Architecture

ZayMax uses feature-first modular architecture.

```text
lib/
├── app/                 # bootstrap, router, theme, desktop shell
├── core/                # database, security, errors, permissions, utilities
└── features/
    ├── authentication/  # local users, sessions and business selection
    ├── dashboard/
    ├── products/        # catalog data/domain/presentation layers
    ├── inventory/       # movement ledger, levels, adjustments, transfers
    └── sales/           # POS, atomic checkout, history and receipt data
```

## Boundaries

- Widgets depend on Riverpod providers and domain entities.
- Application actions enforce permissions before invoking repositories.
- Repository interfaces belong to the domain layer.
- Drift queries and transactions remain in data-layer implementations.
- Every business query is scoped by organization ID.
- Financial values are integer minor units, not floating point.

## Local persistence

`AppDatabase` owns the Drift schema and migrations. SQLite foreign keys are enabled on open. The database file is placed in the platform application-support directory.

## Authentication

Local authentication is device-local, not cloud identity. Passwords use PBKDF2-HMAC-SHA256 with a random salt and 100,000 iterations. The current user, organization and branch IDs are persisted as local settings. Domain permissions are loaded for the active membership.

## Product model

A `Product` is descriptive catalog data. Every product owns one or more sellable `ProductVariant` rows. Simple products therefore still have exactly one variant, which keeps inventory and POS logic variant-based. SKUs and barcodes identify variants, while category, brand and unit belong to the product.

## Inventory ledger

`inventory_levels` is a cached branch balance. It is changed only in a transaction that also appends a `stock_movements` row. Adjustments, transfers and sales share this rule. Failed multi-record operations roll back completely.

## POS and sales

The POS controller owns temporary cart state only. Checkout passes a sale draft to the application action, which enforces `process_sales` and `apply_discounts` before the repository runs.

`SalesRepositoryImpl` is the transaction boundary for a completed cash sale. It reloads product and price data, recomputes all totals with `SaleRules`, checks current stock, then stores sale, items, discount, payment and inventory movements atomically. A per-cart UUID is persisted as the sale idempotency key, making a repeated checkout safe.

The receipt screen reads stored sale-item snapshots instead of joining to mutable current product data.
