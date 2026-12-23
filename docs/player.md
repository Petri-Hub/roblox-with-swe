# Moving and hiding

`server/player/stance` gives walking, sprinting with stamina and crouching. `server/player/hiding` lets players get into any model tagged `HidingSpot`. The server decides both; the buttons, keys, stamina bar and view from inside come with them, on desktop and phone.

## A complete example

```lua
--!strict
-- src/server/world/<your feature>/init.luau
local CollectionService = game:GetService("CollectionService")

local Hiding = require(script.Parent.Parent.player.hiding)
local Stance = require(script.Parent.Parent.player.stance)

Stance.start({ speeds = { sprint = 21 }, stamina = { drain = 25 } }) -- off until this call
Hiding.configure({ maxSeconds = 20, cooldown = 3 }) -- optional

local closet = workspace:WaitForChild("Closet") :: Model
CollectionService:AddTag(closet, "HidingSpot") -- tag it after its parts are in it

Stance.onStep(function(player, position, gait) -- footsteps: play a sound, or make noise
end)
Hiding.onChange(function(player, spot, hidden) end)

return {}
```

## Stance

| `Stance.start` option | Default |
|---|---|
| `speeds = { walk?, sprint?, crouch? }` | 11, 19, 6 |
| `stamina = { max?, drain?, recover?, recoverDelay?, resume? }` | 100, 18 and 13 per second, 1 s, 25 |
| `sprint`, `crouch` | `true`; `false` turns one off |
| `stepSeconds` | 0.4 |
| `buttons = { sprint?, crouch? }`, each `{ label?, icon?, key?, pad?, color?, at?, keyboard? }` | Shift and C; `at` is pixels from the bottom right. Round buttons on touch; a key hint otherwise (`keyboard = "button"` or `"none"`) |

- Read on the character: `Stamina`, `MaxStamina`, `Exhausted`, `Sprinting`, `Crouching`, `Gait` (`"still"`, `"walk"`, `"sprint"`, `"crouch"`), `CanSprint`, `CanCrouch`.
- `Stance.setEnabled(player, "sprint", false)` turns an ability off until they die. `Stance.onChange(f(player, gait))` reports every change.
- It owns `Humanoid.WalkSpeed`. To stop a player, anchor the root or change `speeds`, don't write `WalkSpeed`.

## Hiding

**A model that opens and is also a spot** (a locker with loot): just tag it. E opens, F hides, both prompts show, and it can't be opened while someone is inside.

A spot's front is where its pivot looks: the player steps out there and looks out there. To place things yourself, add Attachments named `Inside` (the player's root), `Outside` and `View`. Give the front a gap to see through.

- `Hiding.enter(player, spot)` returns `false, why` when it can't; `Hiding.leave(player)`; `Hiding.spotOf(player)`.
- `Hiding.configure`: `prompt`, `holdSeconds`, `key`, `maxSeconds` (0 is no limit; a spot's `MaxSeconds` attribute wins), `cooldown`, `canEnter(player, spot) -> (boolean, why?)`, `fieldOfView`, `turn` (degrees to each side), `leave` (the button, F by default).
- The character gets `Hidden`; the spot gets `Occupied`. A creature never senses a `Hidden` player.
