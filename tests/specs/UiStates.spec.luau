local root = script.Parent.Parent
local JestGlobals = require(root.DevPackages.JestGlobals)
local States = require(game:GetService("ReplicatedStorage").Shared.core.ui.States)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local function input(changes)
	local made = { over = false, down = false, focused = false, selected = false, disabled = false }
	for name, value in changes do
		made[name] = value
	end
	return made
end

local function run(...)
	local state = States.rest
	local seen = {}
	for _, changes in { ... } do
		local after, events = States.next(state, input(changes))
		state = after
		for _, event in events do
			table.insert(seen, event)
		end
	end
	return seen, state
end

describe("States", function()
	it("reports a mouse from hover to leave", function()
		local seen = run({ over = true }, { over = true, down = true }, { over = true }, {})
		expect(seen).toEqual({ "hover", "press", "release", "leave" })
	end)

	it("reports the cursor and a key press", function()
		local seen = run({ focused = true }, { focused = true, down = true }, { focused = true }, {})
		expect(seen).toEqual({ "focus", "press", "release", "blur" })
	end)

	it("orders the events of one change", function()
		expect((run({ over = true, focused = true, down = true }, {}))).toEqual({
			"hover",
			"focus",
			"press",
			"release",
			"blur",
			"leave",
		})
	end)

	it("never presses while disabled, and still hovers", function()
		local seen, state = run({ over = true, down = true, disabled = true })
		expect(seen).toEqual({ "hover" })
		expect(state.pressed).toBe(false)
		expect(state.disabled).toBe(true)
	end)

	it("says nothing when nothing changes", function()
		expect((run({ over = true }, { over = true }))).toEqual({ "hover" })
	end)
end)
