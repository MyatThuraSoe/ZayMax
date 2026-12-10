# Database Design

Schema version: **4**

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

A simple product has one variant. A variant product has multiple variants. This means POS and inventory can always operate on `product_variant_id`.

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
4. Negative stock is rejected for adjustments and transfers in Phase 3.
5. A stock transfer creates equal transfer-out and transfer-in movements atomically.
6. A failed transfer rolls back the header, lines, movements and balance changes.
7. Movement rows are not edited or deleted. Corrections create a compensating movement.
8. Idempotency keys prevent the same logical operation from being applied twice.
9. Every inventory operation validates organization ownership of its branch and variant.
10. `created_by`, `device_id`, reason, note and source references provide audit context.

### Movement types

Current codes are `opening_balance`, `adjustment_increase`, `adjustment_decrease`, `purchase_received`, `supplier_return`, `sale_issued`, `customer_return`, `transfer_out`, `transfer_in` and `damaged`.

Phase 3 writes adjustment and transfer movements. Later purchase, POS and return phases reuse the same inventory repository contract and movement ledger.

## Monetary precision

`cost_price_minor`, `selling_price_minor`, `wholesale_price_minor` and inventory unit cost values are integers. For MMK they represent whole kyat. No database column uses floating-point money.

Inventory valuation in Phase 3 uses `quantity_on_hand × product_variants.cost_price_minor`.

## Deletion and cloud preparation

Important business records use `deleted_at` for soft deletion. Product, variant and inventory-level records carry a version field. Primary keys are UUID text values. Stock movements carry device identity and an idempotency key. Future synchronization must add an outbox and conflict policy before any remote service is enabled.
