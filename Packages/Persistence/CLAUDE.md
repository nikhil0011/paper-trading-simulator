# Persistence

SwiftData database behind a repository protocol.

## Owns
- Stored models, kept separate from the domain models, a versioned schema, and the mapping to and from Model types.
- The `WalletStore` protocol and an in-memory implementation for tests.
- The `usdBalance`, `btcBalance` and ledger changes of one trade, saved together.

## Must not import
- UI or networking. The Engine never imports SwiftData.

## Rules
- One plain actor owns the container and runs trades one at a time. Not `@ModelActor`: one created from the main actor works on the main thread.
- Every write ends in the injected `save`, so a test can make it fail.
- Reset deletes row by row: a batch delete would not wait for the save.
- Open a database only through `SwiftDataWalletStore.makeContainer`: SwiftData can crash when two create tables at once.
- `TradeModel.orderID` is not `.unique`: SwiftData silently overwrites the old row on a repeat instead of refusing it.
- Each trade makes a fresh `ModelContext`, changes everything, and saves once at the end. A failed save leaves nothing behind.
- A refused trade is saved as a record that changes no balance. A repeat of an ID is not saved.
- A store never imports Engine: the caller hands the decision in as a closure that cannot `await`.
- Never run trades on a long-lived context. A failed trade left on one was stored by a later, unrelated save.
- Autosave is off on every context we create.
- Store amounts as decimal strings or integer minor units. Never `Double`.
- Return plain `Sendable` domain values, never SwiftData model objects.
- Writes run off the main thread. Throw errors; never `fatalError`.
- Reset is one transaction.
- The schema is versioned from the start, even with no migrations.

## Testing
- Tests after the code.
- Every `WalletStore` passes `WalletStoreContractTests`: add the new store to `StoreKind`.
- Stores do not repeat the trade rules: `TradeAnswer` decides, the store loads and saves.
- A failed save leaves nothing behind: throw before any change, and after partial changes but before the save.
- Round-trip tests for every mapper.
