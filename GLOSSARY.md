# Herdr Notch

A lightweight macOS notch companion for Herdr App that surfaces agent attention states, shows an overview of active agents, and jumps directly to any agent in Herdr.

## Language

### Agents & States

**Agent**:
A Herdr-managed terminal whose program reports an **Agent Status**, identified by its Herdr address and situated within a **Space**.
_Avoid_: Session, bot, worker, process

**Agent Status**:
The urgency state reported by Herdr for an **Agent**: `blocked` (requires user intervention), `done` (finished while the user was not looking), `working` (actively running), or `idle` (inactive).
_Avoid_: Need me, waiting, approval, finished

**Context Usage**:
The percentage of an **Agent**'s context window currently occupied, classified as normal (0–14%), warning (15–19%), or critical (20% and above).
_Avoid_: Context window, token count, fill

**Space**:
A Herdr workspace containing one or more tabs and **Agents**, presented flat in the notch without machine or group hierarchy.
_Avoid_: Project, folder, workspace

### Notch Surface

**Notch Mode**:
The current presentation state of the notch surface: **Hidden** (retracted into the notch when no **Agents** require attention, expandable directly to **Expanded** on hover), **Compact** (ears extending beside the notch showing the **Avatar** and summary cues), or **Expanded** (full card showing the **Avatar** alongside active or **Dismissed** **Agents**, or an empty state).
_Avoid_: Window state, visibility, drawer state

**Avatar**:
An animated Capri sprite-sheet expression rendered directly on the black notch surface, reflecting the highest-urgency active **Agent Status** (`blocked`, `done`, or `working`), or `idle` when no **Agents** require attention.
_Avoid_: Mascot, pet, Mochi, character

**Dismissal**:
A local action in the notch that temporarily silences a `blocked` or `done` reminder for an **Agent** without altering its **Agent Status** in Herdr.
_Avoid_: Mute, resolve, acknowledge, close
