# Isolated development store

The [development-store fixture](../../Fixtures/Consumers/SharedLibraryConsumer/Sources/SharedLibraryConsumer/DevelopmentStore.swift)
is an app-owned recipe, not an MHPlatform API or a database-switching service.
It complements the [host, extension, and Preview assembly](minimal-app-setup.md#one-swiftdata-store-for-the-app-family).
Its [disk tests](../../Fixtures/Consumers/SharedLibraryConsumer/Tests/SharedLibraryConsumerTests/DevelopmentStoreTests.swift)
use fabricated records and unique temporary directories.

## Choose the store once at startup

In an adopting app, keep one development-store owner for the host's lifetime.
Use an app-local Application Support subdirectory reserved for development,
outside the real store, App Group, and synchronized locations. Supply the same
directory on subsequent launches. Temporary directories are appropriate for
tests, but the system may remove them; they are not durable development storage.

For example, the DEBUG branch of the app's assembly can use:

```swift
#if DEBUG
let directory = URL.applicationSupportDirectory.appending(path: "JournalDevelopment")
let developmentStore = try DevelopmentStore(
    directory: directory,
    automaticallyInsertSamples: true
)
let container = developmentStore.container
#else
let container = try sharedStoreAssembly.host()
#endif
```

Retain `developmentStore` in the DEBUG assembly if it exposes manual insertion.
The fixture uses its own small `JournalEntry` model; adapt the schema and sample
values to the app. Do not migrate or repoint an existing user store to this
location. Extensions retain their existing-store reader contract; this recipe
does not switch the app family between databases while running.

The development container always uses an explicit file URL and
[`cloudKitDatabase: .none`](https://developer.apple.com/documentation/swiftdata/modelconfiguration/cloudkitdatabase-swift.struct/none).
Errors propagate to the host. There is no fallback to the shared/user store,
in-memory storage, or automatic deletion of an unreadable database.

## Initialize once, insert manually when requested

The presence of `Development.store` distinguishes first creation from reopening.
Only first creation can insert samples automatically. The store file itself
records that initialization was attempted, including an opt-out; no preference
flag or sample-count heuristic is needed.

- Change `automaticallyInsertSamples` to `false` for a new empty development
  store. This does not delete records in an existing store.
- Reopening preserves edits and intentional deletion of all entries. Turning
  automatic insertion back on does not repopulate an already created store.
- A failure after creating the file also leaves automatic insertion disabled
  on reopening. Inspect the error, then explicitly insert samples if appropriate.
  This deliberately favors preserving the store over retrying initialization.
- To exercise first creation again, choose a new dedicated development directory.
  Deleting/resetting a store is a separate deliberate operation, not an opt-out
  side effect. Never remove individual SQLite files while a container is open.

The DEBUG-only manual action calls
`developmentStore.insertSamples(into: context)`, independently of the automatic
setting. It accepts only a context from the exact container created by that
owner, rejects pending edits, and requires the development store to be empty.
An arbitrary real/shared/cloud-backed container cannot be substituted. Insertion
and saving are synchronous on the main actor; a failed save rolls back only the
sample changes. The host should finish or cancel editing before offering this
action and keep one owner/writer for this local development store.

`JournalSamples` contains fabricated value definitions shared by the disk tests
and an isolated Preview example. A Preview creates its own in-memory container
through `SharedStoreAssembly.preview()`; it never opens the development disk
store or resolves the App Group. Keep app inventories and user records out of
these sample definitions.

## Expose diagnostics without development controls

A distributed app can show basic status directly. When users need extra detail
across the app, use a single opt-in setting named **Diagnostic Mode**. Keep
normal navigation available while it is on. For example, an item screen can
show additional read-only metadata for an existing item, and the logger can
capture more detail for subsequent events. Each app chooses the fields and
events it can safely expose in App Store and TestFlight builds.

Record essential failures at the normal capture level even with the mode off.
For startup failures, a stage and a known error domain and code can help without
record contents, full paths or unfiltered error descriptions. Opt in when
constructing the logging bootstrap, before startup work begins.

```swift
let logging = MHLoggingBootstrap(diagnosticModePreference: .diagnosticMode)
```

The bootstrap reads the preference at initialization. While enabled it captures
debug and higher events. When disabled it uses the supplied policy's minimum
level (warning with the default bootstrap). Drive the in-app switch and detail
rows from the observable `logging.isDiagnosticModeEnabled`, and write the
switch with `logging.setDiagnosticModeEnabled(_:)`. Have each scene root
call `logging.refreshDiagnosticMode()` when it becomes active, including when
the user left a detail screen open. This updates the visible state and existing
loggers. The OSLog sink also receives the newly captured events.
Check that their contents are safe for release, and consider volume before enabling
[session snapshots](integration-contracts.md#retention-rules-normative).

Sharing requires a separate user action. `MHLogConsoleView(logging:)` leaves
capture-level selection to the mode and still offers filtering, export and
clear actions. For retained update evidence, `MHRemoteUpdateController.evaluation()` provides a read-only
view without fetching, saving or renewing evidence.

Keep sample insertion, test controls and entitlement overrides behind
`#if DEBUG` in both the UI and their implementation. The fixture's development
owner and sample definitions are absent from Release builds. Keep the
operation-level target checks in DEBUG as well.

### Reach the setting when the app cannot open

For an iOS host adopting the mode, put the switch on the app's page in system
Settings so users can enable it even when launch or in-app navigation fails.
Add the following entry to `PreferenceSpecifiers` in the host's
[Settings bundle](https://developer.apple.com/documentation/foundation/building-a-settings-bundle-for-your-app)
and localize its title.

```xml
<dict>
    <key>Type</key><string>PSToggleSwitchSpecifier</string>
    <key>Title</key><string>Diagnostic Mode</string>
    <key>Key</key><string>diagnostics.enabled</string>
    <key>DefaultValue</key><false/>
</dict>
```

For a new setting, use `diagnostics.enabled` in standard user defaults, with a
Boolean default of `false`. Use `MHBoolPreferenceDescriptor.diagnosticMode`
for this key in the host and any in-app switch. Preserve a shipped key when
its meaning matches. If an older switch enabled only an item detail view,
require a new opt-in before increasing log capture for those users. Include
the descriptor in the app's retained inventory if it cleans up unknown keys.

The switch takes effect once the host initializes logging. If the store fails
to open, an app-owned recovery view can offer retained information without a container.
A process that terminates before showing any UI may also lose queued events.
Use Apple's [crash reports](https://developer.apple.com/documentation/xcode/acquiring-crash-reports-and-diagnostic-logs)
to investigate those failures. Document the access path in App Review notes.

## Verification boundary

Run the repository's retained consumer-fixture checks. The tests exercise first
creation, preserved edits, deliberate deletion followed by reopening, opt-out,
explicit insertion, rejection of foreign containers and pending edits, Preview
isolation, and a failing storage location. Compile the fixture in Release as
well to check that the DEBUG-only implementation is excluded.

These are local persistence and compilation checks. They do not establish live
CloudKit behavior, signed entitlements, device convergence, app navigation,
or the privacy of any adopting app's diagnostic contents.
