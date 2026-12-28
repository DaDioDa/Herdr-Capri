# Push live state from a Herdr Mod instead of polling CLI

`herdr-notch` receives **Agent** snapshots and focus state via a lightweight Herdr Mod (`notch-bridge`) pushing over localhost HTTP, rather than polling `herdr-app` or `hc` from Swift. A Herdr Mod re-renders automatically on live state changes with zero polling delay and exposes `window().active` and `focused()` so the notch can suppress redundant alerts when the user is already looking at the target **Agent** in Herdr.

## Considered Options

- **Standalone CLI polling (`hc ls --json` / `herdr-app ls`)**: Rejected because polling introduces latency and CPU wakeups, and cannot observe whether the Herdr window is currently frontmost or which **Agent** is focused.
- **Direct agent hooks (patching Claude/Codex settings)**: Rejected because Herdr already normalizes all agent statuses via OSC 7501 across local and remote machines.
