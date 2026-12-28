# Repository Guidelines

## Communication & Thinking

- Always communicate with the user in Traditional Chinese (Taiwan) (`正體中文（臺灣）`).
- Think and reason in English internally.
- To ask the user a question, use the CLI's interaction tool: Claude Code `AskUserQuestion`, Codex CLI `request_user_input`, Antigravity CLI `ask_question`. Always use it in grilling sessions.

## Coding Standards

- Write self-explanatory code with zero comments (no inline, block, or doc comments).
- For code review judgement standards, see `CODING_STANDARDS.md`.

## Checks

- First setup: `npm ci` and `git config --local core.hooksPath .githooks`.
- Pre-commit runs `make lint` on a staged snapshot; run `make lint`, `make test` (wraps CommandLineTools Swift Testing flags + Node tests), or `make check` manually.
- `make lint` covers Swift/JS/Python/CSS comments, Swift formatting, ESLint, and `.scratch/*/issues/*.md` `Status:` headers (`Package.swift` line-1 tools-version is required).
- Isolate parallel agents editing the Swift package in separate `git worktree`s (or branched workspaces) to avoid `.build/` lock contention and cross-edit compile breaks.

## Agent skills

- **Issue tracker**: Track issues and specs as local markdown under `.scratch/<feature>/`. See `docs/agents/issue-tracker.md`.
- **Triage labels**: Use the five default triage roles (`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`). See `docs/agents/triage-labels.md`.
- **Domain docs**: Single-context layout (`GLOSSARY.md` and `docs/adr/` at repo root). See `docs/agents/domain.md`.
