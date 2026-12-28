# Coding Standards

Review-time judgement standards for `herdr-notch`. Mechanical checks (comment ban, Swift formatting, ESLint, issue `Status:` headers) are enforced by `make lint` and omitted here.

## Module Layering (`HerdrNotchCore` vs `HerdrNotchApp`)

- Keep `HerdrNotchCore` strictly domain logic, state machines, and transport models.
- Place UI presentation strings (such as menu bar titles or labels), AppKit/SwiftUI view concerns, and single-view formatting in `HerdrNotchApp`.

## Single Source of Truth

- Keep each piece of mutable state in one owner (for example, preview state belongs in a single owner rather than mirrored across App, Panel, and Controller).
- Define each domain enum once; reuse the canonical type across layers instead of re-declaring parallel enums.
- Centralize shared protocol constants (such as ports and bundle identifiers) rather than scattering literals across Swift and JavaScript files.

## No Speculative Generality or Dead Branches

- Delete unused fields, flags, and preference types whose branches are unreachable in the current codebase.
- Keep abstractions scoped to real callers present in the diff or repository.

## Glossary & Naming Alignment

- Use the canonical terms from `GLOSSARY.md` (`Agent`, `Agent Status`, `Space`, `Notch Mode`, `Avatar`, `Dismissal`) consistently in types, functions, variables, and UI copy.
- Replace any `_Avoid_` synonym listed in `GLOSSARY.md`—including in local animation or helper names when they collide with domain terms.

## Spec & Doc Currency

- When a change intentionally diverges from the originating spec or introduces new domain behavior, update `.scratch/<feature>/spec.md` and `GLOSSARY.md` in the same change (or explicitly flag the divergence) so the Standards and Spec review axes stay aligned.
