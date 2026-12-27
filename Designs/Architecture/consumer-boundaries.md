# MHPlatform Consumer Boundaries

This note is the normative consumer matrix for MHPlatform.
Use it to decide which product each adopter should depend on before adding any
module import.
For product-selection rationale and current selection rules, pair it with
[adoption-policy.md](./adoption-policy.md).

## Consumer Matrix

| Consumer type | Typical targets | Primary product | Add only when needed | Avoid by default |
| --- | --- | --- | --- | --- |
| Full-platform app target | `FooApp`, `FooWatch`, other UI/composition roots that want the full platform surface | `MHPlatform` | `MHAppRoutePipeline` / `mhRouteHandler`, `MHMutationWorkflow`, `MHReviewFlow`, `MHPlatformTesting` in tests | Direct split runtime bundles unless custom composition is intentional |
| Advanced app runtime target | App root that wants runtime, lifecycle, environment injection, and optional route plumbing without the full umbrella | `MHAppRuntime` | `MHAppRuntimeDefaults`, `MHAppRuntimeAds`, `MHAppRuntimeLicenses`, `MHPreferencesUI`, `MHLoggingUI`, `MHMutationFlow`, `MHReviewFlow`, concrete core modules | Pulling `MHPlatform` only to reach bootstrap helpers when the narrower runtime surface is intentional |
| Shared logic package / shared library | `FooLibrary`, watch-capable shared logic package, reusable package target | `MHPlatformCore` or granular core-safe modules | Concrete modules such as `MHDeepLinking`, `MHPreferences`, `MHNotificationPlans`, `MHPersistenceMaintenance` | `MHPlatform`, `MHAppRuntime`, `MHPreferencesUI`, `MHLoggingUI`, `MHReviewPolicy`, `MHReviewRequesting`, `MHReviewFlow` |
| Widget / App Intent / extension adapter | WidgetKit bundles, App Intent adapters, notification/content extensions, Shortcuts adapters | App shared library first, then `MHPlatformCore` or granular products for direct platform primitives | `MHDeepLinking`, `MHNotificationPlans`, `MHNotificationPayloads`, `MHUserNotifications`, `MHNotificationDeepLinking`, `MHPreferences`, `MHRouteExecution` | `MHPlatform`, `MHAppRuntime`, split runtime bundles, ads/license/runtime adapters, UI/review shells |
| Lightweight watch companion surface | Watch app surfaces that mirror shared state or preferences without owning the full app runtime | App shared library, `MHPreferences`, `MHPlatformCore`, or granular core-safe modules | `MHDeepLinking`, `MHNotificationPayloads`, `MHRouteExecution` when the watch surface owns route handoff | Full umbrella adoption unless the watch target intentionally owns an app-root runtime/shell surface |
| Granular core-safe consumer | Target that only needs one focused concern | Concrete module product | `MHPlatformTesting` in tests | Umbrellas when a single module is enough |
| Optional shell adopter | App target already on one of the app-facing paths above | `MHAppRoutePipeline` / `mhRouteHandler`, `MHMutationWorkflow`, `MHReviewFlow` | Keep app-owned route meaning, mutation semantics, and review policy inputs outside MHPlatform | Treating route, review, or mutation shells as mandatory platform baseline |

## Supported Entry Point Tiers

Default pillars:

- `MHPlatform`
- `MHPlatformCore`

Advanced app surface:

- `MHAppRuntime`

Testing support:

- `MHPlatformTesting`

Advanced composition surfaces:

- split runtime bundles: `MHAppRuntimeDefaults`, `MHAppRuntimeAds`,
  `MHAppRuntimeLicenses`
- concrete core modules: `MHDeepLinking`, `MHLogging`, `MHNotificationPlans`,
  `MHNotificationPayloads`, `MHRouteExecution`, `MHPersistenceMaintenance`,
  `MHPreferences`, `MHRemoteConfig`, `MHRemoteUpdate`, `MHAnnouncements`
- surface adapter modules: `MHUserNotifications`, `MHNotificationDeepLinking`
- optional UI bridges: `MHPreferencesUI`, `MHLoggingUI`, `MHHouseAds`
- opt-in workflow shells: `MHMutationFlow`, `MHMutationLogging`,
  `MHReviewPolicy`, `MHReviewRequesting`, `MHReviewFlow`

Start from a documented public entry point unless the target is intentionally doing
advanced composition around one focused concern.

## Normative Rules

- `MHPlatform` is the full umbrella for app composition targets that
  intentionally want runtime, workflow shells, and the shared core surface from
  one product.
