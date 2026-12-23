# The kit: what you may change

This project has two kinds of files. **Yours:** every feature you make, `src/client/core/look` (restyle the interface there), `architecture.toml`, `assets.toml`, specs and plays. **The kit's:** the parts and tools listed in `kit.toml`, shared with other games.

## Every day

| When | Run |
|---|---|
| After each round of edits | `make check` |
| To see it in the game | `make playtest PLAY=name` |
| Once, before you say it is done | `make finish` (without Studio: `make finish PLAYS=none`) |

Don't run the full set every round. Fix what a command prints, first line first.

## Using a part

Look for a part before you write your own. Its types list every option. Pass options and functions; don't copy the part or reach into its inner files.

| Part | What it gives | Read | Play |
|---|---|---|---|
| `core/ui`, `core/gallery` | The interface | `docs/ui.md` | `ui-gallery`, `ui-events`, `ui-skins` |
| `core/characters` | The live characters | `AGENTS.md` | |
| `core/notice` | A message from the server on a player's screen | its `init.luau` | `first-person` |
| `core/sound` | A sound once at a place | its `init.luau` | `first-person` |
| `player/stance` | Sprint, stamina, crouch | `docs/player.md` | `stealth-gallery` |
| `player/hiding` | Hiding spots | `docs/player.md` | `stealth-gallery` |
| `world/creature` | A creature that hunts | `docs/creature.md` | `stealth-gallery`, `stealth-graph` |
| `world/interact` | Models that open | `docs/world.md` | `world-gallery` |
| `world/containers` | Furniture that opens | `docs/world.md` | `world-gallery`, `world-large` |
| `world/level` | Seeded rooms and corridors | `docs/world.md` | `world-gallery`, `world-layout`, `world-large` |
| `world/gallery`, `world/stealthgallery` | Examples of the above, off by default | their code | `world-*`, `stealth-*` |

## When a part can't do what you need

Try in this order:

1. An option it already has, or its look.
2. Your own code next to it, using what the part returns.
3. A new option in the part. This is allowed, with these rules:
   - It is optional, and leaving it out changes nothing. Existing names, types and defaults stay as they are.
   - Its name and values make sense in any game. `onHover` is right; `openVaultDoor` is wrong.
   - Write a default in one line: `options.size or 24`, or `options.sound ~= false`.
   - Show it in the part's gallery or test it in a spec.

```lua
-- Wrong: every game now gets this game's color.
button.BackgroundColor3 = Color3.fromRGB(120, 20, 20)
-- Right: the look stays the same unless a game asks.
button.BackgroundColor3 = options.color or FILL[kind]
```

`make check-kit` compares names, types and defaults with the kit's version, and lists what you changed so that it can go back to the kit. It can't see behavior: the part's specs and plays do that.

## The tools

| | May | May not |
|---|---|---|
| Checker | Add `[[ban]]` and `[[forbid]]` rules in `architecture.toml`; lower a limit; write an `allow` with a reason | Remove or weaken a built-in rule, raise a limit for the whole project, edit `defaults.toml` to make a check pass |
| Test runner | Add specs; add a missing matcher, or a fake value measured in Studio | Change an expectation so a failure passes, fake `task`, physics or services, skip a spec |
| Playtest | Add plays; add a general step or audit finding, with a unit test | Raise a time limit to hide slowness, delete an `expect` that fails, lower audit thresholds, add a step for one game |
| All | Fix a tool's bug, with a test that failed before | Hardcode a game's name, path, tag or value |

**Add a rule for your game** in `architecture.toml`, with an example that breaks it and one that doesn't. `python3 scripts/architecture rules` lists every rule in force.

```toml
[[ban]]
name = "damage-goes-through-health"
files = ["src/server/**"]
except = ["src/server/player/health/**"]
pattern = ':TakeDamage\('
reason = "Call Health.hurt, which also plays the sound."
bad = 'humanoid:TakeDamage(5)'
good = 'Health.hurt(player, 5)'
```

**Make an exception** only when the code is right and the rule doesn't fit, on that line or the one above, with a reason. Rules about what Roblox can't do, such as the client requiring the server, accept none.

```lua
-- architecture: allow require-dynamic The level list is data, loaded by name on purpose.
```

A file that must be long says how long, on line 1: `-- architecture: allow max-lines 420 One generated table.`

## When a tool is wrong

For the checker and `check-kit`, exit code 1 means your game has a problem and 2 means the tool or its configuration failed (`make` prints it as `Error 2`).

1. Reduce it to the smallest file that shows the wrong answer, and add it as a test of the tool.
2. Fix the tool if the fix is general. `make check-kit` then lists the tool as changed, so it can go back to the kit.
3. If you can't fix it now, write an `allow` with the reason (checker), move the spec to Jest (test runner), or report the step as "not proven" (playtest). Never bend correct game code to please a tool.

Never call something done that wasn't checked.

## In the kit's own repository

A release raises `version` in `kit.toml` and runs `python3 scripts/kit lock`. When two branches conflict in `kit.lock`, merge the code first and generate it again; never merge it by hand.
