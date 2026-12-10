# Architecture

ZayMax uses feature-first modular architecture.

```text
lib/
├── app/                 # bootstrap, router, theme, desktop shell
├── core/                # database, security, errors, permissions, utilities
└── features/
    ├── authentication/  # local users, sessions and business selection
    ├── dashboard/
    └── products/        # catalog data/domain/presentation layers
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

A `Product` is descriptive catalog data. Every product owns one or more sellable `ProductVariant` rows. Simple products therefore still have exactly one variant, which keeps later inventory and POS logic variant-based. SKUs and barcodes identify variants, while category, brand and unit belong to the product.
