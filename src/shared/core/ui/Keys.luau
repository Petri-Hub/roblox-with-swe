--!strict

-- Which parts of a list stay, which are new and which go.

export type Plan = { keep: { string }, make: { string }, drop: { string } }

local Keys = {}

function Keys.plan(old: { string }, new: { string }): Plan
	local before: { [string]: boolean } = {}
	for _, key in old do
		before[key] = true
	end
	local after: { [string]: boolean } = {}
	local plan: Plan = { keep = {}, make = {}, drop = {} }
	for _, key in new do
		if after[key] then
			error(`two items have the key "{key}"; give each item its own`, 2)
		end
		after[key] = true
		table.insert(if before[key] then plan.keep else plan.make, key)
	end
	for _, key in old do
		if not after[key] then
			table.insert(plan.drop, key)
		end
	end
	return plan
end

return Keys
