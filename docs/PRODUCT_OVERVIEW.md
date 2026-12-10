# ZayMax Product Overview

ZayMax is MegaCode's offline-first retail management application for shop owners and employees. Its promise is **Your Business. Your Control.**

The first target is Windows desktop. The application stores operational data locally in SQLite and does not require internet access for normal work. The architecture keeps repository boundaries, UUID identifiers, timestamps and version fields so a Go/PostgreSQL synchronization service can be added later without moving business rules into the network layer.

## Current delivery

- Phase 0: application foundation
- Phase 1: local identity, businesses, branches, roles and sessions
- Phase 2: product catalog, variants, SKUs, barcodes and search

## Next delivery

Phase 3 introduces branch inventory balances, stock movements, adjustments, history and low-stock reporting. Stock must never be overwritten without a traceable movement.
