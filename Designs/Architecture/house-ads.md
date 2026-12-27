# Shared house ads

Use a separate HTTPS JSON document to serve multiple apps. The host supplies
the URL and its own positive numeric App Store ID. The catalog has no per-app
configuration envelope or relationship to update or announcement revisions.

```json
{
  "schemaVersion": 1,
  "defaultLanguage": "en",
  "items": [
    {
      "name": "Reader",
      "appStoreID": 123,
      "systemImage": "book",
      "platforms": ["iOS", "macOS"],
      "action": "open",
      "localizations": { "en": "Keep your reading list handy." }
    }
  ]
}
```

- Platforms identify the host OS (`iOS`, `macOS` or `watchOS`). Use `open` to
  link to other products. Use `share` to promote another edition of the
  host product on selected platforms. The view builds App Store URLs from
  positive numeric IDs. The host always supplies the report URL.
- Include the default message on every item. The host locale selects a BCP 47
  tag, then language and script, then language, then the catalog default.
- Optional ISO 8601 UTC dates `startsAt` (inclusive) and `endsAt` (exclusive)
  bound visibility. Selection updates at those boundaries while displayed.
  Each eligible entry gets one chance in the draw.
- The placement fetches only for confirmed free users on active appearance
  and foreground entry. It uses the system HTTP cache. An unsuccessful
  load, invalid feed or empty selection shows nothing. Use an empty array
  to clear the catalog. A file URL can exercise the same decoder offline.

Run the [publisher tool](../../ci_scripts/tasks/build_remote_config_validator.sh)
and pass `--house-ads <file>` to the resulting `mh-validate-remote-config`
executable. The validator and view share one decoder. Validate product
availability and preview symbols and translations separately.
