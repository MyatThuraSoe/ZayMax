# Database Design

Schema version: **3**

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

## Monetary precision

`cost_price_minor`, `selling_price_minor` and `wholesale_price_minor` are integers. For MMK they represent whole kyat. No database column uses floating-point money.

## Deletion and cloud preparation

Important business records use `deleted_at` for soft deletion. Product and variant records carry a version field. Primary keys are UUID text values. Future synchronization must add an outbox and conflict policy before any remote service is enabled.
