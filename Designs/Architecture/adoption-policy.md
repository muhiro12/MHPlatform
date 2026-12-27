# MHPlatform Consumer Adoption

This note summarizes current product-selection rules for MHPlatform consumers.
Follow the semantic versioning policy and migration notes in the README.
Major releases may remove obsolete APIs instead of retaining historical
compatibility shells inside MHPlatform.

## Consumer Rules

Choose a product for the capabilities a target needs. Within that product,
select behaviors at their point of use. For example, a host can use the export
filename convention with its existing file format, choose a planner per
notification feature, or add announcement handling to an update refresh.
The [Diagnostic Mode combinations](consumer-boundaries.md#select-a-diagnostic-mode-experience)
show how the same choice applies to settings, capture and UI.

- App composition targets that want the full platform surface may adopt
  `MHPlatform`.
- App targets that want a narrower runtime/bootstrap foundation may adopt
  `MHAppRuntime`.
- Shared packages and shared libraries should adopt `MHPlatformCore` or
  granular core-safe modules.
- Widget, App Intent, watch, and extension adapters should call the app's
  shared APIs first. If they need MHPlatform directly, they should adopt
  `MHPlatformCore` or granular core-safe modules rather than app runtime
  products.
- Route, mutation, and review shells remain opt-in additions. They do not
  change the base product recommendation for a target.

Supported default pillars:

- `MHPlatform`
- `MHPlatformCore`

Advanced public app path:

- `MHAppRuntime`

Advanced composition surfaces that should not be the default onboarding path:

- split runtime bundles: `MHAppRuntimeDefaults`, `MHAppRuntimeAds`,
  `MHAppRuntimeLicenses`
- concrete modules: `MHDeepLinking`, `MHLogging`, `MHNotificationPlans`,
  `MHNotificationPayloads`, `MHRouteExecution`, `MHPersistenceMaintenance`,
  `MHPreferences`
- surface adapter modules: `MHUserNotifications`, `MHNotificationDeepLinking`
- optional UI bridges: `MHPreferencesUI`, `MHLoggingUI`, `MHHouseAds`
- opt-in workflow shells: `MHMutationFlow`, `MHMutationLogging`,
  `MHReviewPolicy`, `MHReviewRequesting`, `MHReviewFlow`

See [Consumer Boundaries](./consumer-boundaries.md) for the consumer product
matrix.

## Shared Library Selection Rule

If a shared package only imports core-safe APIs such as:

- `MHDeepLinking`
- `MHPreferences`
- `MHNotificationPlans`
- `MHNotificationPayloads`
- `MHRouteExecution`
- `MHPersistenceMaintenance`
- `MHLogging`

it can depend directly on the product it uses. Choose `MHPlatformCore` when
the target benefits from several of its exported modules together.

Do not keep the full `MHPlatform` umbrella in a shared library only because an
app target happens to use it elsewhere.
Do not add `MHPreferencesUI`, `MHLoggingUI`, or review workflow shells to a
shared library unless that target is explicitly a UI or app workflow surface.

## Surface Adapter Selection Rule

For widgets, App Intents, watch companion surfaces, notification extensions,
and Shortcuts adapters, start from the app's shared library or shared
`*Operations` APIs. MHPlatform does not define app-specific operations or
business facades.

If the surface needs direct platform primitives, choose `MHPlatformCore` or the
specific granular product:

- `MHDeepLinking` for route URL building and pending-route handoff
- `MHNotificationPlans` for deterministic schedule planning
- `MHNotificationPayloads` for notification route payload resolution
- `MHUserNotifications` for notification-center orchestration adapters
- `MHNotificationDeepLinking` for notification route delivery into deep-link
  destinations
- `MHPreferences` for `UserDefaults`-backed app group preference access
- `MHRouteExecution` for readiness-gated route execution primitives

Do not add `MHPlatform`, `MHAppRuntime`, `MHAppRuntimeDefaults`,
`MHAppRuntimeAds`, `MHAppRuntimeLicenses`, UI bridge products, or review shell
products to a surface adapter only to reach those core primitives.

## Advanced Runtime Selection Rule

If an app target only needs:

- `MHAppRuntimeBootstrap`
- `MHAppRuntimeLifecycle`
- `View.mhAppRuntimeBootstrap(_:)`
- `View.mhAppRuntimeEnvironment(_:)`
- optional route plumbing from `MHAppRoutePipeline`

it should adopt `MHAppRuntime`.

Add `MHAppRuntimeDefaults`, `MHAppRuntimeAds`, and `MHAppRuntimeLicenses`
explicitly only when the target wants those package-owned integrations without
moving to the full `MHPlatform` umbrella.

## Current Shell Preferences

- Prefer `MHAppRuntimeBootstrap` as the default root entry point for new app
  composition.
- Prefer `MHAppRoutePipeline` when the root owns route ingestion and pending
  route drain wiring.
- Prefer `MHReviewFlow` for review-trigger orchestration instead of rebuilding
  requester/task glue in app code.
- Use `MHReviewPolicy` alone for pure policy decisions and
  `MHReviewRequesting` for direct platform requests without runtime/mutation
  wiring.
- Use `MHPreferencesUI` only for SwiftUI descriptor bindings and
  `MHLoggingUI` only for the reusable log console.
- Use `View.mhAppRuntimeEnvironment(_:)` for previews and tests that should not
  start lifecycle tasks.
- Keep lower-level primitives only when the app genuinely needs custom
  composition.

## Optional Shell Rule

- `MHAppRoutePipeline` and `mhRouteHandler` are optional route shells.
- `MHMutationWorkflow` is an optional mutation shell.
- `MHReviewFlow` is an optional review shell.
- `MHPreferencesUI` and `MHLoggingUI` are optional UI bridge shells.

Apps should add these shells only in the targets that own those concerns.
They are not part of the minimum runtime/bootstrap baseline.

## Adoption Checklist For App Repositories

1. Pick the base product from the consumer matrix before adding imports.
2. Prefer the current documented shells instead of keeping app-local
   integration glue for historical adoption paths.
3. Keep app-specific route meaning, preference meaning, mutation semantics, and
   notification semantics outside MHPlatform.
4. Keep App Intent, widget, watch, and extension adapters thin over app-owned
   shared APIs and core-safe MHPlatform primitives.

## Choosing keys, URLs and identifiers

Prefer a package default for names used only by package machinery. When two
inputs describe the same fact, derive them from one value. Keep externally
registered identities and product choices with the app that can verify them.

| Capability | Package convention | App decision |
| --- | --- | --- |
| [Universal links](integration-contracts.md#universal-links-on-a-shared-host) | The strict configuration accepts the canonical sharing host automatically. | Supply the registered scheme, host, path prefix, route grammar and any aliases backed by the deployment. |
| [Logging snapshots](preference-migration.md#preserve-the-persisted-contract) | The standard pair names both slots for one app-local history. | Opt into retention, choose appropriate logged content, and preserve existing slots on upgrade. |
| Feature preferences | Use one typed descriptor for every reader and writer of a setting, including App Intents. | Choose the value's meaning, fallback and domain. Use a stable key such as `notifications.enabled` for a new setting. Include it in the domain's cleanup inventory when applicable. |
| Pending links and preference migrations | A pending-link slot holds one consumable URL. A migration-state slot tracks completed step IDs. | Share a slot only among callers that intentionally share that pending link or that migration history. Use distinct keys for independent slots in the same domain. |
| Notification routes and requests | The payload codec supplies reserved routing keys by default. | Choose stable category, action and request IDs. Use an exact ID or a feature-specific prefix with a delimiter when pruning pending requests. |
| [Remote updates](remote-update.md) | The App Store controller derives its evidence path under Application Support from the app identity and storefront. | Supply the configuration endpoint and App Store ID. Use a separate storage directory when isolating environments. |
| [Data exports](consumer-boundaries.md#suggested-export-filenames) | Use the suggested stem for ordinary data exports. | Supply a filename-safe app name, apply the format's extension once and let the user choose the destination. |

For shipped apps, check saved values, pending notifications and previously
shared links before adopting a new convention. Keep a published spelling or
provide a migration or compatible reader where users depend on it.

## Out Of Scope For This Run

- Editing downstream app repositories
- Preserving upgrade-specific compatibility layers or historical fallback shells
  inside MHPlatform
