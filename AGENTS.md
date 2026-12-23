# Agent guide

How this game's code is organized, and where a new feature goes. Read this before you plan or build anything. `make check` enforces them; [docs/kit.md](docs/kit.md) says what you may change.

## How to work

An agent that can't see its game hands over broken ones: in trials, games with every check green started in the dark or had stations that never opened. So play early and often:

1. **Rules first.** Write a feature's rules as plain functions in `src/shared` with a spec, and run `make test`.
2. **Playable next.** Put the smallest working version in the game, write `playtests/<feature>.play` with the steps a real player takes, and run `make playtest PLAY=<feature>`. Do this before you add the second feature.
3. **Look and fix.** Open every screenshot and ask what a player would complain about. Fix what the report and `audit` name.
4. **Grow it,** and play again after each step.

You are done when every requirement has a step or an `expect` that passed, on desktop and on phone. Name the play that proves each one in your report, and list what you couldn't prove.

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

```sh
make check            # after each round of edits
make finish           # once, before you say it is done: also formatting, a build and the plays
make test-on-system   # Jest in Studio on Linux; it opens a Studio window
```

`make test` suits rules and calculations in `src/shared`, not anything that needs the engine. It fails with the reason on what it cannot do (instances at runtime, `task`, `Random:NextUnitVector`); run those in Jest. `Vector3` keys a table by identity there, not by value. A test that takes 3 s fails: expect once after a loop, not inside it.

Every file is type checked in strict mode, set in `.luaurc`. Give functions typed parameters and results, and don't silence an error with `any` or `--!nocheck`.

Fix the code when a check fails. If it is right and the rule doesn't fit, write an exception (docs/kit.md).

## Playtest

Run `make playtest` (`PLAY=loot` for `playtests/loot.play`) before calling a gameplay change done: it builds, plays in Studio and reports failures, errors and screenshots. Look at them. It waits its turn for Studio, sometimes for minutes, so give the command a long timeout. `PLAY="loot hide"` plays several in one turn, much faster. `python3 scripts/playtest check` validates a file without Studio. One step per line, indented lines continue Luau, `#` comments:

| Step | Does |
|---|---|
| `server CODE`, `client CODE` | Runs Luau; `player`, `character` defined; reports returns |
| `expect server\|client EXPR [within 20]` | Retries until truthy (5 s default) |
| `use TARGET` | Stands by its ProximityPrompt and holds its key (the E one first); says why if it can't |
| `walk TARGET`, `teleport TARGET` | `x y z`, an instance, `tag:Exit` or `tag:Station[Kind=Stash]` |
| `key E [for 2]`, `click Gui.Path.Button`, `hover Gui.Path`, `click client EXPR` | Input |
| `hold C\|LeftControl until client EXPR`, `release` | Keeps down whichever key works |
| `STEP unless client EXPR` | Skips `use`, `click`, `hover`, `key` or `hold` when true |
| `audit` | Fails on unreadable, hidden or unclickable interface, or a black picture; put it after each `shot` |
| `shot NAME [from x y z at x y z]` | Screenshot |
| `device phone\|desktop`, `wait SECONDS` | Screen; pause |
| `players 2` (first line), `join` | Two players; the second can `join` late |

```text
use tag:Container
expect server player:GetAttribute("Gold") == 10
shot looted
audit
```

Steps can't see state held in Lua: `require` and `_G` give a fresh copy. Check attributes and instances.

If players share anything, play with two: add `2` to act for the second (`client2`, `use2`, `shot2`), and use `player2` in `server` code. It needs 7 GB of free memory. See `playtests/two-players.play`.

## Traps

**World**
- The ground's top is at height 0. For a game that is all indoors, delete `Baseplate` from `default.project.json` and build your own floor.
- Players appear at a `SpawnLocation`. Put one inside your place with 6 studs free above it, or they start on the roof, and set its `Duration` to 0, or a blue bubble covers them. Your first screenshot must show the room.
- Set `Anchored = true` on every part you create, and set properties before `Parent`.
- A character is about 5 studs tall. Doors 5 wide and 8 tall, corridors 8 wide or more, ceilings 12 or more. In small rooms the camera gets stuck behind walls, so use higher ceilings or first person (`StarterPlayer.CameraMode`). First person locks the mouse to the center: every menu then needs a visible button with `Modal = true`, or nothing in it can be clicked.
- Dark still has to be readable. For an indoor mood, start from `Lighting.Technology` Future, `Brightness` 0, `ClockTime` 0, `Ambient` near `32, 29, 28`, and light the room with PointLights of Brightness 1 to 2 and Range 16 to 30.
- The same color looks different on each material. `Fabric`, `Granite`, `Asphalt`, `Cardboard` and `DiamondPlate` turn it much darker, `CorrodedMetal` stays rust red, and `Fabric` looks like coarse knitting up close. Walls keep their color in `Plaster` or `SmoothPlastic`; floors work in `Carpet`, `CeramicTiles`, `WoodPlanks` or `Concrete`.

