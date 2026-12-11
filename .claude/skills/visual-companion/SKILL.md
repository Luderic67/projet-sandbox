---
name: visual-companion
description: Show quick mockups, diagrams or A/B/C options in a local browser page the user can click, during a design discussion. Use when a question is easier to answer by seeing than by reading.
---

# Visual companion

A small local web page that shows HTML you write and records the user's clicks. Taken from the brainstorming skill of obra/superpowers (MIT, see `../LICENSE-superpowers.txt`), without the rest of that suite and without its remote logo.

All paths below are relative to this skill's folder, `.claude/skills/visual-companion/`. The full guide (when to use it, the loop, CSS classes, events format) is in [GUIDE.md](GUIDE.md): read it before the first screen.

## Project rules (Projet Sandbox)

- **Ask first.** Offer the companion in one line and start it only once the user says yes.
- **Quick choices only.** Mockups that become a reference for a palier are published as a **Claude artifact** (a canvas), with their sources in `docs/maquettes/<palier>/`, so the user can see and comment on them from another computer (AGENTS.md). Use the companion for fast, throwaway questions during a session on the user's PC.
- **Art direction.** For any interface mockup, use the **impeccable** skill and follow the art direction in AGENTS.md (Tiny Glade, WareTrack, Northgard references; nothing "cheap": no parchment, no fantasy ornaments, no serif fonts).
- **Requires Node.js** on the PC (built-in modules only, nothing to install). On Windows, start it from Git Bash with `run_in_background: true`.
- Start with `--project-dir <repo root>`: screens persist in `.visual-companion/` (ignored by git). Write the screens' text in French.

## Short version

```bash
bash .claude/skills/visual-companion/scripts/start-server.sh --project-dir "$(pwd)" --open
# → JSON with url (give it to the user in full, with ?key=…), screen_dir, state_dir
```

1. Write an HTML fragment to a **new** file in `screen_dir` (never reuse a name).
2. Give the URL and say in one line what is on screen, then end your turn.
3. Next turn: read `state_dir/events` (JSON lines of clicks) together with the user's reply.
4. When the next question is not visual, push a small "waiting" screen.
5. At the end: `bash .claude/skills/visual-companion/scripts/stop-server.sh <session dir>`.
