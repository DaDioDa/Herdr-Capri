# Coding Standards

Every rule below is paired with what enforces it (`architecture`, `type`, `lint: <target>`, `test: <file>`, or `review`). Rules enforced by `review` are checked during `/code-review`.

| Rule | Enforcement |
| --- | --- |
| Keep `Sources/HerdrNotchCore/` free of `AppKit`, `SwiftUI`, `ServiceManagement`, and `HerdrNotchApp` imports; place UI and macOS integration in `Sources/HerdrNotchApp/`. | `lint: lint-core-imports` |
| Keep UI presentation strings and single-view formatting in `HerdrNotchApp`; keep `HerdrNotchCore` limited to domain logic, state machines, and transport models. | `review` |
| Keep shared Swift/JS constants (`NotchBridgeServer.defaultPort` / `BRIDGE_PORT`, `CapriSprites.resourceBundleName` / `RESOURCE_BUNDLE_NAME`) synchronized. | `lint: lint-shared-constants` |
| Keep each piece of mutable state in one owner and define each domain enum once across layers. | `review` |
| Scope abstractions to live callers; remove unused fields, flags, and unreachable branches. | `review` |
| Use canonical terms from `GLOSSARY.md` (`Agent`, `Agent Status`, `Space`, `Notch Mode`, `Avatar`, `Dismissal`) consistently and replace `_Avoid_` synonyms. | `review` |
| Update `.scratch/<feature>/spec.md` and `GLOSSARY.md` in the same change when behavior intentionally diverges from the spec. | `review` |
| Write self-explanatory code with zero comments across Swift, JS, Python, and CSS (`Package.swift` line-1 tools-version is required). | `lint: lint-swift, lint-js, lint-design` |
| Keep Swift strictly formatted and JS ESLint-clean with zero warnings. | `lint: lint-swift, lint-js` |
| Record a valid `Status:` header within the first 10 lines of every `.scratch/*/issues/*.md` file. | `lint: lint-issues` |
