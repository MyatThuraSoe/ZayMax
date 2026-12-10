# User Roles and Permissions

Each new organization receives these system roles:

- Owner
- Branch Manager
- Cashier
- Inventory Staff
- Sales Staff
- Accountant

The owner receives every organization permission. Other role defaults are defined in `lib/core/permissions/permissions.dart` and can later be customized through role-management screens.

## Enforcement model

Navigation and buttons hide inaccessible actions, but hiding UI is not authorization. Enforcement occurs at three levels:

1. Router and application Actions provide an early, readable denial.
2. Repositories validate organization ownership and permission-sensitive rules.
3. Branch-scoped repository mutations recheck branch access inside the same database transaction as the business write.

A member may act in a branch when the member is the organization owner, has a role granting `manage_branches`, or has an explicit `member_branches` link. The branch must be active, not deleted and belong to the active organization.

## Inventory permission split

- `view_inventory` permits inventory and movement-history viewing.
- `manage_inventory` permits stock adjustments and branch transfers.

This allows Cashier and Sales Staff roles to see stock without allowing them to change balances. The schema v7 migration backfills `view_inventory` for existing Branch Manager, Cashier, Inventory Staff, Sales Staff and Accountant roles.

## Phase 5 permissions

- `manage_purchases`: supplier creation, purchase creation, receiving, purchase payments and supplier returns
- `refund_transactions`: customer sales returns and refunds
- `view_inventory`: inventory and movement screens
- `manage_inventory`: adjustments and transfers
- `manage_branches`: branch creation, rename, activation/deactivation and employee branch assignments
- `view_cost_prices`: inventory value and cost information

## Default role intent

| Role | Operational scope |
|---|---|
| Owner | Every permission and every branch |
| Branch Manager | Sales, discounts/refunds, products, purchases, inventory management, customers, reports and employee management |
| Cashier | Product/customer lookup, POS and read-only inventory |
| Inventory Staff | Product maintenance, inventory viewing/adjustments/transfers and cost prices |
| Sales Staff | POS, discounts, customers and read-only inventory |
| Accountant | Reports, profit/cost data, purchases and read-only inventory |

Default permissions are starting points. Role customization remains a later UI task, but domain and database structures already support role-specific permission rows.

## Tenant and branch safety

Every business query carries the active organization ID. Business mutations validate that referenced branches, products, suppliers, sales and purchases belong to that organization. Branch pickers use only the session's allowed branches, while the repository independently rechecks the rule so stale or manipulated UI state cannot bypass it.