- `MHPlatformCore` is the shared-package umbrella. It is the default umbrella
  for shared packages and shared libraries, and it intentionally excludes
  SwiftUI/UI bridge targets and review workflow shells.
- `MHAppRuntime` is the advanced app-root surface for runtime/bootstrap-only
  apps and explicit split-runtime-bundle composition.
- Widget, App Intent, watch, and extension adapters should call the app's
  shared APIs first. MHPlatform should only appear directly in those surfaces
  when they need reusable platform primitives, and then through
  `MHPlatformCore` or granular products.
- `MHPlatform` remains the only one-step default runtime path. Keep the full
  umbrella when the target wants package-owned StoreKit, ads, or license
  integrations without manual composition.
- Split runtime bundles and concrete modules are advanced composition tools,
  not the default onboarding path for new adopters.
- Route, review, and mutation shells are optional. Apps adopt them only when
  that concern exists in the target.
- `MHHouseAds` is opt-in for app views. It uses the runtime's subscription
  status and MHDesign metrics. Keep it out of the umbrellas, shared libraries
  and extensions. The host owns offers, placement and reporting destinations.
- `MHPreferencesUI` and `MHLoggingUI` are optional UI bridge products. Keep
  them out of shared libraries and non-UI surface adapters unless the target
  is explicitly a UI surface.
- `MHReviewPolicy`, `MHReviewRequesting`, and `MHReviewFlow` are split so pure
  policy, direct platform requesting, and runtime/mutation workflow wiring can
  be adopted independently.
- `MHNotificationPayloads`, `MHUserNotifications`, and
  `MHNotificationDeepLinking` are split so payload codecs, UserNotifications
  orchestration, and deep-link destination delivery can be adopted
  independently.
- Shared packages must not depend on `MHPlatform`, `MHAppRuntime`, or
  review/UI shell products. Shared packages should stop at `MHPlatformCore` or
  granular core-safe modules unless a focused standalone product is genuinely
  required.
- Surface adapters must not adopt `MHPlatform` or `MHAppRuntime` just to build
  route URLs, read preferences, plan notifications, resolve notification route
  payloads, bridge UserNotifications, or hand off pending routes.

`MHRemoteUpdate` is re-exported by both umbrellas and remains available as a
standalone product. It needs no app-root runtime, UI, or ads. Standard App Store
assembly needs only the app configuration URL and Store ID, with package-owned lookup,
cache placement, lifetimes, preparation, and operation rules. Apps retain release
policy, protected-operation classification, lifecycle hooks, UI, and logging;
advanced overrides are available for concrete exceptions.
Static policies need no publisher renewal; the package bounds offline reuse
from validated fetches separately from activation and publication evidence.
See [remote update adoption](remote-update.md).

`MHRemoteConfig` is the Foundation-only transport and typed envelope beneath
remote update processing. It is also re-exported by both umbrellas. Configuration
hosting remains app-selected; feature-specific revisions, retained evidence, and
failure behavior are not part of the common transport contract.

`MHAnnouncements` is a core-safe product re-exported by both umbrellas. It uses
the shared app version and remote-update integration for a single configuration
fetch. Apps own notice copy, display surfaces, and read state.
See [In-app announcements](announcements.md).

### Select a Diagnostic Mode experience

| Desired behavior | What the host adopts |
| --- | --- |
| Logging alone | Use `MHLoggingBootstrap()` from `MHLogging`. The host can set the capture level manually even when a Diagnostic Mode preference exists. |
| Extra item or status details alone | Read `MHBoolPreferenceDescriptor.diagnosticMode` with `MHPreferences`. |
| Detailed logging with the mode | Pass `diagnosticModePreference: .diagnosticMode` to the bootstrap. Use its observable mode for any extra fields. |
| An in-app log viewer | Present `MHLogConsoleView(logging:)` from `MHLoggingUI` with either bootstrap. This console includes history management and, on supported platforms, sharing. Apps that only need selected status fields can present them directly. |

