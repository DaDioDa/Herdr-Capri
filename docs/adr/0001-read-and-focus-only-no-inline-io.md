# Read-and-focus notch boundary (no inline chat or approval I/O)

`herdr-notch` surfaces **Agent Status**, lists active **Agents**, supports local **Dismissal**, and jumps straight to the target **Agent** in Herdr App; it deliberately excludes inline chat input, terminal replies, and one-click tool approval from the notch. Keeping all actual interaction inside Herdr App prevents the notch companion from bloating into a duplicate agent UI and preserves a minimal, low-friction reminder surface.

## Considered Options

- **Inline approval and quick-reply controls (like Coucou)**: Rejected because it requires intercepting agent hooks or injecting keystrokes into terminals, duplicates Herdr's own interaction surface, and expands scope into heavy I/O.
