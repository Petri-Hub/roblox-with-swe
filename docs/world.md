# World parts

Ready parts for indoor places. The style is the game's: you pass colors and drawing functions.

| You want | Use |
|---|---|
| Furniture that opens and holds something | `server/world/containers` + `shared/world/containers/Builders` |
| Your own door, chest or lid | `server/world/interact` (`Interact.openable`) |
| Rooms and corridors from a seed | `server/world/level` |

All of it works on keyboard and touch. The server decides, clients animate. See it: `make playtest PLAY=world-gallery`.

## A furnished level

In `src/server/<family>/<feature>/init.luau`:

```lua
--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Builders = require(ReplicatedStorage.Shared.world.containers.Builders)
local Containers = require(ServerScriptService.Server.world.containers)
local Level = require(ServerScriptService.Server.world.level)

local plan = Level.plan({ seed = 7, rooms = 8 })
local style: Level.Style = Level.plain({ wall = Color3.fromRGB(196, 180, 122) })

style.furnish = function(room: Level.Room, parent: Instance)
	local locker = Builders.locker({ color = Color3.fromRGB(70, 96, 100) })
	local cframe = room.against(locker.size.X, locker.size.Z) -- never blocks a door
	if cframe then
		Containers.place(locker, {
			cframe = cframe,
			parent = parent,
			loot = function()
				return if room.random:NextNumber() < 0.5 then { name = "Battery" } else nil
			end,
			onTaken = function(player, item)
				player:SetAttribute("Carrying", item.name)
			end,
		})
	end
end

task.spawn(function() -- build yields: it spreads the work over frames
	local built = Level.build(plan, style)
	-- built.start and built.exit are CFrames on the floor, built.spots are walkable points.
	for _, player in game:GetService("Players"):GetPlayers() do
		if player.Character then
			player.Character:PivotTo(built.start + Vector3.new(0, 3.5, 0))
		end
	end
end)

return {}
```

Also move characters that spawn later there (`core/characters`), or put a `SpawnLocation` on it. The floor of room 1 is 1 stud above the ground by default.

## Level

- Options (`shared/world/level/Options`): `seed`, `rooms`, `roomSize`, `loops`, `deadEnds`,
  `themes`, `height`, `corridorWidth`, `corridorLength`, `doorWidth`, `doorHeight`.
- `Level.plain(look)` draws walls, floor, ceiling, door frames and lamps. Replace any function,
  or write them all: each gets a `cframe` and a `size` (or `width` and `height`) ready for a part.
- `themes = { "office", "store" }` gives each room a `theme`; `Level.byTheme` picks a style for it.
- In `furnish`, `room.against(width, depth)` and `room.middle(width, depth)` give a free spot or nil.
  Use `room.random`, so a seed always furnishes the same way.
- The plan is pure data: test your own rules on it with `make test`.

## Furniture and doors

- Builders: `desk`, `cabinet`, `locker`, `cupboard`, each taking `name`, `width`, `height`, `depth`,
  `color`, `trim`, `material`. A desk must be 4 or wider.
- Your own piece is a table of blocks; copy a builder. Origin on the floor, front toward -Z.
- One prompt goes Open, Take, Close. `loot` runs once when placed; give `visual` your own model.
- `canOpen` and `canTake` return false to refuse (locked, bag full): say why yourself.
- `handle.setOpen(false)` closes it from code. Moving parts stop colliding while open.