When adopting both the mode and the console, put the switch and the link to
the console together in the app's settings. Choose persistent session
snapshots separately. The
[Diagnostic Mode recipe](development-store.md#expose-diagnostics-without-development-controls)
covers the preference key and launch behavior. The
[logging demo](../../Example/MHPlatformExample/Demos/Logging/LoggingDemoView.swift)
shows how the switch controls log capture and an extra detail row.

## What Stays App-Owned

- Route enum meaning and navigation destination meaning
- Notification copy and presentation meaning
- Planner business semantics
- Persistence schema meaning and validation
- Preference key meaning and defaults
- SwiftData schema meaning, validation, and model deletion policy
- Domain mutation result and effect meaning
- Other app-specific business semantics
- App-specific `Operations` facades and surface adapter branching

## Consumer Selection Checklist

1. Is this a UI/composition root that wants the full shared platform surface?
   Use `MHPlatform`.
2. Is this an app root that wants runtime/bootstrap mechanics or explicit
   runtime composition without the full umbrella?
   Use `MHAppRuntime`.
3. Is this a shared package or shared library?
   Use `MHPlatformCore` or a concrete module.
4. Is this a widget, App Intent, watch, or extension adapter?
   Call the app shared library first; use `MHPlatformCore` or granular
   products only for direct platform primitives.
5. Is the target only adding route, mutation, or review workflow shells?
   Add those shells explicitly instead of switching umbrellas.
6. Does the app want package-owned StoreKit, ads, or license integrations
   without the full umbrella?
   Add the split runtime bundles explicitly on top of `MHAppRuntime`.
7. Does the target only need SwiftUI preference bindings or a log console?
   Add `MHPreferencesUI` or `MHLoggingUI` explicitly.

## Evidence Paths

- Full umbrella example app: `Example/MHPlatformExample/`
- Shared-library consumer fixture: `Fixtures/Consumers/SharedLibraryConsumer/`
- Runtime-only consumer fixture: `Fixtures/Consumers/RuntimeOnlyConsumer/`
- Explicit split-runtime consumer fixture:
  `Fixtures/Consumers/SplitRuntimeConsumer/`
- Optional-shell consumer fixture: `Fixtures/Consumers/OptionalShellConsumer/`
- Surface-adapter consumer fixture:
  `Fixtures/Consumers/SurfaceAdapterConsumer/`
- Shared-package-safe umbrella tests: `Tests/MHPlatformCoreTests/`
- Full umbrella tests: `Tests/MHPlatformTests/`
- Optional UI bridge tests: `Tests/MHPreferencesUITests/`,
  `Tests/MHLoggingUITests/`
- Notification split tests: `Tests/MHNotificationPayloadsTests/`,
  `Tests/MHUserNotificationsTests/`,
  `Tests/MHNotificationDeepLinkingTests/`
- Review shell tests: `Tests/MHReviewPolicyTests/`,
  `Tests/MHReviewRequestingTests/`, `Tests/MHReviewFlowTests/`
- Runtime split composition tests: `Tests/MHAppRuntimeTests/`
- CI consumer fixture build task: `ci_scripts/tasks/test_consumer_fixtures.sh`

## Native file packages

Add the standalone `MHFilePackage` product to the target that handles directory
transport or suggests [export filenames](#suggested-export-filenames).
Neither umbrella depends on it. For directory transport, supply
per-manifest, per-file, aggregate file-byte and file-count
limits. Use `manifest.json` and optional `assets/` for new formats, or configure
the published manifest and directory names (for example `photos/`).

Call `read(at:references:)` with an app decoder that checks supported versions
and returns only the declared paths, expected byte counts and SHA-256 digests.
Decode or version errors abort before any attachment read. Review the returned
manifest and bytes after access ends. For large attachments,
`stage(at:references:)` streams verified files into private temporary storage.
The returned snapshot owns these files. Look up each local URL by its manifest
path. Keep the snapshot in the import review state while the review is open.
For synchronous processing, `withExtendedLifetime(snapshot) { ... }` keeps
the files available until the closure returns.
Staging and in-memory reads apply the same limits and integrity checks.
To export, pass the encoded manifest and
files keyed by relative path to `fileWrapper(manifest:files:)` and hand the
wrapper to the native document exporter. The app owns its content type, schema,
identity checks, conflict choices and eventual database writes.

### Suggested export filenames

For a user-initiated data export, use the same app-owned naming entry point in
Settings and App Intents. Capture the export instant once and pass it to the
archive encoder if the format records it.

```swift
import Foundation
import MHFilePackage

let exportedAt = Date.now
let stem = MHExportFilename.stem(appName: "Journal", exportedAt: exportedAt)
// For example, Journal-Export-2026-12-03_09-15-07+0900
```

The helper uses the local Gregorian date, seconds and numeric UTC offset at
that instant. Supply a stable filename-safe app name. Pass the stem to a
document exporter that supplies the extension, or append the format's extension
once when constructing a complete filename. Flat JSON exports can use this
helper on its own.

The app or user chooses the destination URL and any replacement. Two exports
within one second can have the same suggestion. On import, read the format
version, timestamps and identity from the contents so renaming a file is safe.
Reports and user-titled documents can keep their own naming conventions.
