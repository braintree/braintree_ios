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

## 6. Preview the page

Build the module's docs in a throwaway copy of the package, then serve the result locally to review the rendered pages:

```
MODULE=<Module>
WORK="$(mktemp -d)"
mkdir -p "$WORK/package"
cp Package.swift "$WORK/package/"
[ -f Package.resolved ] && cp Package.resolved "$WORK/package/"
cp -R Sources Frameworks "$WORK/package/"

(cd "$WORK/package" && xcodebuild docbuild \
  -scheme "$MODULE" \
  -destination 'generic/platform=iOS' \
  -derivedDataPath "$WORK/dd" -quiet)

xcrun docc process-archive transform-for-static-hosting \
  "$WORK/dd/Build/Products/Debug-iphoneos/$MODULE.doccarchive" \
  --output-path "$WORK/site"

cd "$WORK/site" && python3 -m http.server 8765 --bind 127.0.0.1
```

Then open `http://127.0.0.1:8765/documentation/<module-lowercased>/`. Check:

- The landing page: overview, examples and Topics groups.
- Each top-level type page, and that every public method and property appears (compare with the jazzy page for the same type).
- The error enum: each case has a summary line with the code in a separate "Error code" paragraph.

Stop the server and delete `$WORK` when you are done.
