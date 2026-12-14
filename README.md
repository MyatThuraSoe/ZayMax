# ZayMax

**Your Business. Your Control.**

ZayMax is an offline-first retail management application by MegaCode. This branch contains the Flutter Windows application which is not completed yet.

## Included

- Windows-first Flutter application shell
- Riverpod state management and GoRouter navigation
- Drift/SQLite local database with versioned migrations
- Local owner onboarding and PBKDF2 password hashing
- Organizations, branches, memberships, roles and permissions
- Persistent offline sessions and business selection
- Categories, brands and units
- Simple products and multi-variant products
- Integer MMK pricing, SKU generation, barcode storage and catalog search
- Branch and variant inventory balances
- Append-only stock movement history
- Physical-count stock adjustments with reasons
- Atomic branch-to-branch stock transfers
- Live low-stock alerts and stock value at cost
- Application-layer permission checks for product and inventory mutations

## Generate and run

The repository intentionally does not commit generated Drift output or Flutter's generated Windows runner. After cloning this branch:

```bash
flutter create --org com.megacode --project-name zaymax --platforms=windows .
flutter pub get
dart run build_runner build --delete-conflicting-outputs
dart format .
flutter analyze
flutter test -x database
flutter test --tags database
flutter run -d windows
```

`flutter create ... .` fills in the Windows runner while retaining the existing application source. The database-tagged tests use an in-memory native SQLite database and require a local sqlite3 library. If the database tests cannot locate sqlite3, run the Windows app once or configure Drift's test SQLite library before retrying.

## App identity

- Organization: `com.megacode`
- Application ID: `com.megacode.zaymax`
- Local database: application-support directory / `database/zaymax.sqlite`
- Database schema: version 4

## Data rules

- Business operations work without internet access.
- Passwords are never stored in plaintext.
- Financial values use integer minor units. MMK currently uses whole kyat.
- Every business query and mutation is scoped by organization.
- Inventory is stored by branch and product variant.
- Stock balances are changed only through an immutable movement row in the same transaction.
- Transfers debit the source and credit the destination atomically.
- Inventory mutations require the `manage_inventory` permission in the router and application layer.
- Deletion is soft deletion for business records.
- Cloud synchronization is not implemented; UUIDs, timestamps, versions, device IDs and idempotency keys prepare the data model for it.
