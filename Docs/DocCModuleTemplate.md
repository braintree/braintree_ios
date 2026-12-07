# DocC curation template

How to curate the DocC catalog for a module in `Sources/`. `BraintreeCard` is the reference implementation.

## 1. Catalog layout

One catalog per module, inside the target directory, containing only the landing article:

```
Sources/<Module>/<Module>.docc/
  <Module>.md           # landing article (# ``<Module>``)
```

Symbol pages are generated from the `///` comments. Do not add per-type extension files unless a type is hard to navigate without custom grouping.

## 2. Landing article

- One-sentence summary under the title.
- **Overview**: what the module does, and that it is added alongside `BraintreeCore`.
- A **minimal integration example**: client creation, request, `async` call, result and error handling.
- **Topics**: every public top-level type in a group named by task (for example "Tokenizing cards", "Handling results", "Handling errors").

## 3. Linking

- Link to types in the same module with double backticks, such as ``BTCardClient``.
- Do not link to symbols in other modules with double-backtick links, because modules build as separate archives. Use plain backticks.

## 4. Fix `///` comments

- Every public symbol has a `///` comment (`//` is ignored by DocC).
- Public enum members, `Error` conformance members and operators included.
- Check that parameter and return descriptions match behavior.
- Keep `@_documentation(visibility: private)` on internal-use-only initializers.
- If a module needs many fixes, ticket them separately and fix only what is wrong or misleading.

## 5. Verify

```
swift package --sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" \
  --triple arm64-apple-ios15.0-simulator \
  generate-documentation --target <Module> --analyze
```

The target must produce 0 warnings and 0 errors. Then confirm the landing page lists every public top-level type.
