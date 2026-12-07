# Boomerang For Animals

Roblox collect/idle game. **GDD.md is the spec — read it before doing anything.**

**SCOPE.md decisions are locked:** don't redesign them without the user's OK, and follow its process rule (write a 5–10 line look & feel note and wait for the OK before building anything the player can see; playtest + clip after each milestone; tune numbers in Config instead of redesigning). Where GDD.md and SCOPE.md disagree, SCOPE.md wins.

## Workflow
- Code lives in `src/` and syncs into Studio with Rojo (`default.project.json`). Never write scripts only inside Studio; if you create something via the Studio MCP, it must also exist in `src/`.
- The machine has no Homebrew and no sudo. Install tools user-locally (e.g. Rokit / Aftman into the home folder).
- Build one milestone at a time (GDD §12). Don't start the next milestone until the current one's "done when" is met and the user has playtested it.
- Propose the plan for a milestone before writing code. Commit at the end of each working step.

## Code rules
- Luau with `--!strict` where practical.
- **Server-authoritative:** clients send intent only (e.g. aim direction). The server validates and decides catches, money, purchases, and Range.
- All tunable numbers live in `src/shared/Config.luau`. No magic numbers in services.
- Saves go through one DataService using ProfileStore. No scattered DataStore calls.
- Purchases go through one MonetizationService with idempotent `ProcessReceipt`.
- Mobile first: every input must work with touch.

## Layout
- `src/server/` → ServerScriptService (services)
- `src/client/` → StarterPlayerScripts (controllers, UI)
- `src/shared/` → ReplicatedStorage (Config, shared types, remotes)
