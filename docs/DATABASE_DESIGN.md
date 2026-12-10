# Database Design

Schema version: **9**

## Identity and tenancy

- `users`, `organizations`, `branches`, `memberships`
- `permissions`, `roles`, `role_permissions`, `member_roles`, `member_branches`

Every business query is organization-scoped. Branch writes require the owner, `manage_branches`, or an explicit `member_branches` link.

## Products and inventory

- `categories`, `brands`, `units`, `products`, `product_variants`, `barcodes`
- `inventory_levels`, `stock_movements`, `stock_adjustments`, `stock_adjustment_items`
- `stock_transfers`, `stock_transfer_items`

`inventory_levels` is a cached balance. Every balance change writes an append-only stock movement in the same transaction. Negative stock and duplicate idempotency keys are rejected.

## Sales, purchases and returns

- Sales: `customers`, `sales`, `sale_items`, `sale_payments`, `sale_discounts`
- Purchases: `suppliers`, `purchases`, `purchase_items`, `purchase_payments`
- Returns: `supplier_returns`, `supplier_return_items`, `sale_returns`, `sale_return_items`, `refunds`

All money uses integer minor units. Sale items snapshot price and cost so historical profit is stable after product edits. Returns compensate inventory and money without editing original sale records.

## Orders and delivery

- `customer_transactions`
- `orders`, `order_items`
- `deliveries`, `delivery_items`

Order confirmation allocates stock and cancellation releases it. Completing a fully paid order creates a sale with the same item snapshots; this keeps `sales` as the single revenue source for reports.

## Phase 7 finance

### `expense_categories`

Organization-owned category name, active state, timestamps, soft deletion and version.

### `expenses`

Branch, category, description, integer amount, currency, method, reference/note, idempotency key, user and incurred timestamp. Deletion is soft and financial corrections use compensating records.

### `financial_transactions`

Append-only cash/financial event ledger. Positive amounts are inflows and negative amounts are outflows. Rows carry transaction type, optional source reference, branch, payment method, operation idempotency key, user and occurrence time.

Phase 7 writes expense outflows directly. Sale-payment, refund and purchase-payment backfill/write integration remains the accounting-ledger boundary for later hardening; revenue and profit reports read the authoritative sales, return, purchase and expense tables rather than depending on the ledger.

## Report formulas

- Gross revenue = completed sale totals in the selected range.
- Net revenue = gross revenue − customer return refunds.
- COGS = sum of sale-item unit cost × sold quantity, minus restockable returned item cost.
- Gross profit = net revenue − COGS.
- Net profit = gross profit − operating expenses.
- Inventory valuation = current quantity on hand × current variant cost.
- Cash flow = signed financial ledger inflows − absolute outflows.

## Migration history

- v7: add/backfill `view_inventory`.
- v8: add customer transactions, orders and deliveries; backfill order/delivery permissions.
- v9: add expense categories, expenses and financial transactions; backfill `manage_expenses` and `view_accounting` for existing Branch Manager and Accountant roles.

## Cloud preparation

UUID text primary keys, timestamps, soft deletion, versions and idempotency keys prepare local records for a future sync outbox. No remote synchronization is enabled in Phase 7.
