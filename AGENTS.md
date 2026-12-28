# Repository Guidelines

## Communication & Thinking

- Always communicate with the user in Traditional Chinese (Taiwan) (`正體中文（臺灣）`).
- Think and reason in English internally.

## Coding Standards

- Do not write any comments in code. Code must be self-explanatory without inline, block, or doc comments.

## Lint

- Run `npm ci` and `git config --local core.hooksPath .githooks` on first setup.
- The pre-commit hook runs `make lint` against a staged snapshot once the lint setup is staged. Before then, it runs against the working tree. Run `make lint` from the repository root to check the working tree manually.
- The comment check covers Swift, JavaScript, and the Python and CSS design sources. The SwiftPM tools-version declaration on line one of `Package.swift` is required.

## Agent skills

### Issue tracker

Issues and specs are tracked as local markdown files under `.scratch/<feature>/`. See `docs/agents/issue-tracker.md`.

### Triage labels

Uses the five default triage roles (`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`). See `docs/agents/triage-labels.md`.

### Domain docs

Single-context layout (`GLOSSARY.md` and `docs/adr/` at the repo root). See `docs/agents/domain.md`.