**Interface**
- Read `docs/ui.md` before making any interface, and build it from the parts in `client/core/ui`.
- Roblox's own interface covers the top left (menu and chat, about 480 by 240 px), and on phones the bottom corners (thumbstick and jump). Keep yours out, or turn the chat off with `StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false)`.
- Buttons on an object in the world work only when the `SurfaceGui` is inside `PlayerGui` with its `Adornee` set to the part, the part has `CanQuery = true`, and nothing stands in front of it.
- Fonts lack most symbols: ✕, ✓, ■ and emoji show as empty boxes or in the wrong color. Use words, or build icons from frames.
- Text of 14 px or more on desktop and 12 px on a phone, and buttons of 44 px or more on a phone. Don't put children sized with Scale inside a parent that uses `AutomaticSize`.
- Every action needs a key and a touch button: `UI.action` gives both, and `key` on a `UI.button` does it for a HUD button. Show the hint that fits the player: check `UserInputService.PreferredInput`, and never show "Press E" on a phone.

**Feel**
- Nothing dangerous reaches a player during the first 30 seconds or at the place where they appear.
- Every action answers at once with a sound and a movement (`core/sound`). `docs/sounds.md` has IDs that work; made-up ones are silent.
- Say why something can't be done, next to the button (`core/notice` from the server).

**Your knowledge of Roblox is probably old.** `make typecheck` catches members that don't exist, such as `GetBoundingBox` on a MeshPart or `Fire` on a ProximityPrompt, so run it before you play. Don't work around such an error with `any` or `pcall`: look the name up. Prefer the new way:

| Instead of | Use |
|---|---|
| `ContextActionService`, `UserInputService.InputBegan` for actions | `InputContext`, `InputAction`, `InputBinding` |
| `TouchEnabled` to detect phones | `UserInputService.PreferredInput` |
| `wait`, `spawn`, `delay` | `task.wait`, `task.spawn`, `task.delay` |
| `BodyVelocity`, `BodyPosition`, `BodyGyro` | `LinearVelocity`, `AlignPosition`, `AlignOrientation` |
| `SetPrimaryPartCFrame` | `PivotTo` |
| `Humanoid:LoadAnimation` | `Animator:LoadAnimation` |

## Features

Keep this table current when a feature is added, or when what it owns, exposes or listens to changes.

| Feature | Owns | Exposes (server `init.luau`) | Listens to |
|---|---|---|---|
| `core/characters` | The list of live characters and their cleanup | `observe(callback)` | Player and character events |
| `core/notice` | Messages from the server to a player's screen | `send`, `all` | None |
| `core/sound` | Sounds heard once at a place | `at` | None |
| `core/ui` | The interface parts: screens, windows, HUD and toasts (client only, `docs/ui.md`); `core/gallery` shows them when `workspace.UIGallery` is set | None | None |
| `core/look` | The game's skin: colors, fonts, sizes and sounds (client only, edit it freely) | None | None |
| `player/stance` | Speed, stamina and crouching, once `start` is called (`docs/player.md`) | `start`, `onChange`, `onStep`, `setEnabled` | `core/characters` |
| `player/hiding` | Who is inside which `HidingSpot` (`docs/player.md`) | `enter`, `leave`, `spotOf`, `onChange`, `configure` | `core/characters`, the tag |
| `world/creature` | Creatures that patrol, hear, see, chase and search (`docs/creature.md`) | `new`, `noise`, `protect`, `routes`, `walker`, `react` | `core/characters`, the `Hidden` and `Crouching` attributes |
| `world/stealthgallery` | The example rooms, off unless `workspace.StealthGallery` is set | None | `player/stance`, `world/creature` |
| `world/interact` | Opening and closing of any model (`docs/world.md`) | `openable(options)` | Prompt triggers |
| `world/containers` | Furniture that opens | `place(furniture, options)` | None |
| `world/level` | Seeded rooms and corridors, built with the game's drawing functions; `world/gallery` shows them when `workspace.WorldGallery` is set | `plan`, `build`, `plain`, `byTheme` | None |
