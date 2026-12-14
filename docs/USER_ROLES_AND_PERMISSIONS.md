# User Roles and Permissions

Every new organization receives: Owner, Branch Manager, Cashier, Inventory Staff, Sales Staff and Accountant.

The owner receives every permission. Defaults are defined in `lib/core/permissions/permissions.dart` and can later be customized through role-management screens.

## Enforcement model

1. Router and application Actions provide early denial.
2. Repositories independently validate tenant ownership and permissions.
3. Branch-scoped writes recheck branch access inside the database transaction.

A member may act in a branch when they are the owner, hold `manage_branches`, or have a `member_branches` link. The branch must be active and belong to the active organization.

## Permission catalogue

| Permission | Purpose |
|---|---|
| `view_inventory` | View stock and movement history |
| `manage_inventory` | Adjust and transfer stock |
| `manage_purchases` | Suppliers, purchasing, receiving, payments and supplier returns |
| `refund_transactions` | Customer returns and refunds |
| `manage_orders` | Create and move orders through status workflow |
| `manage_deliveries` | Create, dispatch and complete deliveries |
| `manage_expenses` | Create expense categories and branch expenses |
| `view_reports` | Operational sales and branch reports |
| `view_accounting` | Revenue, COGS, profit, cash-flow and valuation reports |
| `view_profit_reports` | Access profit-sensitive figures |
| `manage_branches` | Branch lifecycle and employee assignment |

## Default role intent

| Role | Operational scope |
|---|---|
| Owner | Every permission and every branch |
| Branch Manager | Sales, products, purchasing, stock, customers, orders, deliveries, reports, expenses and employees |
| Cashier | Product/customer lookup, POS and read-only inventory |
| Inventory Staff | Product maintenance, stock viewing/adjustments/transfers and cost data |
| Sales Staff | POS, discounts, customers, orders, deliveries and read-only stock |
| Accountant | Reports, accounting, profit/cost data, purchasing and expenses |

Schema v7 backfills `view_inventory`, v8 backfills order/delivery permissions and v9 backfills expense/accounting permissions on existing eligible system roles.

## Report privacy

Reports require `view_reports` or `view_accounting`. Expense entry requires `manage_expenses`. Profit and cost figures should additionally be hidden from custom roles lacking `view_profit_reports` or `view_cost_prices`; the current Phase 7 route grants the standard Accountant and Branch Manager defaults both accounting/report access.
