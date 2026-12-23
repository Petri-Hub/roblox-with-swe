# A creature that hunts

`server/world/creature` is a brain without a body. It patrols, investigates noises, chases who it sees and searches where it lost them. You give it a body, the places it walks and what a catch does.

## A complete example
```lua
--!strict
-- src/server/world/<your feature>/init.luau
local Creature = require(script.Parent.creature)
local Stance = require(script.Parent.Parent.player.stance)

Stance.start()
local rooms = { Vector3.new(0, 0, 0), Vector3.new(30, 0, 0), Vector3.new(30, 0, 40) } -- on the floor

local hunter = Creature.new({
	body = Creature.walker(), -- or { model = yourModel }
	patrol = rooms,
	onCatch = function(player) -- the player dies when this is absent
		player:LoadCharacter()
	end,
})
Stance.onStep(function(_, position, gait)
	Creature.noise(position, gait) -- "walk", "sprint", "crouch"
end)
Creature.noise(Vector3.new(30, 0, 40), "thrown") -- from anywhere; a number is also a distance
hunter.onState(function(state, previous) end) -- "Patrol", "Investigate", "Chase", "Search"
return {}
```

## Options of `Creature.new`
| Option | Meaning |
|---|---|
| `body` | `{ model, pose? }`. Anchor its parts. Without `pose(floor, state, moved, dt)` the model is pivoted to `floor`, facing its front. |
| `patrol` | Floor points, walked in turn. It starts at the first. |
| `route` | `Creature.routes.pathfinding({ radius?, height? })` (default), `Creature.routes.graph(points, joins?, radius?)`, or your own `(from, to) -> {Vector3}?`. |
| `speeds` | By state: Patrol 7, Investigate 10, Chase 15.5, Search 9. |
| `settings` | `sight = { range 46, angle 90, crouch 0.7, near 0.2, far 0.9 }`, `noises = { walk 20, sprint 55, crouch 4, thrown 70 }`, `muffle`, `reach`, `touch`, `catchPause`, `grace` (30), `searchSeconds`, `lingerSeconds`, `pauseSeconds`, `loseAfter`, `turnRate`, `eyeHeight`. |
| `around` | `(center) -> points` to search. |
| `canSense`, `onCatch`, `parent` | Who it may notice, what a catch does, where the body goes. |

**Which route.** Keep the default. Measured on 25 rooms built at runtime, pathfinding found its way at once, about 0.1 s a call, and followed a wall added or removed with no wait. Use `graph` (the middle of every room, both sides of every door; make a new one when walls change) to fix where it walks.

## A state of your own
```lua
states = {
	Stunned = {
		speed = 0,
		harmless = true, -- catches nobody
		think = function(mind)
			return if mind.now - mind.since > 4 then "Patrol" else nil
		end,
	},
},
-- later: hunter.enter("Stunned")
```

A name already in use replaces that state. A calm state calls `Creature.react(mind)` first and returns what it gives. A state walks by writing `mind.goal`.
Also: `hunter.state()`, `position()`, `moveTo(cframe)`, `destroy()`, and `Creature.protect(player, seconds)`. Read `State` and `Target` on the model, `Noticed` (0 to 1) and `Hunted` on each player.
`Creature.walker()` is drawn walking by every client, so it stays smooth; a body of your own is moved by the server.
To see it all: set `workspace`'s attribute `StealthGallery`, or `make playtest PLAY=stealth-gallery`.
