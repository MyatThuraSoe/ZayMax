# ZayMax

**Your Business. Your Control.**

ZayMax is an offline-first retail management application by MegaCode. This branch contains the Flutter Windows foundation plus Phase 1 and Phase 2.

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
- Application-layer permission checks for product mutations

## Generate and run

The repository intentionally does not commit generated Drift output or Flutter's generated Windows runner. After cloning this branch:

```bash
flutter create --org com.megacode --project-name zaymax --platforms=windows .
flutter pub get
dart run build_runner build --delete-conflicting-outputs
dart format .
flutter analyze
flutter test
flutter run -d windows
```

`flutter create ... .` fills in the Windows runner while retaining the existing application source.

## App identity

- Organization: `com.megacode`
- Application ID: `com.megacode.zaymax`
- Local database: application-support directory / `database/zaymax.sqlite`

## Data rules

- Business operations work without internet access.
- Passwords are never stored in plaintext.
- Financial values use integer minor units. MMK currently uses whole kyat.
- Every catalog query and mutation is scoped by organization.
- Deletion is soft deletion for business records.
- Cloud synchronization is not implemented; UUIDs, timestamps and versions prepare the data model for it.
