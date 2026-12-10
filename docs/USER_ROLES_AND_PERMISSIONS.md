# User Roles and Permissions

Each new organization receives these system roles:

- Owner
- Branch Manager
- Cashier
- Inventory Staff
- Sales Staff
- Accountant

The owner receives every organization permission. Other role defaults are defined in `lib/core/permissions/permissions.dart` and can later be customized through role-management screens.

## Enforcement

Navigation hides inaccessible modules, but hiding controls is not security. `ProductActions` checks the authenticated user's permissions before create, edit, archive and lookup mutations. Future feature actions must follow the same pattern.

## Product permissions used in Phase 2

- `view_products`
- `create_products`
- `edit_products`
- `delete_products`
- `view_cost_prices`

Tenant access is also checked by requiring an active organization and passing its ID into every repository query and mutation.
