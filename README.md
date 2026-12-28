# Herdr Notch

A lightweight macOS notch companion for Herdr App that surfaces Agent attention states, shows an overview of active Agents, and jumps directly to any Agent in Herdr.

## Features

- **Notch Surface**: Lives seamlessly in the macOS notch with three modes:
  - **Hidden** — retracted when all Agents are `idle`.
  - **Compact** — extends beside the notch with an animated Capri **Avatar** and status cues reflecting the highest-urgency Agent Status (`blocked`, `done`, `working`).
  - **Expanded** — opens a card listing active Agents across your Spaces.
- **Read & Focus Only**: Click any Agent to jump straight to it in Herdr, or locally dismiss `blocked` / `done` reminders without altering Herdr state.
- **Menu Bar Controls**: Check bridge connection status, preview Avatar expressions, and toggle Launch at Login.

## Requirements

- macOS 14 (Sonoma) or later
- Swift 6.0+ (Xcode or Command Line Tools)
- Node.js (for packaging, bridge installation, and lint/test scripts)
- Herdr App (`~/.local/bin/herdr-app`)

## Setup

### 1. Install the Herdr Bridge Mod

Herdr Notch receives live Agent snapshots from a zero-footprint Herdr mod (`mods/notch-bridge`).

```bash
make install-bridge
```

If `notch-bridge` is not yet mounted in your Herdr layout, add the zero-footprint block printed by the command to your Herdr layout JSON:

```json
{
  "id": "notch-bridge",
  "type": "block",
  "content": { "mod": "notch-bridge" },
  "size": { "px": 0 }
}
```

### 2. Build & Run

Package the macOS `.app` bundle into `dist/Herdr Notch.app`:

```bash
make package
open "dist/Herdr Notch.app"
```

Or run directly during development:

```bash
swift run herdr-notch
```

## Development

First-time setup:

```bash
npm ci
git config --local core.hooksPath .githooks
```

Common commands:

```bash
make check   # Run all linters and tests
make lint    # Run Swift, JS, design, issue, and architecture linters
make test    # Run Swift Testing and Node test suites
```

## Project Structure

- `Sources/HerdrNotchCore/` — Platform-agnostic state machine, local bridge server, and focus/login abstractions
- `Sources/HerdrNotchApp/` — macOS SwiftUI / AppKit notch panel, Capri sprite Avatar, and menu bar app
- `mods/notch-bridge/` — Zero-footprint Herdr mod that pushes Agent snapshots to the notch app
- `scripts/` — Packaging, bridge installer, and lint scripts
- `tests/` — Swift and Node test suites
- `GLOSSARY.md` & `docs/adr/` — Domain language and architecture decision records
