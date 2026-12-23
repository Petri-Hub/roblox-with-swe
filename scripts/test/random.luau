-- Roblox's `Random`: the PCG32 behind Luau's `math.random` (VM/src/lmathlib.cpp), with a
-- state per object. The 64-bit state is kept as two 32-bit halves, so the sums are exact.
-- NextUnitVector is left out: the engine's rounding in it is not known.
local stop = require("./stop")

local WORD = 2 ^ 32
local MULTIPLIER_HIGH, MULTIPLIER_LOW = 0x5851F42D, 0x4C957F2D
local INCREMENT = 105

type State = { high: number, low: number }

-- The 64-bit product of two 32-bit numbers, as high and low halves.
local function multiply(a: number, b: number): (number, number)
	local aHigh, aLow = a // 65536, a % 65536
	local bHigh, bLow = b // 65536, b % 65536
	local middle = aHigh * bLow + aLow * bHigh
	local low = aLow * bLow + (middle % 65536) * 65536
	return aHigh * bHigh + middle // 65536 + low // WORD, low % WORD
end

local function step(state: State): number
	local high, low = state.high, state.low

	local carried, newLow = multiply(low, MULTIPLIER_LOW)
	local _, first = multiply(low, MULTIPLIER_HIGH)
	local _, second = multiply(high, MULTIPLIER_LOW)
	newLow += INCREMENT
	state.low = newLow % WORD
	state.high = (carried + first + second + newLow // WORD) % WORD

	-- ((old >> 18) ^ old) >> 27, then rotated right by old >> 59
	local shiftedHigh = bit32.rshift(high, 18)
	local shiftedLow = bit32.bor(bit32.rshift(low, 18), bit32.lshift(high, 14))
	local mixedHigh = bit32.bxor(shiftedHigh, high)
	local mixedLow = bit32.bxor(shiftedLow, low)
	local output = bit32.bor(bit32.rshift(mixedLow, 27), bit32.lshift(mixedHigh, 5))
	return bit32.rrotate(output, bit32.rshift(high, 27))
end

local function seeded(seed: number): State
	local state = { high = 0, low = 0 }
	step(state)
	local low = state.low + seed % WORD
	state.low = low % WORD
	state.high = (state.high + (if seed < 0 then WORD - 1 else 0) + low // WORD) % WORD
	step(state)
	return state
end

local function isInt32(value: any): boolean
	return type(value) == "number" and value % 1 == 0 and value >= -2 ^ 31 and value < 2 ^ 31
end

local methods = {}

local function wrap(state: State): any
	return setmetatable({ state = state }, {
		__index = function(_, key: any): any
			return methods[key] or stop.unsupported(`Random:{key}`)
		end,
	})
end

function methods.NextNumber(self: any, min: number?, max: number?): number
	if (min == nil) ~= (max == nil) then
		stop.unsupported("NextNumber with only one bound")
	end
	local low = step(self.state)
	local value = (low + step(self.state) * WORD) / 2 ^ 64
	-- This order of operations is the one that rounds as the engine does.
	return if min and max then (1 - value) * min + value * max else value
end

function methods.NextInteger(self: any, min: number, max: number): number
	if not isInt32(min) or not isInt32(max) or min > max or max - min >= WORD - 1 then
		stop.unsupported(`NextInteger({min}, {max}): it takes whole 32-bit bounds, lowest first`)
	end
	local high = multiply(max - min + 1, step(self.state))
	return min + high
end

function methods.Shuffle(self: any, array: { any })
	local count = 0
	for _ in array do
		count += 1
	end
	if count ~= #array then
		stop.unsupported("Shuffle of anything but an array without holes")
	end
	for index = count, 2, -1 do
		local other = methods.NextInteger(self, 1, index)
		array[index], array[other] = array[other], array[index]
	end
end

function methods.Clone(self: any): any
	return wrap(table.clone(self.state))
end

local Random = {}

function Random.new(seed: number?): any
	if seed == nil then
		return wrap(seeded(math.random(-2 ^ 31, 2 ^ 31 - 2)))
	elseif not isInt32(seed) then
		stop.unsupported(`Random.new({seed}): the seed must be a whole 32-bit number`)
	end
	return wrap(seeded(seed))
end

return Random
