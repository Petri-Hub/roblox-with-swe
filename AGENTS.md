# Agent guide

How this game's code is organized, and where a new feature goes. Read this before you plan or build anything. `make check-architecture` enforces the rules below; the rules live in `architecture.toml`.

## Layout

A **feature** is one `<family>/<feature>` path (like `player/stamina`) that owns one thing (stamina, combat, water). Features are grouped into **families** (`player`, `world`, `core`). A feature has up to three parts, one in each of the three source folders, under the same `<family>/<feature>` path:

```text
src/
├── server/
│   ├── init.server.luau        starts every server feature; never edited
│   └── <family>/<feature>/     owns the truth; init.luau is the feature's public surface
├── client/
│   ├── init.client.luau        starts every client feature; never edited
│   └── <family>/<feature>/     draws and reads input; init.luau is the feature's entry point
└── shared/
    └── <family>/<feature>/     config and pure functions; loaded by both sides, no engine access, no state
```

Rojo maps `src/server`, `src/client` and `src/shared` to `ServerScriptService.Server`, `StarterPlayerScripts.Client` and `ReplicatedStorage.Shared`. Adding a feature means adding folders; nothing else changes.

## Rules

- **One owner per piece of state.** Only the owning feature writes it. Others call its public functions or listen to its signals.
- **Cross-feature requires go through `init.luau`** (the public surface) or the other feature's `shared/` files. Never into another feature's internals.
- **The client never requires the server, and the server never requires the client.** They talk through attributes (state) and RemoteEvents (intent).
- **Features do not depend on each other in a loop.** Extract what they share into a third feature.
- **Modules stay within 300 lines.** Split by responsibility.
- **`require` takes a plain instance path**, so it can be checked.

## Checks

Run these before you finish a change:

```sh
make test             # the specs in Lune, about a second, no Studio; SPEC=Name runs some
make format-check lint typecheck check-architecture build
make test-on-system   # Jest in Studio on Linux; it opens a Studio window
```

`make test` suits rules and calculations in `src/shared`, not anything that needs the engine. It fails with the reason on what it cannot do (instances at runtime, `task`, `Random:NextUnitVector`); run those in Jest. `Vector3` keys a table by identity there, not by value.

Every file is type checked in strict mode, set in `.luaurc`. Give functions typed parameters and results, and don't silence an error with `any` or `--!nocheck`.

Fix the code when a check fails; don't loosen `architecture.toml` to make it pass.

## Playtest

Run `make playtest` (`PLAY=loot` for `playtests/loot.play`) before calling a gameplay change done: it builds, plays in Studio and reports failures, errors and screenshots. Look at them. `python3 scripts/playtest check` validates a file without Studio. One step per line, indented lines continue Luau, `#` comments:

| Step | Does |
|---|---|
| `server CODE`, `client CODE` | Runs Luau; `player`, `character` defined; reports returns |
| `expect server\|client EXPR [within 20]` | Retries until truthy (5 s default) |
| `use TARGET` | Stands by its ProximityPrompt and holds its key; says why if it can't |
| `walk TARGET`, `teleport TARGET` | `x y z`, an instance, `tag:Exit` or `tag:Station[Kind=Stash]` |
| `key E [for 2]`, `click Gui.Path.Button`, `click client EXPR` | Input |
| `hold C\|LeftControl until client EXPR`, `release` | Keeps down whichever key works |
| `STEP unless client EXPR` | Skips `use`, `click`, `key` or `hold` when true |
| `audit` | Fails on unreadable, hidden or unclickable interface, or a black picture; put it after each `shot` |
| `shot NAME [from x y z at x y z]` | Screenshot |
| `device phone\|desktop`, `wait SECONDS` | Screen; pause |

```text
use tag:Container
expect server player:GetAttribute("Gold") == 10
shot looted
audit
```

Steps can't see state held in Lua: `require` and `_G` give a fresh copy. Check attributes and instances.

## Features

Keep this table current when a feature is added, or when what it owns, exposes or listens to changes.

| Feature | Owns | Exposes (server `init.luau`) | Listens to |
|---|---|---|---|
| `core/characters` | The list of live characters and their cleanup | `observe(callback)` | Player and character events |
