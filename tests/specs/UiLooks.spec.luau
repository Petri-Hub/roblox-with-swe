local root = script.Parent.Parent
local JestGlobals = require(root.DevPackages.JestGlobals)
local Looks = require(game:GetService("ReplicatedStorage").Shared.core.ui.Looks)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local RED, BLUE = Color3.new(1, 0, 0), Color3.new(0, 0, 1)
local REST = { hover = false, pressed = false, focused = false, selected = false, disabled = false }

local function state(changes)
	local made = table.clone(REST)
	for name, value in changes do
		made[name] = value
	end
	return made
end

describe("Looks", function()
	it("lets later styles win, field by field", function()
		local merged = Looks.merge({ { fill = RED, radius = 4 }, { fill = BLUE } })
		expect(merged.fill).toEqual(BLUE)
		expect(merged.radius).toBe(4)
	end)

	it("merges the looks of a state and leaves the inputs alone", function()
		local first = { hover = { lineWidth = 2, radius = 1 } }
		local second = { hover = { radius = 3 } }
		local merged = Looks.merge({ first, second })
		expect(merged.hover).toEqual({ lineWidth = 2, radius = 3 })
		expect(first.hover).toEqual({ lineWidth = 2, radius = 1 })
		expect(second.hover).toEqual({ radius = 3 })
	end)

	it("lets a later style remove the decoration", function()
		local merged = Looks.merge({ { decorate = function() end }, { decorate = false } })
		expect(merged.decorate).toBe(false)
	end)

	it("applies the states in order, disabled last", function()
		local style = {
			lineWidth = 1,
			selected = { lineWidth = 2, radius = 2 },
			hover = { lineWidth = 3 },
			focused = { lineWidth = 4 },
			pressed = { lineWidth = 5 },
			disabled = { lineWidth = 6 },
		}
		expect(Looks.resolve(style, REST).lineWidth).toBe(1)
		expect(Looks.resolve(style, state({ selected = true, hover = true })).lineWidth).toBe(3)
		expect(Looks.resolve(style, state({ hover = true, focused = true })).lineWidth).toBe(4)
		expect(Looks.resolve(style, state({ focused = true, pressed = true })).lineWidth).toBe(5)
		local disabled = Looks.resolve(style, state({ pressed = true, disabled = true, selected = true }))
		expect(disabled.lineWidth).toBe(6)
		expect(disabled.radius).toBe(2)
	end)

	it("lightens the fill it ends up with, however it got it", function()
		local style = Looks.merge({ { fill = RED, hover = { lighten = 0.5 } }, { fill = BLUE } })
		local hovered = Looks.resolve(style, state({ hover = true }))
		expect(hovered.fill).toEqual(BLUE:Lerp(Color3.new(1, 1, 1), 0.5))
		expect(hovered.lighten).toBeNil()
		expect(Looks.resolve({ fill = BLUE, lighten = -1 }, REST).fill).toEqual(Color3.new())
	end)
end)
