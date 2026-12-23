--!strict

-- What the game passes to draw a level, and what it is given.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shell = require(ReplicatedStorage.Shared.world.level.Shell)

export type Slab = Shell.Slab
export type Door = Shell.Door
export type Light = Shell.Light

export type Room = {
	id: number,
	theme: string,
	cframe: CFrame, -- middle of the floor
	width: number, -- along X
	depth: number, -- along Z
	height: number,
	start: boolean,
	exit: boolean,
	random: Random, -- seeded: use it, and the same seed furnishes the same way
	-- A free spot for a width x depth thing, or nil. It never blocks a door or a way.
	-- Its front (-Z) faces into the room, so it goes straight into Containers.place.
	against: (width: number, depth: number) -> CFrame?, -- back on a wall
	middle: (width: number, depth: number) -> CFrame?, -- out in the open
}

-- Every function draws one thing into `parent`. Those left out draw nothing.
export type Style = {
	wall: ((wall: Slab, parent: Instance) -> ())?,
	floor: ((floor: Slab, parent: Instance) -> ())?,
	ceiling: ((ceiling: Slab, parent: Instance) -> ())?,
	pillar: ((pillar: Slab, parent: Instance) -> ())?,
	door: ((door: Door, parent: Instance) -> ())?, -- the doorway's floor centre
	light: ((light: Light, parent: Instance) -> ())?,
	furnish: ((room: Room, parent: Instance) -> ())?,
}

return {}
