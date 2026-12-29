# Parse Agent Context Usage from terminal screen instead of per-agent hooks

`notch-bridge` reads each **Agent**'s **Context Usage** by scanning the bottom of its terminal screen for `Ctx [...] N%`, using Herdr's attached terminal view reader (`terminalRows`) every 5 seconds and falling back to `hc read` every 10 seconds when no view is attached (such as background **Spaces** or remote machines). Herdr's OSC 7501 protocol does not report context occupancy, and all target **Agents** (`agy`, `claude`, `codex`) already render a uniform `Ctx [...] N%` status line across local and remote machines, making screen parsing zero-config and consistent with ADR 0002.

## Considered Options

- **Per-agent hooks writing to `hc label`**: Rejected because it requires maintaining separate hook scripts and settings on every local and remote machine for each **Agent** CLI, violating the zero-config boundary established in ADR 0002.
- **Parsing local transcript files (`~/.claude/projects/*.jsonl`, etc.)**: Rejected because file formats and paths diverge per **Agent** and require remote filesystem inspection across heterogeneous OSes.
- **`terminalRows()` only without `hc read` fallback**: Rejected because `terminalRows()` returns `null` when a terminal has no attached view, leaving background **Spaces** and remote **Agents** without updates.

## Consequences

- **Context Usage** detection depends on the shared `Ctx [...] N%` status line format; **Agents** without that footer simply omit the indicator.
- A per-terminal sticky cache is needed in `notch-bridge` so temporary screen redraws or menus do not cause the indicator to flicker.
