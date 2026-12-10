# Database Design

Schema version: **7**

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

Branch-scoped writes are authorized inside the repository transaction. An active member may use a branch only when the member is the organization owner, holds `manage_branches`, or has an explicit `member_branches` row for that branch. The branch must be active, not deleted and belong to the organization.

The schema v7 migration adds `view_inventory` to the permission catalogue and backfills that permission onto existing Branch Manager, Cashier, Inventory Staff, Sales Staff and Accountant system roles. Owners always receive the complete permission set.

## Product catalogue

- `categories`: organization-owned product grouping
- `brands`: organization-owned brands
- `units`: organization-owned units such as piece, box or kilogram
- `products`: descriptive data, active state and optional category/brand
- `product_variants`: sellable item, SKU and integer prices
- `barcodes`: barcode identifiers mapped to product variants

A simple product has one variant. A variant product has multiple variants. POS, purchases and inventory therefore operate on `product_variant_id`.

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
6. A failed transfer, sale, purchase receipt or return rolls back its header, lines, movements and balance changes.
7. Movement rows are not edited or deleted. Corrections create a compensating movement.
8. Idempotency keys prevent the same logical operation from being applied twice.
9. Every branch operation validates organization ownership and the acting member's branch access.
10. `created_by`, `device_id`, reason, note and source references provide audit context.

### Movement types

Current codes are `opening_balance`, `adjustment_increase`, `adjustment_decrease`, `purchase_received`, `supplier_return`, `sale_issued`, `customer_return`, `transfer_out`, `transfer_in` and `damaged`.

## Customers and sales

- `customers`: organization-owned customer directory used by POS; full customer transaction history arrives in Phase 6
- `sales`: immutable completed sale header, receipt number, totals, cash tendered, change due, branch, cashier and operation idempotency key
- `sale_items`: snapshot of each sold variant's name, SKU, barcode, quantity, price and cost at sale time
- `sale_payments`: payment ledger; Phase 4 writes one cash payment per completed sale
- `sale_discounts`: discount type, entered value, computed amount, reason and authorizing user

### Sale integrity rules

1. Checkout recomputes subtotal, discount, total and change from integer minor units in the data layer. UI totals are not trusted.
2. Current product price, active state, tenant ownership, branch availability and user branch access are revalidated before writing.
3. The sale header, every line, payment, discount, stock deduction and stock movement are committed in one SQLite transaction.
4. If one cart line lacks stock, the complete transaction rolls back and no product is deducted.
5. The sale operation identifier is unique. Retrying the same checkout returns the original sale instead of creating a duplicate payment or stock deduction.
6. Every sale item stores price and cost snapshots, so later product edits do not rewrite historical profit evidence.
7. Receipt numbers are unique per organization and are not used as internal keys.
8. Completed sale records are not edited. Returns create compensating inventory and refund records.

## Suppliers and purchases

- `suppliers`: organization-owned supplier directory
- `purchases`: supplier, branch, document number, totals, payment balance, status, receiving metadata and idempotency key
- `purchase_items`: variant plus name/SKU/cost snapshots, ordered quantity and received quantity
- `purchase_payments`: append-only payment records linked to a purchase

### Purchase integrity rules

1. Product cost and quantity are validated with integer arithmetic.
2. A purchase idempotency key prevents duplicate purchase headers on retry.
3. Receiving a purchase updates every inventory level, creates one `purchase_received` movement per line and marks every item received in one transaction.
4. Receiving a purchase twice is a no-op and never adds stock twice.
5. A payment cannot be zero, negative or exceed the outstanding balance.
6. Purchase creation, receiving, payment and supplier return all recheck branch access inside their transaction.

## Supplier and customer returns

- `supplier_returns`: completed supplier-return header, branch, supplier, optional source purchase, reason, total and idempotency key
- `supplier_return_items`: variant, quantity, cost and line total
- `sale_returns`: customer-return header linked to the original sale
- `sale_return_items`: original sale item, quantity, restock flag, condition and refund value
- `refunds`: append-only refund payment records

Supplier returns deduct stock and write `supplier_return` movements atomically. When linked to a purchase, total prior returned quantity is used to cap each new return at the received quantity.

Customer returns cap quantity at the remaining sold quantity. Restockable lines write `customer_return` movements; non-restockable lines refund without increasing inventory. The return header, lines, refund, sale status and any stock restoration commit in one transaction. Idempotency keys make retries safe.

## Branch management constraints

- The main branch cannot be deactivated.
- A branch that still holds stock cannot be deactivated.
- Employee branch assignments replace the corresponding `member_branches` rows in one transaction.
- Owners are not restricted by `member_branches`.
- Any branch mutation requires `manage_branches` and is reauthorized inside the repository.

## Monetary precision

All costs, prices, discounts, payments, refunds and totals are integers. For MMK they represent whole kyat. No database column uses floating-point money. Percentage discounts use integer basis points: 1% is stored as 100 and 100% as 10,000.

Inventory valuation uses `quantity_on_hand × product_variants.cost_price_minor`.

## Deletion and cloud preparation

Important mutable business records use `deleted_at` for soft deletion. Product, variant, customer, inventory-level, purchase and sale records carry a version field where needed. Primary keys are UUID text values. Stock movements, purchases, sales and returns carry device identity and idempotency keys where required. Future synchronization must add an outbox and conflict policy before any remote service is enabled.
