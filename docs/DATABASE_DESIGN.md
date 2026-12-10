# Database Design

Schema version: **5**

## Identity and tenancy

- `users`
- `organizations`
- `branches`
- `memberships`
- `permissions`
- `roles`
- `role_permissions`
- `member_roles`
- `member_branches`

Organization-scoped data is never queried globally in business workflows.

## Product catalog

- `categories`: organization-owned product grouping
- `brands`: organization-owned brands
- `units`: organization-owned units such as piece, box or kilogram
- `products`: descriptive data, active state and optional category/brand
- `product_variants`: sellable item, SKU and integer prices
- `barcodes`: barcode identifiers mapped to product variants

A simple product has one variant. A variant product has multiple variants. This means POS and inventory always operate on `product_variant_id`.

## Inventory

- `inventory_levels`: cached current quantity for one branch + product variant; that pair is unique
- `stock_movements`: append-only signed inventory ledger with balance after each movement
- `stock_adjustments`: header for a physical stock count or manual correction
- `stock_adjustment_items`: previous count, physical count and signed difference
- `stock_transfers`: source/destination branch and completion metadata
- `stock_transfer_items`: variant and quantity moved between the two branches

### Stock integrity rules

1. Features never overwrite `inventory_levels.quantity_on_hand` by itself.
2. Every balance change inserts a `stock_movements` row in the same SQLite transaction.
3. A movement contains its signed delta and resulting balance.
4. Negative stock is rejected.
5. A stock transfer creates equal transfer-out and transfer-in movements atomically.
6. A failed transfer or sale rolls back its header, lines, movements and balance changes.
7. Movement rows are not edited or deleted. Corrections create a compensating movement.
8. Idempotency keys prevent the same logical operation from being applied twice.
9. Every inventory operation validates organization ownership of its branch and variant.
10. `created_by`, `device_id`, reason, note and source references provide audit context.

### Movement types

Current codes are `opening_balance`, `adjustment_increase`, `adjustment_decrease`, `purchase_received`, `supplier_return`, `sale_issued`, `customer_return`, `transfer_out`, `transfer_in` and `damaged`.

Phase 4 writes `sale_issued` movements. Purchase and return phases reuse the same ledger.

## Customers and sales

- `customers`: organization-owned customer directory used by POS; full transaction history arrives in Phase 6
- `sales`: immutable completed sale header, receipt number, totals, cash tendered, change due, branch, cashier and operation idempotency key
- `sale_items`: snapshot of each sold variant's name, SKU, barcode, quantity, price and cost at sale time
- `sale_payments`: payment ledger; Phase 4 writes one cash payment per completed sale
- `sale_discounts`: discount type, entered value, computed amount, reason and authorizing user

### Sale integrity rules

1. A checkout recomputes subtotal, discount, total and change from integer minor units in the data layer. The UI totals are not trusted.
2. Current product price, active state, tenant ownership and branch availability are revalidated before writing.
3. The sale header, every line, payment, discount record, stock deduction and stock movement are committed in one SQLite transaction.
4. If one cart line lacks stock, the complete transaction rolls back and no product is deducted.
5. The sale operation identifier is unique. Retrying the same checkout returns the original sale instead of creating a duplicate payment or stock deduction.
6. Every sale item stores price and cost snapshots, so later product edits do not rewrite historical profit evidence.
7. Receipt numbers are unique per organization and are not used as internal keys.
8. Completed sale records are not edited in Phase 4. Phase 5 introduces returns and compensating inventory/payment records rather than destructive edits.

## Monetary precision

All costs, prices, discounts, payments and totals are integers. For MMK they represent whole kyat. No database column uses floating-point money. Percentage discounts use integer basis points: 1% is stored as 100 and 100% as 10,000.

Inventory valuation uses `quantity_on_hand × product_variants.cost_price_minor`.

## Deletion and cloud preparation

Important mutable business records use `deleted_at` for soft deletion. Product, variant, customer, inventory-level and sale records carry a version field where needed. Primary keys are UUID text values. Stock movements and sales carry device identity and idempotency keys. Future synchronization must add an outbox and conflict policy before any remote service is enabled.
